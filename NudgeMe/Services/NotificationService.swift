import UserNotifications
import Foundation

@MainActor
final class NotificationService: ObservableObject {
    static let shared = NotificationService()
    private let center = UNUserNotificationCenter.current()

    private init() {}

    func requestPermission() {
        center.requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
    }

    // Schedule due-day and day-before notifications for a DueItem
    func schedule(for item: DueItem) {
        removePending(for: item.id.uuidString)

        let calendar = Calendar.current

        scheduleNotification(
            id: "\(item.id.uuidString)-due",
            title: "Payment Due Today",
            body: buildBody(item: item, dayOffset: 0),
            date: calendar.date(bySettingHour: 9, minute: 0, second: 0, of: item.dueDate) ?? item.dueDate
        )

        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: item.dueDate) {
            scheduleNotification(
                id: "\(item.id.uuidString)-before",
                title: "Payment Due Tomorrow",
                body: buildBody(item: item, dayOffset: 1),
                date: calendar.date(bySettingHour: 9, minute: 0, second: 0, of: dayBefore) ?? dayBefore
            )
        }
    }

    func scheduleDeliveryUpdate(for delivery: DeliveryItem) {
        removePending(for: "delivery-\(delivery.id.uuidString)")
        scheduleNotification(
            id: "delivery-\(delivery.id.uuidString)-update",
            title: "Delivery Update: \(delivery.title)",
            body: delivery.status.rawValue,
            date: Date()
        )
    }

    func removePending(for prefix: String) {
        center.getPendingNotificationRequests { requests in
            let ids = requests
                .filter { $0.identifier.hasPrefix(prefix) }
                .map { $0.identifier }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    func removeAll(for itemId: String) {
        removePending(for: itemId)
    }

    private func buildBody(item: DueItem, dayOffset: Int) -> String {
        var body = item.title
        if item.amount > 0 {
            let formatted = String(format: "₹%.2f", item.amount)
            body += " — \(formatted)"
        }
        if !item.notes.isEmpty {
            body += "\n\(item.notes)"
        }
        return body
    }

    private func scheduleNotification(id: String, title: String, body: String, date: Date) {
        guard date > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.badge = 1

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

        center.add(request) { _ in }
    }
}
