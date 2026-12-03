import Foundation
import Observation

/// The owner's settings, kept in UserDefaults. The shortcut itself is stored by KeyboardShortcuts.
@Observable
public final class SettingsStore {
    enum Key {
        static let styleNote = "styleNote"
        static let samples = "writingSamples"
        static let model = "model"
        static let claudePath = "claudePath"
    }

    @ObservationIgnored private let defaults: UserDefaults

    public var styleNote: String {
        didSet { defaults.set(styleNote, forKey: Key.styleNote) }
    }

    /// Always exactly `PromptBuilder.maxSamples` slots; blanks are skipped when building the prompt.
    public var samples: [String] {
        didSet {
            let fixed = Self.normalised(samples)
            if fixed != samples { samples = fixed; return }
            defaults.set(samples, forKey: Key.samples)
        }
    }

    public var model: String {
        didSet { defaults.set(model, forKey: Key.model) }
    }

    /// Empty means "find it automatically".
    public var claudePath: String {
        didSet { defaults.set(claudePath, forKey: Key.claudePath) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        styleNote = defaults.string(forKey: Key.styleNote) ?? ""
        samples = Self.normalised(defaults.stringArray(forKey: Key.samples) ?? [])
        model = defaults.string(forKey: Key.model) ?? Rewriter.defaultModel
        claudePath = defaults.string(forKey: Key.claudePath) ?? ""
    }

    public var voice: VoiceProfile {
        VoiceProfile(styleNote: styleNote, samples: samples)
    }

    /// A Rewriter configured from the current settings.
    public func makeRewriter() -> Rewriter {
        Rewriter(model: model, voice: voice, claudePathOverride: claudePath.isEmpty ? nil : claudePath)
    }

    static func normalised(_ samples: [String]) -> [String] {
        let capped = Array(samples.prefix(PromptBuilder.maxSamples))
        return capped + Array(repeating: "", count: PromptBuilder.maxSamples - capped.count)
    }
}
