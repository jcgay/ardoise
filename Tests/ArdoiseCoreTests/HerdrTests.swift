import Foundation
import Testing
@testable import ArdoiseCore

struct HerdrTests {
    let ls = Data("""
    {"spaces":[
      {"id":"s1","name":"api","folder":"/src/api","machine":null,"active":true,"tabs":[
        {"id":"tb1","name":"1","active":true,"terminals":[
          {"terminal":"t1","pane":"p1","status":null,"app":null},
          {"terminal":"t2","pane":"p2","status":"idle","app":"claude-code"}]}]},
      {"id":"s2","name":"box","folder":"/home/x","machine":"box","active":false,"tabs":[
        {"id":"tb2","name":"1","active":true,"terminals":[{"terminal":"t9","pane":"p9","app":null}]}]}
    ],"recent":[]}
    """.utf8)

    @Test func focusUsesTheFocusedAgent() throws {
        let status = Data(#"{"space":"s1","tab":"tb1","focused_pane":"p1","agent":"t2"}"#.utf8)
        let focus = try #require(HerdrParsing.focus(status: status, ls: ls))
        #expect(focus.space == "s1")
        #expect(focus.spaceName == "api")
        #expect(focus.spaceFolder == "/src/api")
        #expect(focus.terminal == "t2")
    }

    @Test func focusWithoutAgentUsesTheFocusedPane() {
        let status = Data(#"{"space":"s1","focused_pane":"p1","agent":null}"#.utf8)
        #expect(HerdrParsing.focus(status: status, ls: ls)?.terminal == "t1")
    }

    @Test func remoteSpaceHasNoFocus() {
        let status = Data(#"{"space":"s2","focused_pane":"p9","agent":null}"#.utf8)
        #expect(HerdrParsing.focus(status: status, ls: ls) == nil)
        #expect(HerdrParsing.focus(status: Data("garbage".utf8), ls: ls) == nil)
    }

    @Test func terminalDetails() throws {
        let get = Data("""
        {"address":"t2","cwd":"/Users/me/dev/api","foreground":{"argv":["/opt/homebrew/bin/claude"],
         "cwd":"/src/api","name":"claude","pid":4242},"pid":4242,"state":"live","title":"Fix the cache"}
        """.utf8)
        let terminal = try #require(HerdrParsing.terminal(get: get))
        #expect(terminal.live)
        #expect(terminal.pid == 4242)
        #expect(terminal.cwd == "/src/api")
        #expect(terminal.title == "Fix the cache")
    }

    @Test func finishedTerminalWithoutForeground() throws {
        let get = Data(#"{"address":"t2","cwd":"/src/api","state":"finished","title":null}"#.utf8)
        let terminal = try #require(HerdrParsing.terminal(get: get))
        #expect(!terminal.live)
        #expect(terminal.pid == nil)
        #expect(terminal.cwd == "/src/api")
    }

    @Test func claudeSessionFile() {
        let file = Data(#"{"pid":4242,"sessionId":"abc-123","cwd":"/src/api","kind":"interactive"}"#.utf8)
        let entry = HerdrParsing.claudeSession(sessionFile: file)
        #expect(entry?.pid == 4242)
        #expect(entry?.session == "abc-123")
        #expect(HerdrParsing.claudeSession(sessionFile: Data("{}".utf8)) == nil)
    }

    @Test func checkoutFromGitCommonDir() {
        #expect(HerdrParsing.checkout(gitCommonDir: "/src/api/.git\n") == "/src/api")
        #expect(HerdrParsing.checkout(gitCommonDir: "/src/api.git") == nil)
    }

    @Test func liveClaudeTerminals() {
        let hcLs = Data("""
        {"terminals":[
          {"address":"t1","agent":"fish","state":"live"},
          {"address":"t2","agent":"claude-code","state":"live"},
          {"address":"t3","agent":"claude-code","state":"finished"}]}
        """.utf8)
        #expect(HerdrParsing.liveClaudeTerminals(hcLs: hcLs) == ["t2"])
    }

    @Test func spaceShowingFolderIsLocal() {
        #expect(HerdrParsing.spaceShowing(folder: "/src/api", ls: ls) == "s1")
        #expect(HerdrParsing.spaceShowing(folder: "/home/x", ls: ls) == nil)
        #expect(HerdrParsing.spaceExists("s1", ls: ls))
        #expect(!HerdrParsing.spaceExists("s3", ls: ls))
    }

    @Test func label() {
        #expect(HerdrParsing.label(title: "Fix the cache", spaceName: "api", folder: "/src/api") == "Fix the cache · api")
        #expect(HerdrParsing.label(title: " ", spaceName: "api", folder: "/wt/api/feat") == "api · feat")
        #expect(HerdrParsing.label(title: nil, spaceName: nil, folder: "/wt/api/feat") == "feat")
    }

    @Test func oldContextStillDecodes() throws {
        let json = #"{"kind":"herdr","label":"api","bundleID":"dev.herdr.app","herdrWorkspaceID":"w2"}"#
        let context = try JSONDecoder().decode(TaskContext.self, from: Data(json.utf8))
        #expect(context.kind == .herdr)
        #expect(context.herdr == nil)
    }

    @Test func locationRoundTrips() throws {
        let location = HerdrLocation(space: "s1", terminal: "t2", folder: "/src/api", checkout: "/src/api", claudeSession: "abc")
        let context = TaskContext(kind: .herdr, label: "api", bundleID: "dev.herdr.app", herdr: location)
        let decoded = try JSONDecoder().decode(TaskContext.self, from: JSONEncoder().encode(context))
        #expect(decoded == context)
    }

    @Test func claudeSessionOfTheForegroundOrItsChild() {
        let sessions: [Int32: String] = [10: "direct", 21: "child"]
        let parents: [Int32: Int32] = [21: 20, 10: 1]
        #expect(HerdrParsing.claudeSession(under: 10, sessions: sessions, parentOf: { parents[$0] }) == "direct")
        // Herdr starts agents as `fish -lic "command claude …"`: hc reports fish's pid.
        #expect(HerdrParsing.claudeSession(under: 20, sessions: sessions, parentOf: { parents[$0] }) == "child")
        #expect(HerdrParsing.claudeSession(under: 30, sessions: sessions, parentOf: { parents[$0] }) == nil)
    }

    let withSession = HerdrLocation(space: "s1", terminal: "t2", folder: "/wt/api/feat", checkout: "/src/api", claudeSession: "abc")
    let shellOnly = HerdrLocation(space: "s1", terminal: "t1", folder: "/src/api")

    @Test func runningSessionIsFocused() {
        let action = HerdrParsing.action(for: withSession, runningIn: "t7", spaceExists: false, spaceShowingFolder: nil, folderExists: false)
        #expect(action == .focus(terminal: "t7"))
    }

    @Test func stoppedSessionResumesInTheSpaceShowingItsFolder() {
        #expect(HerdrParsing.action(for: withSession, runningIn: nil, spaceExists: true, spaceShowingFolder: "s4", folderExists: true)
            == .resume(space: "s4", folder: "/wt/api/feat", session: "abc"))
        #expect(HerdrParsing.action(for: withSession, runningIn: nil, spaceExists: true, spaceShowingFolder: nil, folderExists: true)
            == .resume(space: nil, folder: "/wt/api/feat", session: "abc"))
    }

    @Test func deletedFolderFallsBackToTheCheckout() {
        #expect(HerdrParsing.action(for: withSession, runningIn: nil, spaceExists: true, spaceShowingFolder: nil, folderExists: false)
            == .folderGone(checkout: "/src/api"))
    }

    @Test func shellOnlySelectsItsSpaceOrReopensTheFolder() {
        #expect(HerdrParsing.action(for: shellOnly, runningIn: nil, spaceExists: true, spaceShowingFolder: nil, folderExists: true)
            == .select(space: "s1"))
        #expect(HerdrParsing.action(for: shellOnly, runningIn: nil, spaceExists: false, spaceShowingFolder: nil, folderExists: true)
            == .newSpace(folder: "/src/api"))
    }

    @Test func shellOnlyWithDeletedFolderStillSelectsItsSpace() {
        #expect(HerdrParsing.action(for: shellOnly, runningIn: nil, spaceExists: true, spaceShowingFolder: nil, folderExists: false)
            == .select(space: "s1"))
        #expect(HerdrParsing.action(for: shellOnly, runningIn: nil, spaceExists: false, spaceShowingFolder: nil, folderExists: false)
            == .folderGone(checkout: nil))
    }

    @Test func spaceShowingFolderThroughASymlink() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
        let real = root.appendingPathComponent("real")
        let link = root.appendingPathComponent("link")
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        defer { try? FileManager.default.removeItem(at: root) }
        let ls = Data(#"{"spaces":[{"id":"s1","folder":"\#(link.path)","machine":null,"tabs":[]}]}"#.utf8)
        #expect(HerdrParsing.spaceShowing(folder: real.path, ls: ls) == "s1")
    }
}
