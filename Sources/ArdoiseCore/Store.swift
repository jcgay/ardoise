import Foundation
import Observation

/// All tasks, kept in memory and saved to one JSON file after every change.
/// The app is the only writer: the file is read once, at launch.
@MainActor
@Observable
public final class Store {
    private struct FileFormat: Codable {
        var version: Int
        var todos: [Todo]
    }

    public nonisolated static var defaultFileURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Ardoise/ardoise.json")
    }

    public private(set) var todos: [Todo] = []
    /// Message for the user when the file could not be read at launch.
    public private(set) var loadError: String?
    /// Set while saving fails (disk full, permissions), cleared by the next successful save.
    public private(set) var saveError: String?
    public private(set) var today: Day

    private let fileURL: URL
    private let now: () -> Date
    private let calendar: Calendar
    /// Set when an unreadable file could not be moved aside: saving would destroy it.
    private var savingDisabled = false

    public init(fileURL: URL, now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        self.fileURL = fileURL
        self.now = now
        self.calendar = calendar
        self.today = Day.current(now: now(), calendar: calendar)
        load()
    }

    /// Recomputes today, e.g. after the Mac wakes up past 04:00.
    public func refreshToday() {
        today = Day.current(now: now(), calendar: calendar)
    }

    // MARK: Views

    public func dayList() -> [Todo] {
        list(of: today)
    }

    public func toTriage() -> [Todo] {
        todos.filter { $0.status == .open && ($0.day.map { $0 < today } ?? false) }
            .sorted { ($0.day!, $0.position) < ($1.day!, $1.position) }
    }

    /// Leftovers from past days are reviewed on their own (morning), otherwise today's open tasks (evening).
    public func reviewMode() -> ReviewMode {
        toTriage().isEmpty ? .today : .leftovers
    }

    /// Tasks a review started in `mode` still has to go through. The mode is fixed when the review
    /// starts, so finishing the leftovers does not roll on into today's tasks with D meaning "tomorrow".
    public func reviewList(_ mode: ReviewMode) -> [Todo] {
        switch mode {
        case .leftovers: toTriage()
        case .today: dayList().filter { $0.status == .open }
        }
    }

    public func laterList() -> [Todo] {
        todos.filter { $0.status == .later }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Done and dropped tasks grouped by day, newest day first.
    public func history() -> [(Day, [Todo])] {
        let closed = todos.filter { ($0.status == .done || $0.status == .dropped) && $0.day != nil }
        return Dictionary(grouping: closed) { $0.day! }
            .map { ($0.key, $0.value.sorted { $0.position < $1.position }) }
            .sorted { $0.0 > $1.0 }
    }

    // MARK: Mutations

    @discardableResult
    public func add(title: String, context: TaskContext?) -> Todo? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let todo = Todo(title: trimmed, context: context, day: today, position: list(of: today).count, createdAt: now())
        todos.append(todo)
        save()
        return todo
    }

    /// Marks an open task done, leaving any other as it is (unlike `toggleDone`, it never reopens).
    public func markDone(_ id: UUID) {
        guard todos.first(where: { $0.id == id })?.status == .open else { return }
        modify(id) {
            $0.status = .done
            $0.completedAt = now()
        }
    }

    public func toggleDone(_ id: UUID) {
        modify(id) {
            $0.status = $0.status == .done ? .open : .done
            $0.completedAt = $0.status == .done ? now() : nil
        }
    }

    public func update(_ id: UUID, title: String, context: TaskContext?) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        modify(id) {
            $0.title = trimmed
            $0.context = context
        }
    }

    /// Gives a task the context detected after it was captured, unless it got one in the meantime.
    public func attachDetected(_ context: TaskContext, to id: UUID) {
        guard todos.first(where: { $0.id == id })?.context == nil else { return }
        modify(id) { $0.context = context }
    }

    /// Reorders today's list, with the offsets of `dayList()` (SwiftUI `onMove` semantics).
    public func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        var ids = dayList().map(\.id)
        let moving = source.filter { ids.indices.contains($0) }.map { ids[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        ids.removeAll { moving.contains($0) }
        ids.insert(contentsOf: moving, at: min(max(insertAt, 0), ids.count))
        renumber(ids)
    }

    public func moveUp(_ id: UUID) { shift(id, by: -1) }
    public func moveDown(_ id: UUID) { shift(id, by: 1) }

    public func triage(_ id: UUID, _ decision: Triage) {
        guard let todo = todos.first(where: { $0.id == id }) else { return }
        let previousDay = todo.day
        switch decision {
        case .done:
            modify(id, saving: false) {
                $0.status = .done
                $0.completedAt = self.now()
            }
        case .nextDay:
            let target = reviewTarget(for: todo, today: today, calendar: calendar)
            let position = list(of: target).filter { $0.id != id }.count
            modify(id, saving: false) {
                $0.day = target
                $0.position = position
                $0.status = .open
            }
        case .later:
            modify(id, saving: false) {
                $0.day = nil
                $0.status = .later
            }
        case .drop:
            modify(id, saving: false) {
                $0.day = $0.day ?? self.today
                $0.status = .dropped
            }
        }
        if let previousDay { renumber(list(of: previousDay).map(\.id), saving: false) }
        save()
    }

    /// Removes a task for good, e.g. a mistaken capture. `restore` undoes it.
    public func delete(_ id: UUID) {
        guard let todo = todos.first(where: { $0.id == id }) else { return }
        todos.removeAll { $0.id == id }
        if let day = todo.day { renumber(list(of: day).map(\.id), saving: false) }
        save()
    }

    /// Puts back a task as it was before a change (delete, triage), at its former place in its day.
    public func restore(_ todo: Todo) {
        let current = todos.first { $0.id == todo.id }
        todos.removeAll { $0.id == todo.id }
        todos.append(todo)
        if let day = todo.day, todo.status == .open || todo.status == .done {
            var ids = list(of: day).map(\.id).filter { $0 != todo.id }
            ids.insert(todo.id, at: min(todo.position, ids.count))
            renumber(ids, saving: false)
        }
        if let day = current?.day, day != todo.day { renumber(list(of: day).map(\.id), saving: false) }
        save()
    }

    /// Brings a later, done or dropped task back, open, at the end of today.
    public func pullToToday(_ id: UUID) {
        guard let previousDay = todos.first(where: { $0.id == id })?.day ?? Optional(today) else { return }
        let position = list(of: today).filter { $0.id != id }.count
        modify(id, saving: false) {
            $0.day = self.today
            $0.position = position
            $0.status = .open
            $0.completedAt = nil
        }
        if previousDay != today { renumber(list(of: previousDay).map(\.id), saving: false) }
        save()
    }

    // MARK: Internals

    /// Open and done tasks of a day, in order. Dropped tasks leave the list.
    private func list(of day: Day) -> [Todo] {
        Self.dayList(todos, on: day)
    }

    /// Open and done tasks of a day, in order, shared with the `ardoise` command.
    public nonisolated static func dayList(_ todos: [Todo], on day: Day) -> [Todo] {
        todos.filter { $0.day == day && ($0.status == .open || $0.status == .done) }
            .sorted { $0.position < $1.position }
    }

    /// Decodes the tasks file without touching it; no file means no tasks.
    public nonisolated static func readTodos(at url: URL) throws -> [Todo] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(FileFormat.self, from: Data(contentsOf: url)).todos
    }

    private func shift(_ id: UUID, by offset: Int) {
        var ids = dayList().map(\.id)
        guard let index = ids.firstIndex(of: id), ids.indices.contains(index + offset) else { return }
        ids.swapAt(index, index + offset)
        renumber(ids)
    }

    private func renumber(_ ids: [UUID], saving: Bool = true) {
        for (position, id) in ids.enumerated() {
            modify(id, saving: false) { $0.position = position }
        }
        if saving { save() }
    }

    private func modify(_ id: UUID, saving: Bool = true, _ change: (inout Todo) -> Void) {
        guard let index = todos.firstIndex(where: { $0.id == id }) else { return }
        change(&todos[index])
        if saving { save() }
    }

    private func load() {
        do {
            todos = try Self.readTodos(at: fileURL)
        } catch {
            // Never overwrite a file we could not read: move it aside and start empty.
            let aside = fileURL.deletingLastPathComponent()
                .appendingPathComponent("\(fileURL.lastPathComponent).corrupt-\(Int(now().timeIntervalSince1970))")
            do {
                try FileManager.default.moveItem(at: fileURL, to: aside)
                loadError = "Le fichier de tâches était illisible. Il a été mis de côté : \(aside.path)"
            } catch {
                savingDisabled = true
                loadError = "Le fichier de tâches est illisible (\(fileURL.path)). Rien ne sera enregistré tant qu'il est là."
            }
        }
    }

    private func save() {
        guard !savingDisabled else {
            saveError = "Les tâches ne sont pas enregistrées tant que le fichier illisible est en place : \(fileURL.path)"
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(FileFormat(version: 1, todos: todos)).write(to: fileURL, options: .atomic)
            saveError = nil
        } catch {
            saveError = "Impossible d'enregistrer les tâches : \(error.localizedDescription)"
        }
    }
}
