import Foundation
import Testing
@testable import ArdoiseCore

@MainActor
struct StoreTests {
    let directory: URL
    let fileURL: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("ardoise-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("ardoise.json")
    }

    /// A store whose clock can be moved by the test.
    func makeStore(_ now: Date) -> (Store, Clock) {
        let clock = Clock(now)
        return (Store(fileURL: fileURL, now: { clock.now }, calendar: paris), clock)
    }

    final class Clock: @unchecked Sendable {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    @Test func addAppendsToToday() {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        store.add(title: "A", context: nil)
        store.add(title: "B", context: nil)
        #expect(store.dayList().map(\.title) == ["A", "B"])
        #expect(store.dayList().map(\.position) == [0, 1])
        #expect(store.dayList().allSatisfy { $0.day == Day("2026-12-01") && $0.status == .open })
    }

    @Test func blankTitleIsIgnored() {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        #expect(store.add(title: "  \n", context: nil) == nil)
        #expect(store.todos.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: fileURL.path))
    }

    @Test func titleIsTrimmed() {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        #expect(store.add(title: "  Relancer Paul \n", context: nil)?.title == "Relancer Paul")
    }

    @Test func persistsAcrossInstances() throws {
        let context = TaskContext(kind: .gmail, label: "Re: RS-123", url: URL(string: "https://mail.google.com/mail/u/0/#inbox/abc"))
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        store.add(title: "A", context: context)

        let (reloaded, _) = makeStore(at(2026, 12, 1, 11))
        #expect(reloaded.todos == store.todos)
        #expect(reloaded.loadError == nil)
        let json = try String(contentsOf: fileURL, encoding: .utf8)
        #expect(json.contains("\"version\" : 1"))
        #expect(json.contains("\"day\" : \"2026-12-01\""))
    }

    @Test func corruptFileIsMovedAsideNotOverwritten() throws {
        try "{nope".write(to: fileURL, atomically: true, encoding: .utf8)
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        #expect(store.loadError != nil)
        #expect(store.todos.isEmpty)

        let aside = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasPrefix("ardoise.json.corrupt-") }
        #expect(aside.count == 1)
        #expect(try String(contentsOf: directory.appendingPathComponent(aside[0]), encoding: .utf8) == "{nope")

        store.add(title: "A", context: nil)
        let (reloaded, _) = makeStore(at(2026, 12, 1, 10))
        #expect(reloaded.todos.map(\.title) == ["A"])
    }

    @Test func eveningTriageNextDaySkipsWeekend() throws {
        let (store, _) = makeStore(at(2026, 12, 4, 18))
        let todo = try #require(store.add(title: "A", context: nil))
        store.triage(todo.id, .nextDay)
        let moved = try #require(store.todos.first)
        #expect(moved.day == Day("2026-12-07"))
        #expect(moved.status == .open)
        #expect(store.dayList().isEmpty)
    }

    @Test func multiDayBacklogTriagesToToday() throws {
        let (store, clock) = makeStore(at(2026, 12, 3, 10))
        let first = try #require(store.add(title: "Thursday", context: nil))
        clock.now = at(2026, 12, 4, 10)
        store.refreshToday()
        let second = try #require(store.add(title: "Friday", context: nil))
        clock.now = at(2026, 12, 7, 9)
        store.refreshToday()
        store.add(title: "Monday", context: nil)

        #expect(store.toTriage().map(\.title) == ["Thursday", "Friday"])
        store.triage(first.id, .nextDay)
        store.triage(second.id, .nextDay)
        #expect(store.toTriage().isEmpty)
        #expect(store.dayList().map(\.title) == ["Monday", "Thursday", "Friday"])
    }

    @Test func reviewTargetIsTodayForLeftoversOnWorkingDays() {
        let leftover = Todo(title: "A", day: Day("2026-12-04"))
        #expect(reviewTarget(for: leftover, today: Day("2026-12-07")!, calendar: paris) == Day("2026-12-07"))
        let current = Todo(title: "B", day: Day("2026-12-07"))
        #expect(reviewTarget(for: current, today: Day("2026-12-07")!, calendar: paris) == Day("2026-12-08"))
        // Reviewing Friday's leftovers on a Saturday sends them to Monday.
        #expect(reviewTarget(for: leftover, today: Day("2026-12-05")!, calendar: paris) == Day("2026-12-07"))
    }

