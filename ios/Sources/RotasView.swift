import SwiftUI

struct RotasView: View {
    @Binding var alertasNaoLidos: Int

    @State private var rotas: [Rota] = []
    @State private var busca = ""
    @State private var carregando = false
    @State private var mostrandoNova = false
    @State private var erro: String? = nil
    @State private var demoAtivo = false
    @State private var rotaParaApagar: Rota? = nil

    private var rotasFiltradas: [Rota] {
        let termo = busca.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !termo.isEmpty else { return rotas }
        return rotas.filter {
            $0.origem.contains(termo)
            || $0.destino.contains(termo)
            || $0.cidade.uppercased().contains(termo)
            || $0.artista.uppercased().contains(termo)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if demoAtivo {
                    Label("Modo demonstração ativo (preços simulados).", systemImage: "sparkles")
                        .font(.footnote)
                        .foregroundStyle(Theme.accent)
                }

                if let erro {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Atenção", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.red)
                        Text(erro)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                ForEach(rotasFiltradas) { rota in
                    NavigationLink {
                        DetalheRotaView(rotaInicial: rota) {
                            Task { await carregar() }
                        }
                    } label: {
                        RotaRowView(rota: rota)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            rotaParaApagar = rota
                        } label: {
                            Label("Apagar", systemImage: "trash")
                        }
                    }
                }
            }
            .overlay {
                if !carregando && rotas.isEmpty && erro == nil {
                    ContentUnavailableView {
                        Label("Nenhuma rota ainda", systemImage: "airplane.departure")
                    } description: {
                        Text("Adicione uma rota para monitorar passagens, hospedagem e shows.")
                    } actions: {
                        Button("Adicionar primeira rota") {
                            mostrandoNova = true
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle("Santini fligths")
            .searchable(text: $busca, prompt: "Buscar IATA, cidade ou artista")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        mostrandoNova = true
                    } label: {
                        Label("Nova rota", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $mostrandoNova, onDismiss: {
                Task { await carregar() }
            }) {
                NovaRotaView()
            }
            .confirmationDialog(
                "Apagar rota \(rotaParaApagar?.titulo ?? "")?",
                isPresented: Binding(
                    get: { rotaParaApagar != nil },
                    set: { if !$0 { rotaParaApagar = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Apagar rota e histórico", role: .destructive) {
                    if let id = rotaParaApagar?.id {
                        Task { await apagar(id: id) }
                    }
                }
                Button("Cancelar", role: .cancel) {}
            }
            .refreshable {
                await carregar()
            }
            .task {
                await carregar()
            }
        }
    }

    private func carregar() async {
        carregando = true
        defer { carregando = false }

        if let saude = try? await APIClient.shared.health() {
            demoAtivo = saude.demo
        }

        do {
            let lista = try await APIClient.shared.listarRotas()
            rotas = lista
            alertasNaoLidos = lista.reduce(0) { $0 + ($1.alertasNaoLidos ?? 0) }
            erro = nil
            if let alertas = try? await APIClient.shared.listarAlertas() {
                await NotificationManager.shared.notificarNovosAlertas(alertas)
            }
        } catch {
            self.erro = error.localizedDescription
        }
    }

    private func apagar(id: Int) async {
        do {
            try await APIClient.shared.apagarRota(id: id)
            await carregar()
        } catch {
            self.erro = error.localizedDescription
        }
    }
}

private struct RotaRowView: View {
    let rota: Rota

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(rota.titulo)
                        .font(.headline)
                    if let unread = rota.alertasNaoLidos, unread > 0 {
                        Text("\(unread)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accent)
                            .foregroundStyle(.black)
                            .clipShape(Capsule())
                    }
                }

                Text(rota.datas.map(Formatadores.dataBR).joined(separator: " • "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: 8) {
                    Label(
                        rota.ehIdaEVolta ? "Ida e volta" : "Só ida",
                        systemImage: rota.ehIdaEVolta ? "arrow.left.arrow.right" : "arrow.right"
                    )
                    if !rota.cidade.isEmpty {
                        Label(rota.cidade, systemImage: "bed.double")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)

                if rota.coletando == true {
                    HStack(spacing: 4) {
                        ProgressView().scaleEffect(0.7)
                        Text("Atualizando preços...")
                    }
                    .font(.caption2)
                    .foregroundStyle(Theme.sky)
                } else if let err = rota.ultimoErro, !err.isEmpty {
                    Text("Aviso: \(err)")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(Formatadores.preco(rota.menorPreco))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(rota.menorPreco != nil ? Theme.accent : .secondary)
                if let cia = rota.menorCompanhia, !cia.isEmpty {
                    Text(cia)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if let alvo = rota.precoAlvo {
                    Text("Alvo \(Formatadores.preco(alvo))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
