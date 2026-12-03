import Foundation
import Observation

/// The owner's settings, kept in UserDefaults. The shortcut itself is stored by KeyboardShortcuts.
/// Model and path are kept separately for each provider. The Claude ones keep their original keys,
/// so existing settings carry over unchanged and the provider starts as Claude.
@Observable
public final class SettingsStore {
    enum Key {
        static let styleNote = "styleNote"
        static let samples = "writingSamples"
        static let provider = "provider"
        static let model = "model"              // Claude model (original key)
        static let claudePath = "claudePath"
        static let chatgptModel = "chatgptModel"
        static let codexPath = "codexPath"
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

    public var provider: Provider {
        didSet { defaults.set(provider.rawValue, forKey: Key.provider) }
    }

    /// The Claude model.
    public var model: String {
        didSet { defaults.set(model, forKey: Key.model) }
    }

    /// Empty means "find it automatically".
    public var claudePath: String {
        didSet { defaults.set(claudePath, forKey: Key.claudePath) }
    }

    public var chatgptModel: String {
        didSet { defaults.set(chatgptModel, forKey: Key.chatgptModel) }
    }

    /// Empty means "find it automatically".
    public var codexPath: String {
        didSet { defaults.set(codexPath, forKey: Key.codexPath) }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        styleNote = defaults.string(forKey: Key.styleNote) ?? ""
        samples = Self.normalised(defaults.stringArray(forKey: Key.samples) ?? [])
        provider = defaults.string(forKey: Key.provider).flatMap(Provider.init(rawValue:)) ?? .claude
        model = defaults.string(forKey: Key.model) ?? Provider.claude.defaultModel
        claudePath = defaults.string(forKey: Key.claudePath) ?? ""
        chatgptModel = defaults.string(forKey: Key.chatgptModel) ?? Provider.chatgpt.defaultModel
        codexPath = defaults.string(forKey: Key.codexPath) ?? ""
    }

    public var voice: VoiceProfile {
        VoiceProfile(styleNote: styleNote, samples: samples)
    }

    public func model(for provider: Provider) -> String {
        switch provider {
        case .claude: model
        case .chatgpt: chatgptModel
        }
    }

    public func path(for provider: Provider) -> String {
        switch provider {
        case .claude: claudePath
        case .chatgpt: codexPath
        }
    }

    /// The chosen provider's model, for the settings picker.
    public var activeModel: String {
        get { model(for: provider) }
        set {
            switch provider {
            case .claude: model = newValue
            case .chatgpt: chatgptModel = newValue
            }
        }
    }

    /// The chosen provider's path override, for the settings field.
    public var activePath: String {
        get { path(for: provider) }
        set {
            switch provider {
            case .claude: claudePath = newValue
            case .chatgpt: codexPath = newValue
            }
        }
    }

    /// A Rewriter configured from the current settings.
    public func makeRewriter() -> Rewriter {
        Rewriter(provider: provider, model: activeModel, voice: voice,
                 pathOverride: activePath.isEmpty ? nil : activePath)
    }

    static func normalised(_ samples: [String]) -> [String] {
        let capped = Array(samples.prefix(PromptBuilder.maxSamples))
        return capped + Array(repeating: "", count: PromptBuilder.maxSamples - capped.count)
    }
}
