import Foundation
import Observation
import RewordCore

/// What the popup is showing. Kept apart from the view so the look can change freely.
@MainActor
@Observable
final class PopupModel {
    enum Problem: Equatable {
        case claudeNotFound
        case notLoggedIn
        case timedOut(seconds: Int)
        case needsAccessibility
        case noSelection
        case other(String)

        init(_ error: Error) {
            switch error as? RewriteError {
            case .claudeNotFound?: self = .claudeNotFound
            case .notLoggedIn?: self = .notLoggedIn
            case .timedOut(let s)?: self = .timedOut(seconds: s)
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

    var onCopy: (RewriteStyle) -> Void = { _ in }
    var onReplace: (RewriteStyle) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onRetry: () -> Void = {}
    var onOpenAccessibilitySettings: () -> Void = {}
    var onOpenTerminal: () -> Void = {}
    var onSetClaudeLocation: () -> Void = {}

    var rewrites: Rewrites? {
        if case .loaded(let r, _) = state { return r }
        return nil
    }

    /// One line for the "Your text:" strip.
    var originalPreview: String {
        original.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
