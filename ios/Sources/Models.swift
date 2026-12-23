import Foundation

struct Rota: Codable, Identifiable, Hashable {
    var id: Int?
    var origem: String = "CGR"
    var destino: String = ""
    var datas: [String] = []
    var dataVolta: String? = nil
    var cidade: String = ""
    var noitesHotel: Int = 1
    var artista: String = ""
    var pais: String = "BR"
    var precoAlvo: Double? = nil
    var notas: String = ""

    // Campos retornados pelo servidor em GET /rotas
    var criadaEm: String? = nil
    var ultimaColeta: String? = nil
    var ultimoErro: String? = nil
    var coletando: Bool? = nil
    var menorPreco: Double? = nil
    var menorData: String? = nil
    var menorCompanhia: String? = nil
    var alertasNaoLidos: Int? = nil

    enum CodingKeys: String, CodingKey {
        case id, origem, destino, datas, cidade, artista, pais, notas, coletando
        case dataVolta = "data_volta"
        case noitesHotel = "noites_hotel"
        case precoAlvo = "preco_alvo"
        case criadaEm = "criada_em"
        case ultimaColeta = "ultima_coleta"
        case ultimoErro = "ultimo_erro"
        case menorPreco = "menor_preco"
        case menorData = "menor_data"
        case menorCompanhia = "menor_companhia"
        case alertasNaoLidos = "alertas_nao_lidos"
    }

    var titulo: String { "\(origem) → \(destino)" }
    var ehIdaEVolta: Bool { dataVolta != nil && !(dataVolta?.isEmpty ?? true) }
}

struct RotaPayload: Codable {
    var origem: String
    var destino: String
    var datas: [String]
    var dataVolta: String?
    var cidade: String
    var noitesHotel: Int
    var artista: String
    var pais: String
    var precoAlvo: Double?
    var notas: String

    enum CodingKeys: String, CodingKey {
        case origem, destino, datas, cidade, artista, pais, notas
        case dataVolta = "data_volta"
        case noitesHotel = "noites_hotel"
        case precoAlvo = "preco_alvo"
    }

    init(from rota: Rota) {
        self.origem = rota.origem.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.destino = rota.destino.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.datas = Array(Set(rota.datas)).sorted()
        let v = rota.dataVolta?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.dataVolta = (v?.isEmpty ?? true) ? nil : v
        self.cidade = rota.cidade.trimmingCharacters(in: .whitespacesAndNewlines)
        self.noitesHotel = min(max(rota.noitesHotel, 1), 30)
        self.artista = rota.artista.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = rota.pais.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.pais = p.isEmpty ? "BR" : p
        self.precoAlvo = rota.precoAlvo
        self.notas = rota.notas.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func validar() -> String? {
        guard Validadores.iataValido(origem) else {
            return "A origem deve ter exatamente 3 letras (ex.: CGR)."
        }
        guard Validadores.iataValido(destino) else {
            return "O destino deve ter exatamente 3 letras (ex.: GRU)."
        }
        guard origem != destino else {
            return "Origem e destino precisam ser diferentes."
        }
        guard !datas.isEmpty else {
            return "Adicione pelo menos uma data de ida."
        }
        if let volta = dataVolta {
            for d in datas where volta < d {
                return "A data de volta não pode ser anterior à ida (\(Formatadores.dataBR(d)))."
            }
        }
        if let alvo = precoAlvo, alvo <= 0 {
            return "O preço-alvo deve ser maior que zero."
        }
        return nil
    }
}

struct Linha: Codable, Hashable, Identifiable {
    var id: String { "\(nome)-\(preco)-\(detalhe)-\(coleta ?? "")" }
    let nome: String
    let preco: Double
    let detalhe: String
    let coleta: String?
}

struct PontoHistorico: Codable, Hashable, Identifiable {
    var id: String { "\(coleta)-\(data)-\(preco)" }
    let data: String
    let coleta: String
    let preco: Double
    let detalhe: String

    var dataColeta: Date? {
        Formatadores.parseISOComHora(coleta)
    }
}

struct Estatisticas: Codable, Hashable {
    var menorPreco: Double? = nil
    var maiorPreco: Double? = nil
    var precoMedio: Double? = nil
    var totalColetas: Int = 0
    var variacaoPercentual: Double? = nil
    var ultimaColeta: String? = nil
    var ultimoErro: String? = nil
    var coletando: Bool = false

    enum CodingKeys: String, CodingKey {
        case coletando
        case menorPreco = "menor_preco"
        case maiorPreco = "maior_preco"
        case precoMedio = "preco_medio"
        case totalColetas = "total_coletas"
        case variacaoPercentual = "variacao_percentual"
        case ultimaColeta = "ultima_coleta"
        case ultimoErro = "ultimo_erro"
    }
}

struct AlertaPreco: Codable, Identifiable, Hashable {
    let id: Int
    let rota: Int
    var origem: String? = nil
    var destino: String? = nil
    let tipo: String
    let data: String
    let preco: Double
    let precoAnterior: Double?
    let detalhe: String
    let criadoEm: String
    let lido: Bool

