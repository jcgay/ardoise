import Foundation
import Testing
@testable import ArdoiseCore

struct DayTests {
    @Test func beforeFourAMBelongsToPreviousDay() {
        #expect(Day.current(now: at(2026, 12, 2, 3, 59), calendar: paris) == Day("2026-12-01"))
        #expect(Day.current(now: at(2026, 12, 2, 4, 0), calendar: paris) == Day("2026-12-02"))
    }

    @Test func dayStartsAtFourAMOnDaylightSavingNights() {
        #expect(Day.current(now: at(2027, 3, 28, 4, 30), calendar: paris) == Day("2027-03-28"))
        #expect(Day.current(now: at(2027, 10, 31, 3, 30), calendar: paris) == Day("2027-10-30"))
    }

    @Test func fridayTomorrowIsMonday() {
        #expect(Day("2026-12-04")!.nextWorkingDay(calendar: paris) == Day("2026-12-07"))
        #expect(Day("2026-12-07")!.nextWorkingDay(calendar: paris) == Day("2026-12-08"))
        #expect(Day("2026-12-05")!.nextWorkingDay(calendar: paris) == Day("2026-12-07"))
    }

    @Test func workingDays() {
        #expect(Day("2026-12-04")!.isWorkingDay(calendar: paris))
        #expect(!Day("2026-12-05")!.isWorkingDay(calendar: paris))
        #expect(!Day("2026-12-06")!.isWorkingDay(calendar: paris))
    }

    @Test func codableAsIsoString() throws {
        let data = try JSONEncoder().encode(Day("2026-12-01")!)
        #expect(String(decoding: data, as: UTF8.self) == "\"2026-12-01\"")
        #expect(try JSONDecoder().decode(Day.self, from: data) == Day("2026-12-01"))
    }

    @Test func rejectsInvalidIso() {
        #expect(Day("2026-13-01") == nil)
        #expect(Day("nope") == nil)
    }

    @Test func ordering() {
        #expect(Day("2026-11-30")! < Day("2026-12-01")!)
    }
}
