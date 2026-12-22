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
        let context = ContextParsing.slack(windowTitle: nil, clipboard: link, changedAt: now.addingTimeInterval(-30), now: now)
        #expect(context.kind == .slack)
        #expect(context.label == "Slack")
        #expect(context.url?.absoluteString == link)
    }

    @Test func slackLinkStaleIsIgnored() {
        let link = "https://example.slack.com/archives/C0123/p1700000000123456"
        #expect(ContextParsing.slack(windowTitle: nil, clipboard: link, changedAt: now.addingTimeInterval(-61), now: now).url == nil)
        #expect(ContextParsing.slack(windowTitle: nil, clipboard: link, changedAt: nil, now: now).url == nil)
    }

    @Test func nonSlackClipboardIsIgnored() {
        #expect(ContextParsing.slack(windowTitle: nil, clipboard: "hello", changedAt: now, now: now).url == nil)
        #expect(ContextParsing.slack(windowTitle: nil, clipboard: "https://evil.com/slack.com/archives/x", changedAt: now, now: now).url == nil)
    }

    @Test func slackConversationFromWindowTitle() {
        func label(_ title: String?) -> String {
            ContextParsing.slack(windowTitle: title, clipboard: nil, changedAt: nil, now: now).label
        }
        #expect(label("Viviane Chastagner (DM) - Vidal - 32 new items - Slack") == "Viviane Chastagner")
        #expect(label("deploy (Channel) - Vidal - Slack") == "#deploy")
        #expect(label("Threads - Vidal - Slack") == "Threads")
        #expect(label("Slack") == "Slack")
        #expect(label(nil) == "Slack")
    }

    @Test func slackConversationLinkFromPage() {
        func url(_ page: String?, clipboard: String? = nil) -> String? {
            ContextParsing.slack(windowTitle: nil, page: page.flatMap(URL.init(string:)), clipboard: clipboard,
                                 changedAt: now, now: now).url?.absoluteString
        }
        #expect(url("https://app.slack.com/client/T01/C9") == "slack://channel?team=T01&id=C9")
        #expect(url("https://app.slack.com/client/T01/D3B/thread/D3B-1796134131.415049") == "slack://channel?team=T01&id=D3B")
        // Views that are not a conversation.
        #expect(url("https://app.slack.com/client/T01/threads") == nil)
        #expect(url("https://app.slack.com/client/T01") == nil)
        #expect(url("https://evil.com/client/T01/C9") == nil)
        #expect(url(nil) == nil)
        // A message link just copied is more precise.
        let message = "https://acme.slack.com/archives/C9/p1796134131415049"
        #expect(url("https://app.slack.com/client/T01/C9", clipboard: message) == message)
    }

    @Test func slackPermalinkBecomesAppLink() {
        let rootState = Data(#"{"workspaces":{"T01":{"id":"T01","domain":"acme","url":"https://acme.slack.com/"}},"other":1}"#.utf8)
        let teamIDs = ContextParsing.slackTeamIDs(rootState: rootState)
        #expect(teamIDs == ["acme.slack.com": "T01"])
        let message = URL(string: "https://acme.slack.com/archives/D3B/p1796134131415049")!
        #expect(ContextParsing.slackAppLink(message, teamIDs: teamIDs)?.absoluteString
                == "slack://channel?team=T01&id=D3B&message=1796134131.415049")
        let channel = URL(string: "https://acme.slack.com/archives/C9")!
        #expect(ContextParsing.slackAppLink(channel, teamIDs: teamIDs)?.absoluteString == "slack://channel?team=T01&id=C9")
        #expect(ContextParsing.slackAppLink(URL(string: "https://other.slack.com/archives/C9")!, teamIDs: teamIDs) == nil)
        #expect(ContextParsing.slackTeamIDs(rootState: Data("nope".utf8)).isEmpty)
    }

    @Test func intellijWithDocument() {
        let context = ContextParsing.intellij(
            windowTitle: "merlin – CacheService.java", documentURL: URL(fileURLWithPath: "/src/merlin/CacheService.java"))
        #expect(context.kind == .intellij)
        #expect(context.label == "merlin – CacheService.java")
        #expect(context.url?.absoluteString == "idea://open?file=/src/merlin/CacheService.java")
    }

    @Test func intellijEscapesThePath() {
        let context = ContextParsing.intellij(
            windowTitle: "app – Foo.cs", documentURL: URL(fileURLWithPath: "/src/C#/a&b.cs"))
        #expect(context.url?.absoluteString == "idea://open?file=/src/C%23/a%26b.cs")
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

    @Test func pastedLinkWithoutScheme() {
        #expect(ContextParsing.pasted("example.slack.com/archives/C1/p2")?.kind == .slack)
        #expect(ContextParsing.pasted("not a link") == nil)
    }

    @Test func linkInTitleBecomesContext() {
        let (title, context) = ContextParsing.linkInTitle("Tickets de Charles : https://example.slack.com/archives/C1/p2", context: nil)
        #expect(title == "Tickets de Charles")
        #expect(context?.kind == .slack)
    }

    @Test func linkInTitleMatchingContextLeavesTitle() {
        let slack = TaskContext(kind: .slack, label: "Slack", url: URL(string: "https://example.slack.com/archives/C1/p2"))
        #expect(ContextParsing.linkInTitle("Voir https://example.slack.com/archives/C1/p2", context: slack) == ("Voir", slack))
    }

    @Test func linkInTitleKeptWhenContextPointsElsewhere() {
        let herdr = TaskContext(kind: .herdr, label: "soup-cve")
        let title = "Voir https://example.com/x"
        #expect(ContextParsing.linkInTitle(title, context: herdr) == (title, herdr))
        #expect(ContextParsing.linkInTitle("https://example.com/x", context: nil).title == "https://example.com/x")
    }

    @Test func selectionBecomesOneLineTitle() {
        #expect(ContextParsing.selectionTitle("  Relire la\n\tPR  du  rules-builder \n") == "Relire la PR du rules-builder")
        #expect(ContextParsing.selectionTitle(" \n ") == nil)
        #expect(ContextParsing.selectionTitle(nil) == nil)
        #expect(ContextParsing.selectionTitle(String(repeating: "a", count: 300)) == String(repeating: "a", count: 199) + "…")
    }

    @Test func onlyTextCopiedInTheLastFiveSecondsStandsInForASelection() {
        #expect(ContextParsing.copiedSelection("avail est pr", changedAt: now.addingTimeInterval(-5), now: now) == "avail est pr")
        #expect(ContextParsing.copiedSelection("avail est pr", changedAt: now.addingTimeInterval(-6), now: now) == nil)
        #expect(ContextParsing.copiedSelection("avail est pr", changedAt: nil, now: now) == nil)
        #expect(ContextParsing.copiedSelection(" https://acme.slack.com/archives/C1/p1 ", changedAt: now, now: now) == nil)
    }

    @Test func longSelectionIsCutAfterAWholeWord() {
        let words = String(repeating: "x", count: 180) + " voir https://github.com/jcgay/ardoise/pull/22 fin"
        let title = ContextParsing.selectionTitle(words)
        #expect(title == String(repeating: "x", count: 180) + " voir …")
        #expect(ContextParsing.linkInTitle(title!, context: nil).context == nil)
    }
}
