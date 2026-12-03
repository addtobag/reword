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
    case notFound(Provider)
    case notLoggedIn(Provider)
    /// The plan's usage limit or spend cap is reached (only detected for ChatGPT/Codex so far).
    case usageLimit(Provider)
    case timedOut(Provider, seconds: Int)
    case badResponse(Provider, String)
    case failed(Provider, String)

    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            "No text was selected."
        case .notFound(let p):
            "Couldn't find \(p.toolName). Install it, or set the path to `\(p.command)` in Settings."
        case .notLoggedIn(let p):
            "\(p.toolName) isn't logged in. Open Terminal, run `\(p.loginCommand)`, and log in."
        case .usageLimit(let p):
            "You've hit your \(p.displayName) usage limit. Try again later."
        case .timedOut(let p, let seconds):
            "\(p.displayName) took longer than \(seconds) seconds. Try again."
        case .badResponse(let p, let detail):
            "\(p.displayName) sent back something Reword couldn't read. \(detail)"
        case .failed(let p, let detail):
            "\(p.toolName) reported an error: \(detail)"
        }
    }
}
