import Foundation

public struct Todo: Codable, Identifiable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable {
        case open, done, dropped, later
    }

    public let id: UUID
    public var title: String
    public var context: TaskContext?
    /// Nil only for `later` tasks.
    public var day: Day?
    /// Order within its day.
    public var position: Int
    public var status: Status
    public let createdAt: Date
    public var completedAt: Date?

    public init(
        id: UUID = UUID(), title: String, context: TaskContext? = nil, day: Day?, position: Int = 0,
        status: Status = .open, createdAt: Date = Date(), completedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.context = context
        self.day = day
        self.position = position
        self.status = status
        self.createdAt = createdAt
        self.completedAt = completedAt
    }
}

/// Evening review decision for one task.
public enum Triage: Sendable {
    /// Already done, just not ticked: it goes to the history of its day.
    case done
    case nextDay, later, drop
}

public enum ReviewMode: Sendable {
    case leftovers, today
}

/// Day a task goes to when the review says "tomorrow": leftovers from past days come back to today
/// (morning review), today's tasks go to the next working day.
public func reviewTarget(for todo: Todo, today: Day, calendar: Calendar = .current) -> Day {
    if let day = todo.day, day < today, today.isWorkingDay(calendar: calendar) { return today }
    return today.nextWorkingDay(calendar: calendar)
}
