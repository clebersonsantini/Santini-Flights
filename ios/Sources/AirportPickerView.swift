import SwiftUI

struct AirportPickerView: View {
    let titulo: String
    @Binding var codigoSelecionado: String

    @Environment(\.dismiss) private var dismiss
    @State private var busca = ""

    private var resultados: [AirportOption] {
        AirportCatalog.search(busca)
    }

    private var codigoPersonalizado: String? {
        let limpo = busca.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard Validadores.iataValido(limpo), AirportCatalog.byCode(limpo) == nil else {
            return nil
        }
        return limpo
    }

    var body: some View {
        NavigationStack {
            List {
                if let custom = codigoPersonalizado {
                    Section("Código personalizado") {
                        Button {
                            selecionar(custom)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(Theme.accent)
                                    .font(.title3)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Usar código \(custom)")
                                        .font(.subheadline.bold())
                                        .foregroundStyle(.primary)
                                    Text("Buscar diretamente pelo código IATA informado")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(custom)
                                    .font(.caption.bold().monospaced())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Theme.accent.opacity(0.2))
                                    .foregroundStyle(Theme.accent)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                            }
                        }
                    }
                }

                Section(busca.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Populares" : "Resultados") {
                    if resultados.isEmpty && codigoPersonalizado == nil {
                        ContentUnavailableView(
                            "Nenhum aeroporto encontrado",
                            systemImage: "magnifyingglass",
                            description: Text("Digite o nome da cidade (ex.: São Paulo, Rio, Lisboa) ou o código IATA de 3 letras.")
                        )
                    } else {
                        ForEach(resultados) { opcao in
                            Button {
                                selecionar(opcao.code)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: opcao.isAllAirports ? "building.2.fill" : "airplane")
                                        .foregroundStyle(opcao.isAllAirports ? Theme.sky : Theme.accent)
                                        .frame(width: 24)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(opcao.tituloExibicao)
                                            .font(opcao.isAllAirports ? .subheadline.bold() : .subheadline)
                                            .foregroundStyle(.primary)
                                        Text(opcao.subtitulo)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Text(opcao.code)
                                        .font(.caption.bold().monospaced())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            codigoSelecionado.uppercased() == opcao.code
                                            ? Theme.accent
                                            : Color.secondary.opacity(0.16)
                                        )
                                        .foregroundStyle(
                                            codigoSelecionado.uppercased() == opcao.code
                                            ? .black
                                            : .primary
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .navigationTitle(titulo)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $busca,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Cidade, aeroporto ou código IATA"
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
        }
    }

    private func selecionar(_ codigo: String) {
        codigoSelecionado = codigo.uppercased()
        dismiss()
    }
}
