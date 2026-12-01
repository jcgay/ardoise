import Foundation
import Testing
@testable import ArdoiseCore

struct ReviewScheduleTests {
    private func next(_ now: Date, open: Bool) -> Date {
        nextReviewReminder(now: now, hour: 18, minute: 0, openToday: open, calendar: paris)
    }

    @Test func todayWhenTasksAreOpen() {
        #expect(next(at(2026, 12, 1, 10), open: true) == at(2026, 12, 1, 18))
    }

    @Test func skipsAnEmptyDay() {
        #expect(next(at(2026, 12, 1, 10), open: false) == at(2026, 12, 2, 18))
    }

    @Test func pastTheHourGoesToTheNextWorkingDay() {
        #expect(next(at(2026, 12, 4, 19), open: true) == at(2026, 12, 7, 18))
    }

    @Test func weekendWaitsForMonday() {
        #expect(next(at(2026, 12, 5, 10), open: true) == at(2026, 12, 7, 18))
    }
}
