import Foundation

extension Todo {
    /// The id shown by the `ardoise` command, enough to tell today's tasks apart.
    public var shortID: String { String(id.uuidString.prefix(8)).lowercased() }
}

public enum TodoLookup: Equatable, Sendable {
    case found(Todo)
    case notFound
    case ambiguous([Todo])
}

/// The task whose id starts with `prefix`, ignoring case.
public func findTodo(_ prefix: String, in todos: [Todo]) -> TodoLookup {
    guard !prefix.isEmpty else { return .notFound }
    let matches = todos.filter { $0.id.uuidString.lowercased().hasPrefix(prefix.lowercased()) }
    switch matches.count {
    case 0: return .notFound
    case 1: return .found(matches[0])
    default: return .ambiguous(matches)
    }
}

/// URLs the `ardoise` command opens to have the app change a task: the app stays the only writer.
public enum ArdoiseURL {
    public static func done(_ id: UUID) -> URL {
        URL(string: "ardoise://done?id=\(id.uuidString)")!
    }

    public static func doneID(from url: URL) -> UUID? {
        guard url.scheme == "ardoise", url.host == "done",
              let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                  .queryItems?.first(where: { $0.name == "id" })?.value
        else { return nil }
        return UUID(uuidString: value)
    }
}
