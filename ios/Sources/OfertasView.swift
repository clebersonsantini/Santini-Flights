import SwiftUI
import Charts

struct Oferta: Identifiable {
    let rota: Rota
    let data: String
    let preco: Double
    let cia: String
    var id: String { "\(rota.id ?? 0)-\(data)" }
}

struct PontoComparativo: Identifiable {
    let trecho: String
    let coleta: Date
    let preco: Double
    var id: String { "\(trecho)-\(coleta.timeIntervalSince1970)" }
}

enum LinksCompra {
    static func gerar(_ o: Oferta) -> [(String, URL)] {
        let origem = o.rota.origem, destino = o.rota.destino
        let volta = o.rota.dataVolta.flatMap { $0.isEmpty ? nil : $0 }
        let trecho = "\(origem)-\(destino)/\(o.data)" + (volta.map { "/" + $0 } ?? "")
        func curta(_ iso: String) -> String { String(iso.replacingOccurrences(of: "-", with: "").dropFirst(2)) }
        let sky = "\(origem.lowercased())/\(destino.lowercased())/\(curta(o.data))/" + (volta.map { curta($0) + "/" } ?? "")

        var lista: [(String, URL)] = []
        if let u = Validadores.googleVoosURL(origem: origem, destino: destino, ida: o.data, volta: volta) {
            lista.append(("Google Voos", u))
        }
        for (nome, texto) in [
            ("Kayak", "https://www.kayak.com.br/flights/\(trecho)"),
            ("Momondo", "https://www.momondo.com.br/flight-search/\(trecho)"),
            ("Skyscanner", "https://www.skyscanner.com.br/transport/flights/\(sky)")
        ] {
            if let u = URL(string: texto) { lista.append((nome, u)) }
        }
        if let cia = CatalogoSites.companhia(o.cia) { lista.append((cia.nome, cia.url)) }
        return lista
    }
}

struct OfertasView: View {
    @State private var ofertas: [Oferta] = []
    @State private var pontos: [PontoComparativo] = []
    @State private var carregando = false
    @State private var atualizando = false
    @State private var aviso: String? = nil

    private var menorPorTrecho: [Oferta] {
        Dictionary(grouping: ofertas, by: { $0.rota.titulo })
            .compactMap { $0.value.min { $0.preco < $1.preco } }
            .sorted { $0.preco < $1.preco }
    }

    var body: some View {
        NavigationStack {
            List {
                if let aviso {
                    Text(aviso).font(.footnote).foregroundStyle(.orange)
                }
                if ofertas.isEmpty && !carregando {
                    Text("Cadastre uma rota e atualize os preços para ver as ofertas.")
                        .foregroundStyle(.secondary)
                }
                if !menorPorTrecho.isEmpty {
                    Section("Comparativo entre rotas") {
                        Chart(menorPorTrecho) { o in
                            BarMark(x: .value("Preço", o.preco), y: .value("Trecho", o.rota.titulo))
                                .annotation(position: .overlay) {
                                    Text(Formatadores.preco(o.preco)).font(.caption2.bold()).foregroundStyle(.white)
                                }
                        }
                        .frame(height: CGFloat(menorPorTrecho.count) * 44 + 30)
                    }
                }
                if pontos.count >= 2 {
                    Section("Evolução do menor preço") {
                        Chart(pontos) { p in
                            LineMark(x: .value("Coleta", p.coleta), y: .value("Preço", p.preco))
                                .foregroundStyle(by: .value("Trecho", p.trecho))
                            PointMark(x: .value("Coleta", p.coleta), y: .value("Preço", p.preco))
                                .foregroundStyle(by: .value("Trecho", p.trecho))
                        }
                        .frame(height: 220)
                    }
                }
                if !ofertas.isEmpty {
                    Section("Mais baratas (toque para comprar)") {
                        ForEach(ofertas.sorted { $0.preco < $1.preco }) { o in
                            DisclosureGroup {
                                ForEach(LinksCompra.gerar(o), id: \.0) { item in
                                    Link("Abrir em \(item.0)", destination: item.1)
                                }
                                ShareLink("Compartilhar oferta",
                                          item: "\(o.rota.titulo) em \(Formatadores.dataBR(o.data)): \(Formatadores.preco(o.preco)) (\(o.cia))")
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(o.rota.titulo).font(.headline)
                                        Text("\(Formatadores.dataBR(o.data)) • \(o.cia)")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(Formatadores.preco(o.preco))
                                        .font(.headline.monospacedDigit()).foregroundStyle(Theme.accent)
                                }
                            }
                        }
                    }
                    Text("Confirme o preço final, bagagem e taxas no site antes de pagar.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ofertas")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await atualizarTudo() }
                    } label: {
                        if atualizando { ProgressView() } else { Image(systemName: "arrow.clockwise") }
                    }
                    .disabled(atualizando)
                }
            }
            .refreshable { await carregar() }
            .onAppear { Task { await carregar() } }
        }
    }

    private func atualizarTudo() async {
        atualizando = true
        defer { atualizando = false }
        var falha: String? = nil
        for rota in (try? await APIClient.shared.listarRotas()) ?? [] {
            guard let id = rota.id else { continue }
            do { try await APIClient.shared.coletarAgora(id: id) }
            catch { falha = "\(rota.titulo): \(error.localizedDescription)" }
        }
        await carregar()
        if let falha { aviso = falha }
    }

    private func carregar() async {
        carregando = true
        defer { carregando = false }
        do {
            var novas: [Oferta] = []
            var linha: [PontoComparativo] = []
            let hoje = Formatadores.stringISO(Date())
            for rota in try await APIClient.shared.listarRotas() {
                guard let id = rota.id else { continue }
                let historico = try await APIClient.shared.relatorio(id: id).historico
                    .filter { rota.datas.contains($0.data) && $0.data >= hoje }
                for (data, lista) in Dictionary(grouping: historico, by: \.data) {
                    if let p = lista.max(by: { $0.coleta < $1.coleta }) {
                        novas.append(Oferta(rota: rota, data: data, preco: p.preco, cia: p.detalhe))
                    }
                }
                for (_, lista) in Dictionary(grouping: historico, by: \.coleta) {
                    if let p = lista.min(by: { $0.preco < $1.preco }), let quando = p.dataColeta {
                        linha.append(PontoComparativo(trecho: rota.titulo, coleta: quando, preco: p.preco))
                    }
                }
            }
            ofertas = novas
            pontos = linha.sorted { $0.coleta < $1.coleta }
            aviso = nil
        } catch {
            aviso = error.localizedDescription
        }
    }
}
