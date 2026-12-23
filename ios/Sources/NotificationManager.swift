import Foundation
import UserNotifications

@MainActor
final class NotificationManager {
    static let shared = NotificationManager()

    private let notifiedKey = "santini_alertas_notificados"

    func configurarLembretes(ativos: Bool) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["preco8", "preco20"])
        guard ativos else { return }

        guard (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true else {
            return
        }

        for hora in [8, 20] {
            let content = UNMutableNotificationContent()
            content.title = "Santini fligths"
            content.body = "Confira os preços de voos e hospedagem atualizados."
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(
                dateMatching: DateComponents(hour: hora, minute: 30),
                repeats: true
            )
            let req = UNNotificationRequest(identifier: "preco\(hora)", content: content, trigger: trigger)
            try? await center.add(req)
        }
    }

    func notificarNovosAlertas(_ alertas: [AlertaPreco]) async {
        var vistos = Set(UserDefaults.standard.array(forKey: notifiedKey) as? [Int] ?? [])
        let novos = alertas.filter { !$0.lido && !vistos.contains($0.id) }
        guard !novos.isEmpty else { return }

        let center = UNUserNotificationCenter.current()
        for alerta in novos.prefix(5) {
            let content = UNMutableNotificationContent()
            let rota = (alerta.origem != nil && alerta.destino != nil)
                ? "\(alerta.origem!) → \(alerta.destino!)"
                : "Rota monitorada"
            content.title = "\(alerta.tituloTipo) • \(rota)"
            content.body = "\(Formatadores.dataBR(alerta.data)) por \(Formatadores.preco(alerta.preco)) (\(alerta.detalhe))."
            content.sound = .default

            let req = UNNotificationRequest(
                identifier: "alerta-\(alerta.id)",
                content: content,
                trigger: nil
            )
            try? await center.add(req)
            vistos.insert(alerta.id)
        }
        UserDefaults.standard.set(Array(vistos), forKey: notifiedKey)
    }
}