    @Test func laterAndDrop() throws {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        let later = try #require(store.add(title: "Later", context: nil))
        let dropped = try #require(store.add(title: "Dropped", context: nil))
        store.add(title: "Kept", context: nil)

        store.triage(later.id, .later)
        store.triage(dropped.id, .drop)
        #expect(store.laterList().map(\.title) == ["Later"])
        #expect(store.laterList().first?.day == nil)
        #expect(store.history().map(\.0) == [Day("2026-12-01")!])
        #expect(store.history().first?.1.map(\.title) == ["Dropped"])
        #expect(store.dayList().map(\.title) == ["Kept"])

        store.pullToToday(later.id)
        #expect(store.dayList().map(\.title) == ["Kept", "Later"])
        #expect(store.laterList().isEmpty)
    }

    @Test func positionsStayDenseAfterTriage() throws {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        let a = try #require(store.add(title: "A", context: nil))
        store.add(title: "B", context: nil)
        store.add(title: "C", context: nil)
        store.add(title: "D", context: nil)
        store.triage(a.id, .later)
        #expect(store.dayList().map(\.position) == [0, 1, 2])
        store.move(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        #expect(store.dayList().map(\.title) == ["D", "B", "C"])
        #expect(store.dayList().map(\.position) == [0, 1, 2])
    }

    @Test func moveUpAndDown() throws {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        store.add(title: "A", context: nil)
        let b = try #require(store.add(title: "B", context: nil))
        store.moveUp(b.id)
        #expect(store.dayList().map(\.title) == ["B", "A"])
        store.moveUp(b.id)
        #expect(store.dayList().map(\.title) == ["B", "A"])
        store.moveDown(b.id)
        #expect(store.dayList().map(\.title) == ["A", "B"])
    }

    @Test func doneStaysInDayList() throws {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        let todo = try #require(store.add(title: "A", context: nil))
        store.toggleDone(todo.id)
        #expect(store.dayList().first?.status == .done)
        #expect(store.dayList().first?.completedAt != nil)
        #expect(store.toTriage().isEmpty)
        store.toggleDone(todo.id)
        #expect(store.dayList().first?.status == .open)
        #expect(store.dayList().first?.completedAt == nil)
    }

    @Test func updateTitleAndContext() throws {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        let todo = try #require(store.add(title: "A", context: TaskContext(kind: .app, label: "Slack")))
        store.update(todo.id, title: "B", context: nil)
        #expect(store.todos.first?.title == "B")
        #expect(store.todos.first?.context == nil)
    }

    @Test func leftoverTriagedDoneGoesToItsDayHistory() throws {
        let (store, clock) = makeStore(at(2026, 12, 1, 10))
        let todo = try #require(store.add(title: "A", context: nil))
        clock.now = at(2026, 12, 2, 10)
        store.refreshToday()
        store.triage(todo.id, .done)
        #expect(store.toTriage().isEmpty)
        #expect(store.dayList().isEmpty)
        #expect(store.history().first?.1.first?.status == .done)
        #expect(store.history().first?.1.first?.completedAt != nil)
    }

    @Test func historyTaskComesBackOpenAtTheEndOfToday() throws {
        let (store, clock) = makeStore(at(2026, 12, 1, 10))
        let done = try #require(store.add(title: "Done", context: nil))
        let kept = try #require(store.add(title: "Kept", context: nil))
        store.toggleDone(done.id)
        store.toggleDone(kept.id)
        clock.now = at(2026, 12, 2, 10)
        store.refreshToday()
        let today = try #require(store.add(title: "Today", context: nil))
        store.pullToToday(done.id)
        #expect(store.dayList().map(\.title) == [today.title, "Done"])
        #expect(store.dayList().last?.status == .open)
        #expect(store.dayList().last?.completedAt == nil)
        #expect(store.history().first?.1.map(\.title) == ["Kept"])
        #expect(store.history().first?.1.first?.position == 0)
    }

    @Test func lateDetectionFillsOnlyAMissingContext() throws {
        let (store, _) = makeStore(at(2026, 12, 1, 10))
        let bare = try #require(store.add(title: "A", context: nil))
        let linked = try #require(store.add(title: "B", context: TaskContext(kind: .app, label: "Mail")))
        let detected = TaskContext(kind: .app, label: "Slack")
        store.attachDetected(detected, to: bare.id)
        store.attachDetected(detected, to: linked.id)
        #expect(store.dayList().map(\.context?.label) == ["Slack", "Mail"])
    }
}

@MainActor
struct StoreReviewAndErrorTests {
    let directory: URL
    let fileURL: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("ardoise-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("ardoise.json")
    }

