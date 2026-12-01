import Foundation

/// When the evening review reminder fires next: today when it is a working day, the time is still
/// ahead and tasks are open; otherwise the next working day, whose tasks are not known yet.
public func nextReviewReminder(now: Date, hour: Int, minute: Int, openToday: Bool, calendar: Calendar = .current) -> Date {
    let today = Day.current(now: now, calendar: calendar)
    func reminder(on day: Day) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day.date(calendar: calendar))!
    }
    if openToday, today.isWorkingDay(calendar: calendar), reminder(on: today) > now { return reminder(on: today) }
    return reminder(on: today.nextWorkingDay(calendar: calendar))
}
