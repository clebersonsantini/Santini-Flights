import SwiftUI
import Charts

struct DetalheRotaView: View {
    let rotaInicial: Rota
    var onAlterado: (() -> Void)? = nil

    @State private var rota: Rota
    @State private var rel = Relatorio()
    @State private var shows: [Show] = []
    @State private var carregando = false
    @State private var coletando = false
    @State private var editando = false
    @State private var erro: String? = nil

    init(rotaInicial: Rota, onAlterado: (() -> Void)? = nil) {
        self.rotaInicial = rotaInicial
        self.onAlterado = onAlterado
        _rota = State(initialValue: rotaInicial)
    }

    var body: some View {
        List {
            if let erro {
                Section {
                    Label(erro, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Menor preço encontrado")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(Formatadores.preco(rel.estatisticas.menorPreco))
                                .font(.largeTitle.bold().monospacedDigit())
                                .foregroundStyle(Theme.accent)
                        }
                        Spacer()
                        if let v = rel.estatisticas.variacaoPercentual {
                            Text(String(format: "%+.1f%%", v))
                                .font(.subheadline.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(v <= 0 ? Theme.accent.opacity(0.2) : Color.red.opacity(0.2))
                                .foregroundStyle(v <= 0 ? Theme.accent : .red)
                                .clipShape(Capsule())
                        }
                    }

                    HStack(spacing: 16) {
                        StatMini(titulo: "Média", valor: Formatadores.preco(rel.estatisticas.precoMedio))
                        StatMini(titulo: "Maior", valor: Formatadores.preco(rel.estatisticas.maiorPreco))
                        StatMini(titulo: "Coletas", valor: "\(rel.estatisticas.totalColetas)")
                    }

                    if let ultima = rel.estatisticas.ultimaColeta {
                        Text("Última coleta: \(Formatadores.dataHoraCurta(ultima))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    if let aviso = rel.estatisticas.ultimoErro, !aviso.isEmpty {
                        Text("Último aviso: \(aviso)")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
                .padding(.vertical, 4)

                Button {
                    Task { await coletarAgora() }
                } label: {
                    HStack {
                        if coletando {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(coletando ? "Atualizando preços..." : "Atualizar preços agora")
                    }
                }
                .disabled(coletando)

                if let url = linkGoogleVoos {
                    Link(destination: url) {
                        Label("Abrir rota no Google Voos", systemImage: "safari")
                    }
                }
            }

            if rel.historico.count >= 2 {
                Section("Evolução de preço") {
                    Chart(rel.historico) { ponto in
                        LineMark(
                            x: .value("Coleta", ponto.dataColeta ?? Date()),
                            y: .value("Preço", ponto.preco),
                            series: .value("Data", ponto.data)
                        )
                        .foregroundStyle(by: .value("Data", Formatadores.dataBR(ponto.data)))
                        .interpolationMethod(.catmullRom)
                        .symbol(Circle().strokeBorder(lineWidth: 1.5))
                    }
                    .chartYAxisLabel("BRL")
                    .frame(height: 190)
                    .padding(.vertical, 6)
                }
            }

            secaoLinhas("Datas de voo mais baratas", rel.datas, formatarData: true)
            secaoLinhas("Melhor dia para comprar (média)", rel.compra, formatarData: false)
            secaoLinhas("Hospedagem (diária média)", rel.hotel, formatarData: true)

            if !rota.artista.isEmpty {
                Section("Shows: \(rota.artista)") {
                    if shows.isEmpty {
                        Text("Nenhum evento encontrado (verifique a TICKETMASTER_KEY no servidor).")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(shows) { show in
                        if let u = URL(string: show.url), !show.url.isEmpty {
                            Link(destination: u) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(show.nome)
                                            .font(.subheadline.bold())
                                        Text([Formatadores.dataBR(show.data), show.local ?? ""]
                                            .filter { !$0.isEmpty }
                                            .joined(separator: " • "))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if let p = show.preco {
                                        Text(Formatadores.preco(p))
                                            .font(.caption.bold())
                                            .foregroundStyle(Theme.accent)
                                    }
                                }
                            }
                        } else {
                            Text("\(Formatadores.dataBR(show.data)) \(show.nome)")
                        }
                    }
                }
            }
        }
        .navigationTitle(rota.titulo)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Editar") { editando = true }
            }
        }
        .sheet(isPresented: $editando) {
            NovaRotaView(rotaEdicao: rota) {
                Task {
                    await carregar()
                    onAlterado?()
                }
            }
        }
        .refreshable { await carregar() }
        .task { await carregar() }
    }

    private var linkGoogleVoos: URL? {
        if let raw = rel.googleVoosUrl, let url = URL(string: raw) {
            return url
        }
        guard let primeira = rota.datas.first else { return nil }
        return Validadores.googleVoosURL(
            origem: rota.origem,
            destino: rota.destino,
            ida: primeira,
            volta: rota.dataVolta
        )
    }

    @ViewBuilder
    private func secaoLinhas(_ titulo: String, _ linhas: [Linha], formatarData: Bool) -> some View {
        Section(titulo) {
            if linhas.isEmpty {
                Text("Ainda sem dados.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(linhas) { item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(formatarData ? Formatadores.dataBR(item.nome) : item.nome.capitalized)
                            .font(.subheadline.bold())
                        Text(item.detalhe)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(Formatadores.preco(item.preco))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(Theme.accent)
                }
            }
        }
    }

    private func carregar() async {
        guard let id = rota.id else { return }
        carregando = true
        defer { carregando = false }

        do {
            rel = try await APIClient.shared.relatorio(id: id)
            erro = nil
        } catch {
            erro = error.localizedDescription
        }

        if let listaRotas = try? await APIClient.shared.listarRotas(),
           let atualizada = listaRotas.first(where: { $0.id == id }) {
            rota = atualizada
        }

        if !rota.artista.isEmpty {
            shows = (try? await APIClient.shared.buscarShows(artista: rota.artista, pais: rota.pais)) ?? []
        }
    }

    private func coletarAgora() async {
        guard let id = rota.id else { return }
        coletando = true
        defer { coletando = false }
        do {
            try await APIClient.shared.coletarAgora(id: id)
            await carregar()
            onAlterado?()
        } catch {
            erro = error.localizedDescription
        }
    }
}

private struct StatMini: View {
    let titulo: String
    let valor: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titulo)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(valor)
                .font(.subheadline.bold().monospacedDigit())
        }
    }
}
