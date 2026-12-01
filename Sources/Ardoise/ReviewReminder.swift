import Foundation
import UserNotifications

extension Notification.Name {
    /// Asks the menu bar item, always alive, to open the review window.
    static let openReview = Notification.Name("ardoise.openReview")
}

/// Repeating notification on working days inviting to do the evening review.
enum ReviewReminder {
    static let identifierPrefix = "review-"

    static func schedule(hour: Int, minute: Int) {
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let pending = await center.pendingNotificationRequests().map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix(identifierPrefix) })
            let content = UNMutableNotificationContent()
            content.title = "Ardoise"
            content.body = "C'est l'heure de la revue"
            // Gregorian weekdays: 2 = Monday … 6 = Friday.
            for weekday in 2...6 {
                let trigger = UNCalendarNotificationTrigger(
                    dateMatching: DateComponents(hour: hour, minute: minute, weekday: weekday), repeats: true)
                try? await center.add(UNNotificationRequest(identifier: "\(identifierPrefix)\(weekday)", content: content, trigger: trigger))
            }
        }
    }
}
