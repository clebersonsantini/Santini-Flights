import CryptoKit
import Foundation

struct PrecoRegistro: Codable, Hashable {
    let rota: Int
    let tipo: String       // "voo" | "hotel"
    let data: String       // yyyy-MM-dd
    let coleta: String     // ISO yyyy-MM-ddTHH:mm
    let preco: Double
    let detalhe: String
}

struct LocalDatabaseSnapshot: Codable {
    var nextRotaId: Int = 1
    var nextAlertaId: Int = 1
    var rotas: [Rota] = []
    var precos: [PrecoRegistro] = []
    var alertas: [AlertaPreco] = []
}

struct SerpApiConta {
    let plano: String
    let buscasRestantes: Int?
}

@MainActor
final class LocalDataStore {
    static let shared = LocalDataStore()

    private let fileURL: URL
    private var snapshot: LocalDatabaseSnapshot
    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 45
        cfg.timeoutIntervalForResource = 90
        return URLSession(configuration: cfg)
    }()

    init(storageURL: URL? = nil) {
        if let storageURL {
            self.fileURL = storageURL
        } else {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.fileURL = dir.appendingPathComponent("santini_fligths_store.json")
        }
        self.snapshot = Self.carregar(de: self.fileURL)
    }

    private static func carregar(de url: URL) -> LocalDatabaseSnapshot {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(LocalDatabaseSnapshot.self, from: data) else {
            return LocalDatabaseSnapshot()
        }
        return decoded
    }

    private func salvar() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private static func agoraISO() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f.string(from: Date())
    }

    private static func hojeISO() -> String {
        Formatadores.stringISO(Date())
    }

    // MARK: - CRUD de Rotas

    func listarRotas() -> [Rota] {
        snapshot.rotas
            .sorted { ($0.id ?? 0) > ($1.id ?? 0) }
            .map { enriquecer($0) }
    }

    func criarRota(_ payload: RotaPayload) -> Int {
        let rid = snapshot.nextRotaId
        snapshot.nextRotaId += 1

        let rota = Rota(
            id: rid,
            origem: payload.origem,
            destino: payload.destino,
            datas: payload.datas,
            dataVolta: payload.dataVolta,
            cidade: payload.cidade,
            noitesHotel: payload.noitesHotel,
            artista: payload.artista,
            pais: payload.pais,
            precoAlvo: payload.precoAlvo,
            notas: payload.notas,
            criadaEm: Self.agoraISO(),
            ultimaColeta: nil,
            ultimoErro: nil,
            coletando: false
        )
        snapshot.rotas.append(rota)
        salvar()
        return rid
    }

    func atualizarRota(id: Int, _ payload: RotaPayload) throws {
        guard let idx = snapshot.rotas.firstIndex(where: { $0.id == id }) else {
            throw APIError.servidorErro(404, "Rota não encontrada.")
        }
        var r = snapshot.rotas[idx]
        r.origem = payload.origem
        r.destino = payload.destino
        r.datas = payload.datas
        r.dataVolta = payload.dataVolta
        r.cidade = payload.cidade
        r.noitesHotel = payload.noitesHotel
        r.artista = payload.artista
        r.pais = payload.pais
        r.precoAlvo = payload.precoAlvo
        r.notas = payload.notas
        snapshot.rotas[idx] = r
        salvar()
    }

    func apagarRota(id: Int) {
        snapshot.rotas.removeAll { $0.id == id }
        snapshot.precos.removeAll { $0.rota == id }
        snapshot.alertas.removeAll { $0.rota == id }
        salvar()
    }

    private func enriquecer(_ rota: Rota) -> Rota {
        guard let rid = rota.id else { return rota }
        var copy = rota
        let voos = snapshot.precos.filter { $0.rota == rid && $0.tipo == "voo" }
        if let menor = voos.min(by: { a, b in
            if a.preco != b.preco { return a.preco < b.preco }
            return a.coleta > b.coleta
        }) {
            copy.menorPreco = menor.preco
            copy.menorData = menor.data
            copy.menorCompanhia = menor.detalhe
        } else {
            copy.menorPreco = nil
            copy.menorData = nil
            copy.menorCompanhia = nil
        }
        copy.alertasNaoLidos = snapshot.alertas.filter { $0.rota == rid && !$0.lido }.count
        return copy
    }

    // MARK: - Alertas

    func listarAlertas() -> [AlertaPreco] {
        let mapaRotas = Dictionary(uniqueKeysWithValues: snapshot.rotas.compactMap { r in
            r.id.map { ($0, r) }
        })
        return snapshot.alertas
            .sorted { $0.id > $1.id }
            .prefix(100)
            .map { alerta in
                var a = alerta
                if let r = mapaRotas[a.rota] {
                    a.origem = r.origem
                    a.destino = r.destino
                }
                return a
            }
    }

    func marcarAlertaLido(id: Int) {
        guard let idx = snapshot.alertas.firstIndex(where: { $0.id == id }) else { return }
        let old = snapshot.alertas[idx]
        snapshot.alertas[idx] = AlertaPreco(
            id: old.id,
            rota: old.rota,
            origem: old.origem,
            destino: old.destino,
            tipo: old.tipo,
            data: old.data,
            preco: old.preco,
            precoAnterior: old.precoAnterior,
            detalhe: old.detalhe,
            criadoEm: old.criadoEm,
            lido: true
        )
        salvar()
    }

    func marcarTodosLidos() {
        snapshot.alertas = snapshot.alertas.map { old in
            AlertaPreco(
                id: old.id,
                rota: old.rota,
                origem: old.origem,
                destino: old.destino,
                tipo: old.tipo,
                data: old.data,
                preco: old.preco,
                precoAnterior: old.precoAnterior,
                detalhe: old.detalhe,
                criadoEm: old.criadoEm,
                lido: true
            )
        }
        salvar()
    }

    private func avaliarAlerta(rota: Rota, dataISO: String, novoPreco: Double, detalhe: String, agoraISO: String) {
        guard let rid = rota.id else { return }
        let anteriores = snapshot.precos.filter { $0.rota == rid && $0.tipo == "voo" && $0.data == dataISO }
        let prevMin = anteriores.map(\.preco).min()
        let prevLast = anteriores.sorted(by: { $0.coleta > $1.coleta }).first?.preco
        let ultimoAlerta = snapshot.alertas.filter { $0.rota == rid && $0.data == dataISO }.max(by: { $0.id < $1.id })

        var tipoAlerta: String? = nil
        var precoRef: Double? = prevMin ?? prevLast

        if let alvo = rota.precoAlvo, novoPreco <= alvo {
            if !(ultimoAlerta?.tipo == "alvo" && (ultimoAlerta?.preco ?? .infinity) <= novoPreco) {
                tipoAlerta = "alvo"
                precoRef = alvo
            }
        } else if let minVal = prevMin, novoPreco < minVal * 0.98 {
            tipoAlerta = "recorde"
            precoRef = minVal
        } else if let lastVal = prevLast, novoPreco <= lastVal * 0.90 {
            tipoAlerta = "queda"
            precoRef = lastVal
        }

        if let tipoAlerta {
            let aid = snapshot.nextAlertaId
            snapshot.nextAlertaId += 1
            snapshot.alertas.append(
                AlertaPreco(
                    id: aid,
                    rota: rid,
                    origem: rota.origem,
                    destino: rota.destino,
                    tipo: tipoAlerta,
                    data: dataISO,
                    preco: novoPreco,
                    precoAnterior: precoRef,
                    detalhe: detalhe,
                    criadoEm: agoraISO,
                    lido: false
                )
            )
        }
    }

    // MARK: - Relatório

    func relatorio(id: Int) throws -> Relatorio {
        guard let rota = snapshot.rotas.first(where: { $0.id == id }) else {
            throw APIError.servidorErro(404, "Rota não encontrada.")
        }

        let voos = snapshot.precos.filter { $0.rota == id && $0.tipo == "voo" }
        let hoteis = snapshot.precos.filter { $0.rota == id && $0.tipo == "hotel" }

        // Menor preço por data (mantendo companhia exata da oferta mais barata)
        let porData = Dictionary(grouping: voos, by: \.data)
        let datasLinhas: [Linha] = porData.compactMap { (_, lista) in
            guard let m = lista.min(by: { a, b in
                if a.preco != b.preco { return a.preco < b.preco }
                return a.coleta > b.coleta
            }) else { return nil }
            return Linha(nome: m.data, preco: Self.arredondar(m.preco), detalhe: m.detalhe, coleta: m.coleta)
        }.sorted { a, b in
            if a.preco != b.preco { return a.preco < b.preco }
            return a.nome < b.nome
        }

        // Melhor dia da semana para comprar (média)
        let semana = ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"]
        let cal = Calendar(identifier: .gregorian)
        var gruposSemana: [Int: [Double]] = [:]
        for item in voos {
            if let d = Formatadores.parseISOComHora(item.coleta) {
                let wd = cal.component(.weekday, from: d) - 1 // 0 = domingo
                gruposSemana[wd, default: []].append(item.preco)
            }
        }
        let compraLinhas: [Linha] = gruposSemana.map { (wd, vals) in
            let media = vals.reduce(0, +) / Double(vals.count)
            return Linha(nome: semana[wd], preco: Self.arredondar(media), detalhe: "\(vals.count) coletas", coleta: nil)
        }.sorted { $0.preco < $1.preco }

        // Hotel (últimas 5 médias)
        let hotelLinhas: [Linha] = hoteis
            .sorted { $0.coleta > $1.coleta }
            .prefix(5)
            .map { Linha(nome: $0.data, preco: Self.arredondar($0.preco), detalhe: $0.detalhe, coleta: $0.coleta) }

        // Histórico cronológico
        let historicoOrd = voos.sorted { a, b in
            if a.coleta != b.coleta { return a.coleta < b.coleta }
            return a.data < b.data
        }
        let historico: [PontoHistorico] = historicoOrd.suffix(360).map {
            PontoHistorico(data: $0.data, coleta: $0.coleta, preco: Self.arredondar($0.preco), detalhe: $0.detalhe)
        }

        let menor = voos.map(\.preco).min().map(Self.arredondar)
        let maior = voos.map(\.preco).max().map(Self.arredondar)
        let media = voos.isEmpty ? nil : Self.arredondar(voos.map(\.preco).reduce(0, +) / Double(voos.count))
        var variacao: Double? = nil
        if let primeiro = historicoOrd.first?.preco, let ultimo = historicoOrd.last?.preco,
           historicoOrd.count >= 2, primeiro > 0 {
            variacao = ((ultimo - primeiro) / primeiro * 100.0 * 10.0).rounded() / 10.0
        }

        let alertasRota = snapshot.alertas
            .filter { $0.rota == id }
            .sorted { $0.id > $1.id }
            .prefix(20)
            .map { $0 }

        let urlStr = rota.datas.first.flatMap {
            Validadores.googleVoosURL(origem: rota.origem, destino: rota.destino, ida: $0, volta: rota.dataVolta)?.absoluteString
        }

        return Relatorio(
            datas: datasLinhas,
            compra: compraLinhas,
            hotel: hotelLinhas,
            historico: historico,
            alertas: alertasRota,
            estatisticas: Estatisticas(
                menorPreco: menor,
                maiorPreco: maior,
                precoMedio: media,
                totalColetas: voos.count,
                variacaoPercentual: variacao,
                ultimaColeta: rota.ultimaColeta,
                ultimoErro: rota.ultimoErro,
                coletando: rota.coletando ?? false
            ),
            googleVoosUrl: urlStr
        )
    }

    // MARK: - Coleta direta (SerpApi real ou modo demonstração)

    func coletarRota(id: Int, serpApiKey: String, demo: Bool) async throws {
        guard let idx = snapshot.rotas.firstIndex(where: { $0.id == id }) else {
            throw APIError.servidorErro(404, "Rota não encontrada.")
        }

        let key = serpApiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !demo && key.isEmpty {
            throw APIError.servidorErro(
                400,
                "Configure sua chave gratuita da SerpApi em Ajustes (ou ative o Modo Demonstração para testar)."
            )
        }

        let rota = snapshot.rotas[idx]
        snapshot.rotas[idx].coletando = true
        salvar()

        let agora = Self.agoraISO()
        let hoje = Self.hojeISO()
        let datasValidas = rota.datas.filter { $0 >= hoje }
        var novosRegistros: [PrecoRegistro] = []
        var erros: [String] = []

        for dataISO in datasValidas {
            if demo {
                let (preco, cia) = Self.gerarPrecoDemoVoo(rota: rota, dataISO: dataISO, agoraISO: agora)
                novosRegistros.append(
                    PrecoRegistro(rota: id, tipo: "voo", data: dataISO, coleta: agora, preco: preco, detalhe: cia)
                )
            } else {
                do {
                    var params = [
                        URLQueryItem(name: "engine", value: "google_flights"),
                        URLQueryItem(name: "departure_id", value: Self.codigosAeroporto(rota.origem)),
                        URLQueryItem(name: "arrival_id", value: Self.codigosAeroporto(rota.destino)),
                        URLQueryItem(name: "outbound_date", value: dataISO),
                        URLQueryItem(name: "type", value: rota.ehIdaEVolta ? "1" : "2"),
                    ]
                    if let volta = rota.dataVolta, !volta.isEmpty {
                        params.append(URLQueryItem(name: "return_date", value: volta))
                    }
                    let json = try await buscarSerpApi(params: params, apiKey: key)
                    let melhores = (json["best_flights"] as? [[String: Any]]) ?? []
                    let outras = (json["other_flights"] as? [[String: Any]]) ?? []
                    let ofertas = (melhores + outras).compactMap { oferta -> (Double, String)? in
                        guard let preco = Self.extrairNumero(oferta["price"]) else { return nil }
                        let voos = (oferta["flights"] as? [[String: Any]]) ?? []
                        let cia = (voos.first?["airline"] as? String) ?? "Companhia não informada"
                        return (preco, cia)
                    }
                    if let menor = ofertas.min(by: { $0.0 < $1.0 }) {
                        novosRegistros.append(
                            PrecoRegistro(
                                rota: id,
                                tipo: "voo",
                                data: dataISO,
                                coleta: agora,
                                preco: Self.arredondar(menor.0),
                                detalhe: menor.1
                            )
                        )
                    } else {
                        erros.append("Sem ofertas de voo para \(Formatadores.dataBR(dataISO)).")
                    }
                } catch {
                    erros.append("Voo \(Formatadores.dataBR(dataISO)): \(error.localizedDescription)")
                }
            }
        }

        if !rota.cidade.isEmpty, let checkin = datasValidas.first {
            let checkout: String
            if let v = rota.dataVolta, v > checkin {
                checkout = v
            } else if let dIn = Formatadores.parseISO(checkin),
                      let dOut = Calendar(identifier: .gregorian).date(byAdding: .day, value: max(rota.noitesHotel, 1), to: dIn) {
                checkout = Formatadores.stringISO(dOut)
            } else {
                checkout = checkin
            }

            if demo {
                let (precoH, detH) = Self.gerarPrecoDemoHotel(cidade: rota.cidade, dataISO: checkin, agoraISO: agora)
                novosRegistros.append(
                    PrecoRegistro(rota: id, tipo: "hotel", data: checkin, coleta: agora, preco: precoH, detalhe: detH)
                )
            } else if checkout > checkin {
                do {
                    let params = [
                        URLQueryItem(name: "engine", value: "google_hotels"),
                        URLQueryItem(name: "q", value: "hotéis em \(rota.cidade)"),
                        URLQueryItem(name: "check_in_date", value: checkin),
                        URLQueryItem(name: "check_out_date", value: checkout),
                    ]
                    let json = try await buscarSerpApi(params: params, apiKey: key)
                    let props = (json["properties"] as? [[String: Any]]) ?? []
                    let valores: [Double] = props.compactMap { prop in
                        let rate = prop["rate_per_night"] as? [String: Any]
                        return Self.extrairNumero(rate?["extracted_lowest"])
                    }
                    if !valores.isEmpty {
                        let media = Self.arredondar(valores.reduce(0, +) / Double(valores.count))
                        novosRegistros.append(
                            PrecoRegistro(
                                rota: id,
                                tipo: "hotel",
                                data: checkin,
                                coleta: agora,
                                preco: media,
                                detalhe: "média de \(valores.count) opções"
                            )
                        )
                    }
                } catch {
                    erros.append("Hotel: \(error.localizedDescription)")
                }
            }
        }

        if let currentIdx = snapshot.rotas.firstIndex(where: { $0.id == id }) {
            let rotaAtual = snapshot.rotas[currentIdx]
            for reg in novosRegistros where reg.tipo == "voo" {
                avaliarAlerta(rota: rotaAtual, dataISO: reg.data, novoPreco: reg.preco, detalhe: reg.detalhe, agoraISO: agora)
            }
            // Ao chegar preço real, descarta os simulados antigos desta rota
            if !demo && novosRegistros.contains(where: { $0.tipo == "voo" }) {
                snapshot.precos.removeAll { $0.rota == id && $0.detalhe.contains("(demo)") }
            }
            snapshot.precos.append(contentsOf: novosRegistros)
            snapshot.rotas[currentIdx].coletando = false
            snapshot.rotas[currentIdx].ultimaColeta = agora
            snapshot.rotas[currentIdx].ultimoErro = erros.isEmpty ? nil : erros.prefix(3).joined(separator: "; ")
            salvar()
        }

        if novosRegistros.isEmpty, let primeiroErro = erros.first {
            throw APIError.servidorErro(502, primeiroErro)
        }
    }

    private func buscarSerpApi(params: [URLQueryItem], apiKey: String) async throws -> [String: Any] {
        var comps = URLComponents(string: "https://serpapi.com/search.json")!
        comps.queryItems = params + [
            URLQueryItem(name: "currency", value: "BRL"),
            URLQueryItem(name: "hl", value: "pt-br"),
            URLQueryItem(name: "gl", value: "br"),
            URLQueryItem(name: "api_key", value: apiKey),
        ]
        guard let url = comps.url else { throw APIError.urlInvalida }
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse else {
            throw APIError.rede("Resposta inválida da SerpApi.")
        }
        let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        if let errMsg = obj["error"] as? String, !errMsg.isEmpty {
            if errMsg.contains("hasn't returned any results") {
                throw APIError.servidorErro(http.statusCode, "Nenhum voo encontrado para este trecho e data.")
            }
            throw APIError.servidorErro(http.statusCode, "SerpApi: \(errMsg)")
        }
        guard (200...299).contains(http.statusCode) else {
            throw APIError.servidorErro(http.statusCode, "Erro na SerpApi (HTTP \(http.statusCode)).")
        }
        return obj
    }

    func testarChaveSerpApi(_ apiKey: String) async throws -> SerpApiConta {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            throw APIError.servidorErro(400, "Cole sua chave da SerpApi antes de validar.")
        }
        var comps = URLComponents(string: "https://serpapi.com/account.json")!
        comps.queryItems = [URLQueryItem(name: "api_key", value: key)]
        guard let url = comps.url else { throw APIError.urlInvalida }
        var req = URLRequest(url: url)
        req.timeoutInterval = 12
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw APIError.rede("Resposta inválida da SerpApi.")
        }
        let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        if let errMsg = obj["error"] as? String, !errMsg.isEmpty {
            throw APIError.servidorErro(http.statusCode, "Chave inválida: \(errMsg)")
        }
        guard (200...299).contains(http.statusCode) else {
            throw APIError.servidorErro(http.statusCode, "Falha ao validar chave (HTTP \(http.statusCode)).")
        }
        let plano = (obj["plan_name"] as? String) ?? "SerpApi"
        let restantes = obj["total_searches_left"] as? Int
        return SerpApiConta(plano: plano, buscasRestantes: restantes)
    }

    func buscarShows(artista: String, pais: String, ticketmasterKey: String) async throws -> [Show] {
        let key = ticketmasterKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return [] }
        var comps = URLComponents(string: "https://app.ticketmaster.com/discovery/v2/events.json")!
        comps.queryItems = [
            URLQueryItem(name: "apikey", value: key),
            URLQueryItem(name: "keyword", value: artista),
            URLQueryItem(name: "countryCode", value: pais.uppercased()),
            URLQueryItem(name: "size", value: "15"),
        ]
        guard let url = comps.url else { return [] }
        let (data, resp) = try await session.data(from: url)
        guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw APIError.servidorErro(502, "Erro ao consultar a Ticketmaster.")
        }
        guard let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let embedded = payload["_embedded"] as? [String: Any],
              let events = embedded["events"] as? [[String: Any]] else {
            return []
        }
        return events.map { e in
            let start = ((e["dates"] as? [String: Any])?["start"] as? [String: Any])?["localDate"] as? String ?? ""
            let ranges = (e["priceRanges"] as? [[String: Any]]) ?? []
            let minPreco = Self.extrairNumero(ranges.first?["min"])
            let venues = ((e["_embedded"] as? [String: Any])?["venues"] as? [[String: Any]]) ?? []
            let cidade = (venues.first?["city"] as? [String: Any])?["name"] as? String
            return Show(
                nome: (e["name"] as? String) ?? "Evento",
                data: start,
                url: (e["url"] as? String) ?? "",
                preco: minPreco,
                local: cidade
            )
        }
    }

    // MARK: - Helpers

    // A SerpApi não aceita código de cidade (SAO, RIO, PAR): envia os aeroportos.
    static func codigosAeroporto(_ codigo: String) -> String {
        if let o = AirportCatalog.byCode(codigo), o.isAllAirports, !o.includedAirports.isEmpty {
            return o.includedAirports.joined(separator: ",")
        }
        return codigo
    }

    private static func arredondar(_ valor: Double) -> Double {
        (valor * 100.0).rounded() / 100.0
    }

    private static func extrairNumero(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let n = any as? NSNumber { return n.doubleValue }
        return nil
    }

    private static func gerarPrecoDemoVoo(rota: Rota, dataISO: String, agoraISO: String) -> (Double, String) {
        let cias = ["LATAM", "GOL", "Azul", "TAP", "Avianca"]
        let input = "\(rota.origem):\(rota.destino):\(dataISO):\(agoraISO.prefix(13))"
        let digest = Array(SHA256.hash(data: Data(input.utf8)))
        var base = 420.0 + (Double(digest[0]) / 255.0) * 680.0
        if rota.ehIdaEVolta { base *= 1.65 }
        let variacao = Double((Int(digest[1]) % 25) - 12) * 14.0
        let preco = arredondar(max(189.0, base + variacao))
        let cia = cias[Int(digest[2]) % cias.count]
        return (preco, "\(cia) (demo)")
    }

    private static func gerarPrecoDemoHotel(cidade: String, dataISO: String, agoraISO: String) -> (Double, String) {
        let input = "hotel:\(cidade):\(dataISO):\(agoraISO.prefix(10))"
        let digest = Array(SHA256.hash(data: Data(input.utf8)))
        let preco = arredondar(210.0 + (Double(digest[0]) / 255.0) * 440.0)
        let opcoes = 8 + (Int(digest[1]) % 15)
        return (preco, "média de \(opcoes) opções (demo)")
    }
}
