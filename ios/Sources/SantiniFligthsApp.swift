import SwiftUI

enum AppTab: Hashable {
    case rotas
    case alertas
    case ajustes
}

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
    @State private var abaSelecionada: AppTab = .rotas
    @State private var alertasNaoLidos: Int = 0

    var body: some View {
        TabView(selection: $abaSelecionada) {
            RotasView(alertasNaoLidos: $alertasNaoLidos, abaSelecionada: $abaSelecionada)
                .tabItem {
                    Label("Rotas", systemImage: "airplane")
                }
                .tag(AppTab.rotas)

            AlertasView(alertasNaoLidos: $alertasNaoLidos)
                .tabItem {
                    Label("Alertas", systemImage: "bell.fill")
                }
                .badge(alertasNaoLidos)
                .tag(AppTab.alertas)

            ConfiguracoesView()
                .tabItem {
                    Label("Ajustes", systemImage: "gearshape.fill")
                }
                .tag(AppTab.ajustes)
        }
    }
}
