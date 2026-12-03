import Foundation
import Observation
import RewordCore

/// What the popup is showing. Kept apart from the view so the look can change freely.
@MainActor
@Observable
final class PopupModel {
    enum Problem: Equatable {
        case notFound(Provider)
        case notLoggedIn(Provider)
        case usageLimit(Provider)
        case timedOut(Provider, seconds: Int)
        case needsAccessibility
        case noSelection
        /// Replace couldn't paste because the original app quit or wouldn't come forward.
        case couldNotPaste(appName: String?)
        case other(String)

        /// Problems that happen before any text was grabbed, or after it's gone: no "Your text" strip.
        var hidesOriginal: Bool {
            switch self {
            case .needsAccessibility, .noSelection, .couldNotPaste: true
            default: false
            }
        }

        init(_ error: Error) {
            switch error as? RewriteError {
            case .notFound(let p)?: self = .notFound(p)
            case .notLoggedIn(let p)?: self = .notLoggedIn(p)
            case .usageLimit(let p)?: self = .usageLimit(p)
            case .timedOut(let p, let s)?: self = .timedOut(p, seconds: s)
            case .emptyInput?: self = .noSelection
            default: self = .other(error.localizedDescription)
            }
        }
    }

    enum State: Equatable {
        case loading(started: Date)
        case loaded(Rewrites, took: TimeInterval)
        case failed(Problem)
    }

    var state: State = .loading(started: .now)
    var original: String = ""
    /// Tallest a version's text may get before it scrolls inside its card; set from the screen.
    var maxTextHeight: CGFloat = Theme.cardTextMaxDefault

    var onCopy: (RewriteStyle) -> Void = { _ in }
    var onReplace: (RewriteStyle) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onRetry: () -> Void = {}
    var onOpenAccessibilitySettings: () -> Void = {}
    var onOpenTerminal: () -> Void = {}
    var onOpenAISettings: () -> Void = {}

    var rewrites: Rewrites? {
        if case .loaded(let r, _) = state { return r }
        return nil
    }

    /// One line for the "Your text:" strip.
    var originalPreview: String {
        original.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
