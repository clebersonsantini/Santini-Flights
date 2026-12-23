import SwiftUI

struct ConfiguracoesView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var testando = false
    @State private var resultadoTeste: String? = nil
    @State private var testeOk = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("URL do servidor", text: $settings.serverURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("Token (APP_TOKEN)", text: $settings.token)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button {
                        Task { await testarConexao() }
                    } label: {
                        HStack {
                            if testando {
                                ProgressView()
                            } else {
                                Image(systemName: "network")
                            }
                            Text(testando ? "Testando..." : "Testar conexão")
                        }
                    }
                    .disabled(testando)

                    if let resultadoTeste {
                        Label(resultadoTeste, systemImage: testeOk ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(testeOk ? Theme.accent : .red)
                    }
                } header: {
                    Text("Servidor Santini fligths")
                } footer: {
                    Text("O token fica salvo com segurança no Keychain do iPhone. Fora de casa, utilize uma URL HTTPS.")
                }

                Section("Notificações") {
                    Toggle("Lembretes diários (8h30 e 20h30)", isOn: $settings.lembretesAtivos)
                        .onChange(of: settings.lembretesAtivos) { _, novoValor in
                            Task {
                                await NotificationManager.shared.configurarLembretes(ativos: novoValor)
                            }
                        }
                }

                Section("Sobre") {
                    LabeledContent("Aplicativo", value: "Santini fligths")
                    LabeledContent("Versão", value: "1.0.0 (1)")
                    LabeledContent("Compatibilidade", value: "iOS 17+ / iPhone 17 Pro Max")
                }
            }
            .navigationTitle("Ajustes")
        }
    }

    private func testarConexao() async {
        testando = true
        defer { testando = false }
        do {
            let saude = try await APIClient.shared.health()
            _ = try await APIClient.shared.listarRotas()
            testeOk = true
            let modo = saude.demo ? " • modo demo" : ""
            resultadoTeste = "Conectado a \(saude.app) v\(saude.versao)\(modo)."
        } catch {
            testeOk = false
            resultadoTeste = error.localizedDescription
        }
    }
}