    @Test func morningReviewStopsAfterLeftovers() throws {
        let clock = StoreTests.Clock(at(2026, 12, 4, 10))
        let store = Store(fileURL: fileURL, now: { clock.now }, calendar: paris)
        let leftover = try #require(store.add(title: "Friday", context: nil))
        clock.now = at(2026, 12, 7, 9)
        store.refreshToday()
        store.add(title: "Captured this morning", context: nil)

        #expect(store.reviewMode() == .leftovers)
        #expect(store.reviewList(.leftovers).map(\.title) == ["Friday"])
        store.triage(leftover.id, .nextDay)
        // The mode chosen at the start of the review sticks: today's tasks are not offered for "tomorrow".
        #expect(store.reviewList(.leftovers).isEmpty)
        #expect(store.reviewMode() == .today)
        #expect(store.reviewList(.today).map(\.title) == ["Captured this morning", "Friday"])
    }

    @Test func saveErrorIsReportedThenCleared() throws {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 10) }, calendar: paris)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: directory.path)
        store.add(title: "A", context: nil)
        #expect(store.saveError != nil)
        #expect(store.loadError == nil)

        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        store.add(title: "B", context: nil)
        #expect(store.saveError == nil)
    }

    @Test func deleteRemovesAndRenumbers() {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 10) }, calendar: paris)
        let a = store.add(title: "A", context: nil)!
        store.add(title: "B", context: nil)
        store.delete(a.id)
        #expect(store.dayList().map(\.title) == ["B"])
        #expect(store.dayList().map(\.position) == [0])
    }

    @Test func restoreUndoesDeleteAtFormerPlace() {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 10) }, calendar: paris)
        store.add(title: "A", context: nil)
        let b = store.add(title: "B", context: nil)!
        store.add(title: "C", context: nil)
        store.delete(b.id)
        store.restore(b)
        #expect(store.dayList().map(\.title) == ["A", "B", "C"])
        #expect(store.dayList().map(\.position) == [0, 1, 2])
    }

    @Test func restoreUndoesMoveAndTick() {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 10) }, calendar: paris)
        store.add(title: "A", context: nil)
        let b = store.add(title: "B", context: nil)!
        store.add(title: "C", context: nil)
        store.moveUp(b.id)
        store.restore(b)
        #expect(store.dayList().map(\.title) == ["A", "B", "C"])
        store.move(fromOffsets: [1], toOffset: 3)
        store.restore(b)
        #expect(store.dayList().map(\.title) == ["A", "B", "C"])
        store.toggleDone(b.id)
        store.restore(b)
        #expect(store.dayList().map(\.status) == [.open, .open, .open])
    }

    @Test func restoreUndoesTriage() {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 18) }, calendar: paris)
        let a = store.add(title: "A", context: nil)!
        store.add(title: "B", context: nil)
        store.triage(a.id, .nextDay)
        store.restore(a)
        #expect(store.dayList().map(\.title) == ["A", "B"])
        #expect(store.todos.filter { $0.day == Day("2026-12-02") }.isEmpty)
    }

    @Test func markDoneIsIdempotent() {
        let clock = StoreTests.Clock(at(2026, 12, 1, 10))
        let store = Store(fileURL: fileURL, now: { clock.now }, calendar: paris)
        let todo = store.add(title: "A", context: nil)!
        store.markDone(todo.id)
        clock.now = at(2026, 12, 1, 11)
        store.markDone(todo.id)
        #expect(store.todos[0].status == .done)
        #expect(store.todos[0].completedAt == at(2026, 12, 1, 10))
    }

    @Test func readTodosSeesSavedTasks() throws {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 10) }, calendar: paris)
        store.add(title: "A", context: nil)
        store.add(title: "B", context: nil)
        #expect(try Store.readTodos(at: fileURL) == store.todos)
    }

    @Test func readTodosOfMissingFileIsEmpty() throws {
        #expect(try Store.readTodos(at: fileURL).isEmpty)
    }

    @Test func readTodosOfUnreadableFileThrowsAndLeavesIt() throws {
        try "nope".write(to: fileURL, atomically: true, encoding: .utf8)
        #expect(throws: (any Error).self) { try Store.readTodos(at: fileURL) }
        #expect(try String(contentsOf: fileURL, encoding: .utf8) == "nope")
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["ardoise.json"])
    }

    @Test func markDoneLeavesLaterAndDroppedTasks() {
        let store = Store(fileURL: fileURL, now: { at(2026, 12, 1, 10) }, calendar: paris)
        let later = store.add(title: "Later", context: nil)!
        let dropped = store.add(title: "Dropped", context: nil)!
        store.triage(later.id, .later)
        store.triage(dropped.id, .drop)
        store.markDone(later.id)
        store.markDone(dropped.id)
        #expect(store.laterList().map(\.title) == ["Later"])
        #expect(store.todos.first { $0.id == dropped.id }?.status == .dropped)
    }
}
