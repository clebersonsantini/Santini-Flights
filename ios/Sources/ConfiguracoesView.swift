import SwiftUI

struct ConfiguracoesView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var testando = false
    @State private var resultadoTeste: String? = nil
    @State private var testeOk = false

    var body: some View {
        NavigationStack {
            Form {
                if settings.usandoURLExemplo {
                    Section {
                        Label {
                            Text("O endereço **192.168.0.10** é apenas um exemplo. O app precisa se conectar ao **servidor Python** (`servidor/server.py`) ligado na sua rede ou hospedado com HTTPS.")
                                .font(.footnote)
                        } icon: {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }

                Section {
                    TextField("URL do servidor (ex.: https://...)", text: $settings.serverURL)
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

                Section("Como ativar o servidor") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("1. **Na mesma rede Wi-Fi:** rode `uvicorn server:app --host 0.0.0.0 --port 8000` na pasta `servidor/` e coloque aqui o IP real do computador (ex.: `http://192.168.1.25:8000`).")
                        Text("2. **Em qualquer lugar (4G/5G):** hospede o `servidor/Dockerfile` no Render, Railway ou VPS com HTTPS e cole a URL aqui.")
                        Text("3. **Sem gastar cota SerpApi:** defina `DEMO_MODE=true` no servidor para testar todas as buscas.")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
                    LabeledContent("Versão", value: "1.0.1 (2)")
                    LabeledContent("Compatibilidade", value: "iOS 17+ / iPhone 17 Pro Max")
                }
            }
            .navigationTitle("Ajustes")
        }
    }

    private func testarConexao() async {
        testando = true
        resultadoTeste = nil
        defer { testando = false }

        do {
            let saude = try await APIClient.shared.health(timeout: 10)
            if settings.token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                testeOk = false
                resultadoTeste = "Servidor encontrado (\(saude.app) v\(saude.versao)), mas falta preencher o campo Token (APP_TOKEN)."
                return
            }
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
