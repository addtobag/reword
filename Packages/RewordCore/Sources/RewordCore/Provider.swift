import Foundation

/// Which AI does the rewriting. Each is used through its own command line tool, signed in with the
/// owner's existing subscription: Claude through Claude Code (`claude`), ChatGPT through OpenAI's Codex (`codex`).
public enum Provider: String, CaseIterable, Identifiable, Sendable {
    case claude
    case chatgpt

    public var id: String { rawValue }

    /// "Claude" / "ChatGPT": the AI, as the owner thinks of it.
    public var displayName: String {
        switch self {
        case .claude: "Claude"
        case .chatgpt: "ChatGPT"
        }
    }

    /// "Claude Code" / "Codex": the program Reword runs.
    public var toolName: String {
        switch self {
        case .claude: "Claude Code"
        case .chatgpt: "Codex"
        }
    }

    /// The command's file name.
    public var command: String {
        switch self {
        case .claude: "claude"
        case .chatgpt: "codex"
        }
    }

    /// What to run in Terminal to sign in.
    public var loginCommand: String {
        switch self {
        case .claude: "claude"
        case .chatgpt: "codex login"
        }
    }

    public var models: [ModelOption] {
        switch self {
        case .claude: [
            ModelOption(id: "sonnet", name: "Sonnet", note: "recommended"),
            ModelOption(id: "opus", name: "Opus"),
            ModelOption(id: "haiku", name: "Haiku"),
        ]
        case .chatgpt: [
            ModelOption(id: "gpt-6.2-sol", name: "GPT-6.2 Sol", note: "recommended"),
            ModelOption(id: "gpt-6-luna", name: "GPT-6 Luna", note: "fast"),
            ModelOption(id: "gpt-6.2-astra", name: "GPT-6.2 Astra", note: "strongest"),
        ]
        }
    }

    public var defaultModel: String { models[0].id }

    /// Short name for the menu: "Sonnet", "GPT-6.2 Sol". Unknown ids are shown as typed (Claude ones capitalised, as before).
    public func modelName(_ id: String) -> String {
        if let known = models.first(where: { $0.id == id }) { return known.name }
        switch self {
        case .claude: return id.prefix(1).uppercased() + id.dropFirst()
        case .chatgpt: return id
        }
    }
}

public struct ModelOption: Equatable, Sendable {
    public var id: String
    public var name: String
    public var note: String?

    public init(id: String, name: String, note: String? = nil) {
        self.id = id
        self.name = name
        self.note = note
    }

    /// "Sonnet (recommended)" for the picker.
    public var label: String { note.map { "\(name) (\($0))" } ?? name }
}
