import Foundation

/// Where a task came from, and how to get back there.
public struct TaskContext: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case gmail, slack, intellij, herdr, browser, finder, app
    }

    public var kind: Kind
    /// Short text shown in the chip: mail subject, page title, file name, workspace label.
    public var label: String
    public var url: URL?
    /// App to activate when there is no URL to open.
    public var bundleID: String?
    /// Where a Herdr context was captured, to go back to its agent.
    public var herdr: HerdrLocation?

    public init(kind: Kind, label: String, url: URL? = nil, bundleID: String? = nil, herdr: HerdrLocation? = nil) {
        self.kind = kind
        self.label = label
        self.url = url
        self.bundleID = bundleID
        self.herdr = herdr
    }
}
