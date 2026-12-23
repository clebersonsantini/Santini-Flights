import SwiftUI

@main
struct SantiniFligthsApp: App {
    @StateObject private var settings = AppSettings.shared

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(settings)
                .tint(Theme.accent)
                .task {
                    await NotificationManager.shared.configurarLembretes(ativos: settings.lembretesAtivos)
                }
        }
    }
}

struct MainTabView: View {
    @State private var alertasNaoLidos: Int = 0

    var body: some View {
        TabView {
            RotasView(alertasNaoLidos: $alertasNaoLidos)
                .tabItem {
                    Label("Rotas", systemImage: "airplane")
                }

            AlertasView(alertasNaoLidos: $alertasNaoLidos)
                .tabItem {
                    Label("Alertas", systemImage: "bell.fill")
                }
                .badge(alertasNaoLidos)

            ConfiguracoesView()
                .tabItem {
                    Label("Ajustes", systemImage: "gearshape.fill")
                }
        }
    }
}
