import Foundation

/// The three versions Reword offers for a piece of text.
public struct Rewrites: Equatable, Sendable {
    public var polished: String
    public var concise: String
    public var detailed: String

    public init(polished: String, concise: String, detailed: String) {
        self.polished = polished
        self.concise = concise
        self.detailed = detailed
    }

    /// In display order: Polished first.
    public var all: [(style: RewriteStyle, text: String)] {
        RewriteStyle.allCases.map { ($0, self[$0]) }
    }

    public subscript(style: RewriteStyle) -> String {
        switch style {
        case .polished: polished
        case .concise: concise
        case .detailed: detailed
        }
    }
}

public enum RewriteStyle: String, CaseIterable, Sendable, Identifiable {
    case polished, concise, detailed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .polished: "Polished"
        case .concise: "Concise"
        case .detailed: "Detailed"
        }
    }
}

/// Everything that can go wrong with a rewrite, with a message the owner can act on.
public enum RewriteError: Error, Equatable, LocalizedError {
    case emptyInput
    case claudeNotFound
    case notLoggedIn
    case timedOut(seconds: Int)
    case badResponse(String)
    case claudeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            "No text was selected."
        case .claudeNotFound:
            "Couldn't find Claude Code. Install it, or set the path to `claude` in Settings."
        case .notLoggedIn:
            "Claude Code isn't logged in. Open Terminal, run `claude`, and log in."
        case .timedOut(let seconds):
            "Claude took longer than \(seconds) seconds. Try again."
        case .badResponse(let detail):
            "Claude sent back something Reword couldn't read. \(detail)"
        case .claudeFailed(let detail):
            "Claude Code reported an error: \(detail)"
        }
    }
}
