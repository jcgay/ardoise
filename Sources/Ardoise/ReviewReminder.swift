import ArdoiseCore
import Foundation
import UserNotifications

extension Notification.Name {
    /// Asks the menu bar item, always alive, to open the review window.
    static let openReview = Notification.Name("ardoise.openReview")
}

/// One notification inviting to do the evening review, rescheduled whenever today's open tasks
/// change, so an evening with nothing left to sort stays quiet.
@MainActor
enum ReviewReminder {
    static let identifierPrefix = "review-"

    static func reschedule(store: Store) {
        let defaults = UserDefaults.standard
        let date = nextReviewReminder(
            now: Date(),
            hour: defaults.object(forKey: "reviewHour") as? Int ?? 18,
            minute: defaults.object(forKey: "reviewMinute") as? Int ?? 0,
            openToday: !store.reviewList(.today).isEmpty)
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            // Also clears the weekly repeating ones of earlier versions.
            let pending = await center.pendingNotificationRequests().map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix(identifierPrefix) })
            let content = UNMutableNotificationContent()
            content.title = "Ardoise"
            content.body = "C'est l'heure de la revue"
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(identifierPrefix)next", content: content, trigger: trigger))
        }
    }
}
