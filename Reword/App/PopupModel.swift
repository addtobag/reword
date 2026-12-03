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
    /// The grabbed text. Memory only, cleared when the popup closes.
    var original: String = ""
    /// The owner's steer for the versions showing or being made; nil for a plain rewrite. Memory only, like `original`.
    var instruction: String?

    var onCopy: (RewriteStyle) -> Void = { _ in }
    var onReplace: (RewriteStyle) -> Void = { _ in }
    var onClose: () -> Void = {}
    /// Runs the last rewrite again, with the same instruction (if any).
    var onRetry: () -> Void = {}
    /// Rewrites the original again with the owner's steer ("make it warmer"). Cancels a run still going.
    /// Blank steers are ignored.
    var onSteer: (String) -> Void = { _ in }
    var onOpenAccessibilitySettings: () -> Void = {}
    var onOpenTerminal: () -> Void = {}
    var onOpenAISettings: () -> Void = {}

    var isLoading: Bool {
        if case .loading = state { return true }
        return false
    }

    var rewrites: Rewrites? {
        if case .loaded(let r, _) = state { return r }
        return nil
    }

    /// One line for the "Your text:" strip.
    var originalPreview: String {
        original.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
