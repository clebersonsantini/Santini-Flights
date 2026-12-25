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
                    Picker("Modo de funcionamento", selection: $settings.modo) {
                        ForEach(ModoOperacao.allCases) { modo in
                            Text(modo.titulo).tag(modo)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .onChange(of: settings.modo) { _, _ in
                        resultadoTeste = nil
                    }
                } header: {
                    Text("Como o app busca os preços")
                } footer: {
                    Text(
                        settings.modo == .direto
                        ? "Recomendado: o app funciona sozinho no iPhone, sem precisar ligar computador nem configurar servidor."
                        : "Use apenas se você tiver o servidor Python (servidor/server.py) rodando em um PC ou na nuvem."
                    )
                }

                if settings.modo == .direto {
                    Section {
                        SecureField("Chave da SerpApi (obrigatória p/ preços reais)", text: $settings.serpApiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        Link(destination: URL(string: "https://serpapi.com/manage-api-key")!) {
                            Label("Pegar chave gratuita em serpapi.com", systemImage: "safari")
                                .font(.subheadline)
                        }

                        SecureField("Chave Ticketmaster (opcional p/ shows)", text: $settings.ticketmasterKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        Button {
                            Task { await validarSerpApi() }
                        } label: {
                            HStack {
                                if testando {
                                    ProgressView()
                                } else {
                                    Image(systemName: "checkmark.shield")
                                }
                                Text(testando ? "Validando..." : "Validar chave SerpApi")
                            }
                        }
                        .disabled(testando)

                        if let resultadoTeste {
                            Label(resultadoTeste, systemImage: testeOk ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.footnote)
                                .foregroundStyle(testeOk ? Theme.accent : .red)
                        }
                    } header: {
                        Text("Chaves de API (salvas no Keychain)")
                    } footer: {
                        Text("Sua chave fica guardada apenas no Keychain do iPhone e é enviada diretamente para serpapi.com via HTTPS. A validação não gasta buscas da sua cota.")
                    }

                    Section {
                        Toggle("Modo demonstração (preços simulados)", isOn: $settings.modoDemoLocal)
                    } header: {
                        Text("Testar sem chave")
                    } footer: {
                        Text("Quando ativo, todas as buscas geram preços simulados marcados com '(demo)' para você testar rotas, gráficos e alertas imediatamente.")
                    }
                } else {
                    Section {
                        TextField("URL do servidor (ex.: https://meu-app.onrender.com)", text: $settings.serverURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        SecureField("Token (APP_TOKEN)", text: $settings.token)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        Button {
                            Task { await testarServidorRemoto() }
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
                        Text("Servidor Python Remoto")
                    } footer: {
                        Text("Não coloque google.com nem o IP do próprio iPhone. Se não tiver um servidor rodando, mude acima para 'Direto no iPhone (sem servidor)'.")
                    }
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
                    LabeledContent("Versão", value: "1.1.0 (3)")
                    LabeledContent("Compatibilidade", value: "iOS 17+ / iPhone 17 Pro Max")
                }
            }
            .navigationTitle("Ajustes")
        }
    }

    private func validarSerpApi() async {
        testando = true
        resultadoTeste = nil
        defer { testando = false }

        do {
            let conta = try await LocalDataStore.shared.testarChaveSerpApi(settings.serpApiKey)
            testeOk = true
            if let rest = conta.buscasRestantes {
                resultadoTeste = "Chave válida (\(conta.plano))! \(rest) buscas restantes."
            } else {
                resultadoTeste = "Chave válida (\(conta.plano))!"
            }
        } catch {
            testeOk = false
            resultadoTeste = error.localizedDescription
        }
    }

    private func testarServidorRemoto() async {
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
