import Foundation
import Observation
import RewordCore

/// What the popup is showing. Kept apart from the view so the look can change freely.
@MainActor
@Observable
final class PopupModel {
    enum State: Equatable {
        case loading
        case loaded(Rewrites)
        case failed(message: String, needsAccessibility: Bool)
    }

    var state: State = .loading
    var original: String = ""

    var onCopy: (RewriteStyle) -> Void = { _ in }
    var onReplace: (RewriteStyle) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onOpenAccessibilitySettings: () -> Void = {}

    var rewrites: Rewrites? {
        if case .loaded(let r) = state { return r }
        return nil
    }
}
