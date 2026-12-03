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

    /// The note flow (D-108 "Add a note"). Runs alongside `state`, so the versions already made stay on screen.
    enum NoteRun: Equatable {
        case idle
        case running(note: String, started: Date)
        case failed(note: String, Problem)
    }

    /// Versions made with the owner's note.
    struct Noted: Equatable {
        var note: String
        var rewrites: Rewrites
        var took: TimeInterval
    }

    /// The plain rewrite. Its versions are kept while a note is in use, so removing the note brings them back.
    var state: State = .loading(started: .now)
    /// The grabbed text. Memory only, cleared when the popup closes.
    var original: String = ""
    /// Tallest a version's text may get before it scrolls inside its card; set from the screen.
    var maxTextHeight: CGFloat = Theme.cardTextMaxDefault

    /// Everything below is memory only too, and cleared when the popup closes or a new grab starts.
    var noted: Noted?
    var noteRun: NoteRun = .idle
    var noteFieldOpen = false
    /// What's typed in the note field.
    var noteDraft = ""
    /// Mirrors the field's keyboard focus, so the Polished card can drop its outline while typing.
    var noteFieldFocused = false
    /// Bumped to put the keyboard back in the open note field.
    var noteFocusRequest = 0

    var onCopy: (RewriteStyle) -> Void = { _ in }
    var onReplace: (RewriteStyle) -> Void = { _ in }
    var onClose: () -> Void = {}
    /// Runs the plain rewrite again.
    var onRetry: () -> Void = {}
    /// Rewrites the original again with the owner's note ("make it warmer"). Blank notes are ignored.
    var onSteer: (String) -> Void = { _ in }
    var onOpenAccessibilitySettings: () -> Void = {}
    var onOpenTerminal: () -> Void = {}
    var onOpenAISettings: () -> Void = {}

    /// The plain versions, before any note.
    var plainRewrites: Rewrites? {
        if case .loaded(let r, _) = state { return r }
        return nil
    }

    /// The versions on screen (and the ones Copy, Replace, Return and 1–3 use): the note's if there is one.
    var rewrites: Rewrites? { noted?.rewrites ?? plainRewrites }

    /// How long the versions on screen took.
    var took: TimeInterval? {
        if let noted { return noted.took }
        if case .loaded(_, let took) = state { return took }
        return nil
    }

    var isNoteRunning: Bool {
        if case .running = noteRun { return true }
        return false
    }

    /// A note can be added once there are versions and no note run is going.
    var canAddNote: Bool { plainRewrites != nil && !isNoteRunning }

    /// Opens the note field; "Change" and "Edit note" fill in the note already used.
    /// If it's already open, it keeps what's typed and just gets the keyboard back.
    func openNoteField(prefill: String? = nil) {
        guard canAddNote else { return }
        if noteFieldOpen {
            noteFocusRequest += 1
            return
        }
        if let prefill { noteDraft = prefill }
        if case .failed = noteRun { noteRun = .idle }
        noteFieldOpen = true
    }

    /// Esc in the field: closes only the field.
    func closeNoteField() {
        noteFieldOpen = false
        noteFieldFocused = false
        noteDraft = ""
    }

    /// × on the note strip: back to the original three versions.
    func removeNote() {
        noted = nil
        if case .failed = noteRun { noteRun = .idle }
        closeNoteField()
    }

    /// A new grab, or the popup closing: forget the note and anything typed.
    func resetNote() {
        noted = nil
        noteRun = .idle
        closeNoteField()
    }

    /// One line for the "Your text:" strip.
    var originalPreview: String {
        original.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
