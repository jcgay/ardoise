import AppKit
import ArdoiseCore

// Reads ardoise.json and never writes it: changes go through the app, the only writer.

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

func readTodos() -> [Todo] {
    do {
        return try Store.readTodos(at: Store.defaultFileURL)
    } catch {
        fail("Impossible de lire \(Store.defaultFileURL.path) : \(error.localizedDescription)")
    }
}

func list(json: Bool) {
    let todos = Store.dayList(readTodos(), on: Day.current(now: Date()))
    if json {
        // shortcut: the output follows Todo's storage fields; add an output type the day the storage format changes.
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        print(String(decoding: try! encoder.encode(todos), as: UTF8.self))
        return
    }
    for todo in todos {
        let context = todo.context.map { "  · \($0.label)" } ?? ""
        print("\(todo.shortID)  [\(todo.status == .done ? "x" : " ")] \(todo.title)\(context)")
    }
}

func done(_ prefix: String) {
    let todo: Todo
    switch findTodo(prefix, in: Store.dayList(readTodos(), on: Day.current(now: Date()))) {
    case .found(let found): todo = found
    case .notFound: fail("Aucune tâche ne correspond à « \(prefix) ».")
    case .ambiguous(let matches):
        fail("« \(prefix) » correspond à plusieurs tâches :\n"
            + matches.map { "  \($0.shortID)  \($0.title)" }.joined(separator: "\n"))
    }
    guard todo.status != .done else { return }

    let configuration = NSWorkspace.OpenConfiguration()
    configuration.activates = false
    NSWorkspace.shared.open(ArdoiseURL.done(todo.id), configuration: configuration) { _, error in
        if let error { fail("Impossible de joindre Ardoise : \(error.localizedDescription)") }
    }
    let deadline = Date().addingTimeInterval(2)
    while Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        if readTodos().first(where: { $0.id == todo.id })?.status == .done { return }
    }
    fail("Ardoise n'a pas confirmé que « \(todo.title) » est faite.")
}

let usage = """
    usage: ardoise list [--json]
           ardoise done <id>
    """

switch Array(CommandLine.arguments.dropFirst()) {
case ["list"]: list(json: false)
case ["list", "--json"]: list(json: true)
case let arguments where arguments.count == 2 && arguments[0] == "done": done(arguments[1])
default: fail(usage, code: 2)
}
