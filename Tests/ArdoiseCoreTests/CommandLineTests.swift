import Foundation
import Testing
@testable import ArdoiseCore

struct CommandLineTests {
    let a = Todo(id: UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000001")!, title: "A", day: Day("2026-12-01"))
    let b = Todo(id: UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000002")!, title: "B", day: Day("2026-12-01"))
    let c = Todo(id: UUID(uuidString: "BBBBBBBB-0000-0000-0000-000000000003")!, title: "C", day: Day("2026-12-01"))

    @Test func shortIDIsEightLowercaseChars() {
        #expect(c.shortID == "bbbbbbbb")
    }

    @Test func findTodoByPrefixIgnoresCase() {
        #expect(findTodo("bBb", in: [a, b, c]) == .found(c))
    }

    @Test func findTodoByFullUUID() {
        #expect(findTodo(a.id.uuidString.lowercased(), in: [a, b, c]) == .found(a))
    }

    @Test func findTodoAmbiguous() {
        #expect(findTodo("aaaa", in: [a, b, c]) == .ambiguous([a, b]))
    }

    @Test func findTodoNotFound() {
        #expect(findTodo("zzzz", in: [a, b, c]) == .notFound)
        #expect(findTodo("", in: [a, b, c]) == .notFound)
    }

    @Test func doneURLRoundTrips() {
        let url = ArdoiseURL.done(a.id)
        #expect(url.absoluteString == "ardoise://done?id=\(a.id.uuidString)")
        #expect(ArdoiseURL.doneID(from: url) == a.id)
    }

    @Test func doneIDRejectsOtherURLs() {
        let id = a.id.uuidString
        #expect(ArdoiseURL.doneID(from: URL(string: "ardoise://other?id=\(id)")!) == nil)
        #expect(ArdoiseURL.doneID(from: URL(string: "ardoise://done?id=garbage")!) == nil)
        #expect(ArdoiseURL.doneID(from: URL(string: "https://done?id=\(id)")!) == nil)
    }
}
