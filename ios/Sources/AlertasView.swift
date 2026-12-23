import SwiftUI

struct AlertasView: View {
    @Binding var alertasNaoLidos: Int

    @State private var alertas: [AlertaPreco] = []
    @State private var erro: String? = nil

    var body: some View {
        NavigationStack {
            List {
                if let erro {
                    Text(erro)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                ForEach(alertas) { alerta in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: alerta.icone)
                            .foregroundStyle(alerta.lido ? .secondary : Theme.accent)
                            .font(.title3)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(alerta.tituloTipo)
                                    .font(.subheadline.bold())
                                if let o = alerta.origem, let d = alerta.destino {
                                    Text("• \(o) → \(d)")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text("\(Formatadores.dataBR(alerta.data)) • \(alerta.detalhe)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Formatadores.preco(alerta.preco))
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundStyle(Theme.accent)
                            if let ant = alerta.precoAnterior {
                                Text("ref. \(Formatadores.preco(ant))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .opacity(alerta.lido ? 0.6 : 1.0)
                    .swipeActions {
                        if !alerta.lido {
                            Button("Lido") {
                                Task { await marcarLido(alerta.id) }
                            }
                            .tint(Theme.accent)
                        }
                    }
                }
            }
            .overlay {
                if alertas.isEmpty && erro == nil {
                    ContentUnavailableView(
                        "Sem alertas no momento",
                        systemImage: "bell.slash",
                        description: Text("Quando uma passagem cair ou atingir seu preço-alvo, o aviso aparecerá aqui.")
                    )
                }
            }
            .navigationTitle("Alertas")
            .toolbar {
                if alertas.contains(where: { !$0.lido }) {
                    Button("Ler todos") {
                        Task { await marcarTodos() }
                    }
                }
            }
            .refreshable { await carregar() }
            .task { await carregar() }
        }
    }

    private func carregar() async {
        do {
            alertas = try await APIClient.shared.listarAlertas()
            alertasNaoLidos = alertas.filter { !$0.lido }.count
            erro = nil
        } catch {
            erro = error.localizedDescription
        }
    }

    private func marcarLido(_ id: Int) async {
        try? await APIClient.shared.marcarAlertaLido(id: id)
        await carregar()
    }

    private func marcarTodos() async {
        try? await APIClient.shared.marcarTodosLidos()
        await carregar()
    }
}
