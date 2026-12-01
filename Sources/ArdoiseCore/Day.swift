import Foundation

/// A calendar day without time, stored as `yyyy-MM-dd`.
public struct Day: Codable, Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// Hour at which a new day starts: work at 00:30 still belongs to the previous day.
    public static let rolloverHour = 4

    public init?(_ iso: String) {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        (year, month, day) = (parts[0], parts[1], parts[2])
    }

    public init(date: Date, calendar: Calendar = .current) {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        (year, month, day) = (components.year!, components.month!, components.day!)
    }

    public var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }
    public var description: String { iso }

    /// The day `now` belongs to, given the 4 AM rollover.
    public static func current(now: Date, calendar: Calendar = .current) -> Day {
        // The wall-clock hour, not now minus 4 hours: a daylight saving night lasts 3 or 5 hours.
        let day = Day(date: now, calendar: calendar)
        return calendar.component(.hour, from: now) < rolloverHour ? day.adding(days: -1, calendar: calendar) : day
    }

    /// Midnight at the start of this day.
    public func date(calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    public func adding(days: Int, calendar: Calendar = .current) -> Day {
        Day(date: calendar.date(byAdding: .day, value: days, to: date(calendar: calendar))!, calendar: calendar)
    }

    /// Monday to Friday.
    public func isWorkingDay(calendar: Calendar = .current) -> Bool {
        !calendar.isDateInWeekend(date(calendar: calendar))
    }

    /// First working day strictly after this one.
    public func nextWorkingDay(calendar: Calendar = .current) -> Day {
        var next = adding(days: 1, calendar: calendar)
        while !next.isWorkingDay(calendar: calendar) { next = next.adding(days: 1, calendar: calendar) }
        return next
    }

    public static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let day = Day(raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid day \(raw)"))
        }
        self = day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(iso)
    }
}