    enum CodingKeys: String, CodingKey {
        case id, rota, origem, destino, tipo, data, preco, detalhe, lido
        case precoAnterior = "preco_anterior"
        case criadoEm = "criado_em"
    }

    var tituloTipo: String {
        switch tipo {
        case "alvo": return "Preço-alvo atingido"
        case "recorde": return "Novo menor preço"
        case "queda": return "Queda forte de preço"
        default: return "Alerta de preço"
        }
    }

    var icone: String {
        switch tipo {
        case "alvo": return "target"
        case "recorde": return "trophy.fill"
        default: return "arrow.down.right.circle.fill"
        }
    }
}

struct Relatorio: Codable {
    var datas: [Linha] = []
    var compra: [Linha] = []
    var hotel: [Linha] = []
    var historico: [PontoHistorico] = []
    var alertas: [AlertaPreco] = []
    var estatisticas: Estatisticas = Estatisticas()
    var googleVoosUrl: String? = nil

    enum CodingKeys: String, CodingKey {
        case datas, compra, hotel, historico, alertas, estatisticas
        case googleVoosUrl = "google_voos_url"
    }
}

struct Show: Codable, Hashable, Identifiable {
    var id: String { "\(nome)-\(data)-\(url)" }
    let nome: String
    let data: String
    let url: String
    let preco: Double?
    let local: String?
}

struct StatusSaude: Codable {
    let status: String
    let app: String
    let versao: String
    let fuso: String
    let demo: Bool
    let serpapiConfigurada: Bool
    let ticketmasterConfigurada: Bool

    enum CodingKeys: String, CodingKey {
        case status, app, versao, fuso, demo
        case serpapiConfigurada = "serpapi_configurada"
        case ticketmasterConfigurada = "ticketmaster_configurada"
    }
}

struct RespostaRotaID: Codable {
    let id: Int
    let status: String?
}

enum Validadores {
    static func iataValido(_ valor: String) -> Bool {
        let code = valor.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard code.count == 3 else { return false }
        return code.unicodeScalars.allSatisfy { scalar in
            scalar.value >= 65 && scalar.value <= 90
        }
    }

    static func paisValido(_ valor: String) -> Bool {
        let code = valor.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard code.count == 2 else { return false }
        return code.unicodeScalars.allSatisfy { scalar in
            scalar.value >= 65 && scalar.value <= 90
        }
    }

    static func googleVoosURL(origem: String, destino: String, ida: String, volta: String?) -> URL? {
        let query: String
        if let v = volta, !v.isEmpty {
            query = "Flights from \(origem) to \(destino) on \(ida) returning \(v)"
        } else {
            query = "One-way flights from \(origem) to \(destino) on \(ida)"
        }
        var comps = URLComponents(string: "https://www.google.com/travel/flights")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "curr", value: "BRL"),
            URLQueryItem(name: "hl", value: "pt-BR"),
        ]
        return comps?.url
    }
}

enum Formatadores {
    static let moedaBRL: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.currencyCode = "BRL"
        f.locale = Locale(identifier: "pt_BR")
        return f
    }()

    private static let isoData: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let brData: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd/MM/yyyy"
        return f
    }()

    private static let isoDateTime = ISO8601DateFormatter()

    static func preco(_ valor: Double?) -> String {
        guard let v = valor else { return "—" }
        return moedaBRL.string(from: NSNumber(value: v)) ?? String(format: "R$ %.2f", v)
    }

    static func stringISO(_ date: Date) -> String {
        isoData.string(from: date)
    }

    static func parseISO(_ valor: String) -> Date? {
        isoData.date(from: String(valor.prefix(10)))
    }

    static func dataBR(_ iso: String) -> String {
        guard let d = parseISO(iso) else { return iso }
        return brData.string(from: d)
    }

    static func parseISOComHora(_ valor: String) -> Date? {
        isoDateTime.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoDateTime.date(from: valor) { return d }
        isoDateTime.formatOptions = [.withInternetDateTime]
        if let d = isoDateTime.date(from: valor) { return d }
        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return fallback.date(from: String(valor.prefix(16)))
    }

    static func dataHoraCurta(_ iso: String?) -> String {
        guard let iso = iso, !iso.isEmpty else { return "—" }
        let s = iso.replacingOccurrences(of: "T", with: " ")
        guard s.count >= 16 else { return dataBR(iso) }
        return "\(dataBR(String(s.prefix(10)))) às \(s.dropFirst(11).prefix(5))"
    }
}
