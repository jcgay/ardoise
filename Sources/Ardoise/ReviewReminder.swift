import ArdoiseCore
import Foundation
import UserNotifications

extension Notification.Name {
    /// Asks the menu bar item, always alive, to open the review window.
    static let openReview = Notification.Name("ardoise.openReview")
    /// A capture was added: the menu bar icon confirms it, since the panel closes at once.
    static let taskCaptured = Notification.Name("ardoise.taskCaptured")
}

/// One notification inviting to do the evening review, rescheduled whenever today's open tasks
/// change, so an evening with nothing left to sort stays quiet.
@MainActor
enum ReviewReminder {
    static let identifierPrefix = "review-"

    static func reschedule(store: Store) {
        let defaults = UserDefaults.standard
        let open = store.reviewList(.today).count
        let date = nextReviewReminder(
            now: Date(),
            hour: defaults.object(forKey: "reviewHour") as? Int ?? 18,
            minute: defaults.object(forKey: "reviewMinute") as? Int ?? 0,
            openToday: open > 0)
        // Today's count is known; a later working day's tasks are not.
        let body = Calendar.current.isDateInToday(date) && open > 0
            ? "\(open) tâche\(open > 1 ? "s" : "") encore ouverte\(open > 1 ? "s" : "") : c'est l'heure de la revue"
            : "C'est l'heure de la revue"
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            // Also clears the weekly repeating ones of earlier versions.
            let pending = await center.pendingNotificationRequests().map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: pending.filter { $0.hasPrefix(identifierPrefix) })
            let content = UNMutableNotificationContent()
            content.title = "Ardoise"
            content.body = body
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "\(identifierPrefix)next", content: content, trigger: trigger))
        }
    }
}
