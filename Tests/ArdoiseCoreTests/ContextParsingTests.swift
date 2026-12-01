import Foundation
import Testing
@testable import ArdoiseCore

struct ContextParsingTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func gmailUrlIsGmailKind() {
        let context = ContextParsing.browser(
            url: URL(string: "https://mail.google.com/mail/u/0/#inbox/FMfcgz")!,
            title: "Re: livraison RS-123 - jc@example.com - Example Mail", bundleID: "com.google.Chrome")
        #expect(context.kind == .gmail)
        #expect(context.label == "Re: livraison RS-123")
        #expect(context.url?.absoluteString == "https://mail.google.com/mail/u/0/#inbox/FMfcgz")
    }

    @Test func gmailTitleWithoutAccountIsKept() {
        let context = ContextParsing.browser(
            url: URL(string: "https://mail.google.com/mail/u/0/#inbox")!, title: "Boîte de réception", bundleID: "com.apple.Safari")
        #expect(context.label == "Boîte de réception")
    }

    @Test func otherUrlIsBrowserKind() {
        let context = ContextParsing.browser(
            url: URL(string: "https://github.com/example/merlin/pull/412")!, title: "Fix cache #412", bundleID: "com.apple.Safari")
        #expect(context.kind == .browser)
        #expect(context.label == "Fix cache #412")
        #expect(context.bundleID == "com.apple.Safari")
    }

    @Test func slackLinkFreshIsUsed() {
        let link = "https://example.slack.com/archives/C0123/p1700000000123456"
        let context = ContextParsing.slack(clipboard: link, changedAt: now.addingTimeInterval(-30), now: now)
        #expect(context?.kind == .slack)
        #expect(context?.label == "Slack")
        #expect(context?.url?.absoluteString == link)
    }

    @Test func slackLinkStaleIsIgnored() {
        let link = "https://example.slack.com/archives/C0123/p1700000000123456"
        #expect(ContextParsing.slack(clipboard: link, changedAt: now.addingTimeInterval(-61), now: now) == nil)
        #expect(ContextParsing.slack(clipboard: link, changedAt: nil, now: now) == nil)
    }

    @Test func nonSlackClipboardIsIgnored() {
        #expect(ContextParsing.slack(clipboard: "hello", changedAt: now, now: now) == nil)
        #expect(ContextParsing.slack(clipboard: "https://evil.com/slack.com/archives/x", changedAt: now, now: now) == nil)
    }

    @Test func herdrFocusedWorkspace() throws {
        let json = """
        {"id":"cli:api:snapshot","result":{"type":"session_snapshot","snapshot":{
          "focused_workspace_id":"w2",
          "workspaces":[
            {"workspace_id":"w1","label":"docs","focused":false,"worktree":null},
            {"workspace_id":"w2","label":"api","focused":true,
             "worktree":{"repo_name":"merlin","checkout_path":"/src/merlin","repo_root":"/src/merlin","repo_key":"k","is_linked_worktree":false}}
          ]}}}
        """
        let context = try #require(ContextParsing.herdr(snapshotJSON: Data(json.utf8)))
        #expect(context.kind == .herdr)
        #expect(context.label == "api · merlin")
        #expect(context.herdrWorkspaceID == "w2")
        #expect(context.bundleID == "dev.herdr.app")
    }

    @Test func herdrWithoutWorktreeUsesLabel() throws {
        let json = """
        {"result":{"type":"session_snapshot","snapshot":{"focused_workspace_id":"w1",
          "workspaces":[{"workspace_id":"w1","label":"docs"}]}}}
        """
        #expect(ContextParsing.herdr(snapshotJSON: Data(json.utf8))?.label == "docs")
    }

    @Test func herdrErrorEnvelopeIsNil() {
        let json = #"{"id":"x","error":{"code":"server_not_running","message":"no server"}}"#
        #expect(ContextParsing.herdr(snapshotJSON: Data(json.utf8)) == nil)
        #expect(ContextParsing.herdr(snapshotJSON: Data("garbage".utf8)) == nil)
    }

    @Test func intellijWithDocument() {
        let context = ContextParsing.intellij(
            windowTitle: "merlin – CacheService.java", documentURL: URL(fileURLWithPath: "/src/merlin/CacheService.java"))
        #expect(context.kind == .intellij)
        #expect(context.label == "merlin – CacheService.java")
        #expect(context.url?.absoluteString == "idea://open?file=/src/merlin/CacheService.java")
    }

    @Test func intellijWithoutDocument() {
        let context = ContextParsing.intellij(windowTitle: "merlin – CacheService.java", documentURL: nil)
        #expect(context.url == nil)
        #expect(context.bundleID == "com.jetbrains.intellij")
    }

    @Test func pastedSlackLink() {
        let context = ContextParsing.pasted("  https://example.slack.com/archives/C1/p2 ")
        #expect(context?.kind == .slack)
        #expect(context?.url?.absoluteString == "https://example.slack.com/archives/C1/p2")
    }

    @Test func pastedOtherLinks() {
        #expect(ContextParsing.pasted("https://mail.google.com/mail/u/0/#inbox/x")?.kind == .gmail)
        #expect(ContextParsing.pasted("https://jira.example.com/browse/RS-123")?.label == "jira.example.com")
        #expect(ContextParsing.pasted("not a link") == nil)
    }

    @Test func appContext() {
        #expect(ContextParsing.app(name: "Notes", bundleID: "com.apple.Notes", windowTitle: "Courses").label == "Notes · Courses")
        #expect(ContextParsing.app(name: "Notes", bundleID: nil, windowTitle: "  ").label == "Notes")
    }

    @Test func timeoutReturnsFallback() async {
        let start = ContinuousClock.now
        let result = await ContextParsing.firstResult(timeout: .milliseconds(100), fallback: "fallback") {
            try? await Task.sleep(for: .seconds(2))
            return "late"
        }
        #expect(result == "fallback")
        #expect(ContinuousClock.now - start < .seconds(1))
    }

    @Test func fastWorkWins() async {
        let result = await ContextParsing.firstResult(timeout: .seconds(1), fallback: "fallback") { "fast" }
        #expect(result == "fast")
    }
}
