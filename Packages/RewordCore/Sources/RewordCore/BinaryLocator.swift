import Foundation

/// Finds the `claude` or `codex` binary. Apps started from Finder don't get the shell's PATH,
/// so this checks the usual install locations.
public struct BinaryLocator: Sendable {
    public var home: URL
    public var pathEnvironment: String
    public var isExecutable: @Sendable (String) -> Bool

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                pathEnvironment: String = ProcessInfo.processInfo.environment["PATH"] ?? "",
                isExecutable: @escaping @Sendable (String) -> Bool = { BinaryLocator.isExecutableFile($0) }) {
        self.home = home
        self.pathEnvironment = pathEnvironment
        self.isExecutable = isExecutable
    }

    /// An executable regular file (or a link to one). Folders are "executable" to the file system but not runnable.
    public static func isExecutableFile(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            && !isDirectory.boolValue
            && FileManager.default.isExecutableFile(atPath: path)
    }

    /// Places to look, most likely first.
    public func candidates(for provider: Provider) -> [String] {
        let h = home.path
        var list: [String]
        switch provider {
        case .claude:
            list = [
                "\(h)/.local/bin/claude",
                "\(h)/.claude/local/claude",
                "/opt/homebrew/bin/claude",
                "/usr/local/bin/claude",
                "\(h)/.npm-global/bin/claude",
                "\(h)/.bun/bin/claude",
                "\(h)/.volta/bin/claude",
            ]
        case .chatgpt:
            list = [
                "\(h)/.local/bin/codex",
                "/opt/homebrew/bin/codex",
                "/usr/local/bin/codex",
                "\(h)/.npm-global/bin/codex",
            ] + nvmBinaries(named: "codex")
        }
        list += pathEnvironment.split(separator: ":").map { "\($0)/\(provider.command)" }
        var seen = Set<String>()
        return list.filter { seen.insert($0).inserted }
    }

    /// `~/.nvm/versions/node/*/bin/<name>`, newest Node first.
    func nvmBinaries(named name: String) -> [String] {
        let root = home.appendingPathComponent(".nvm/versions/node").path
        let versions = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
        return versions
            .filter { !$0.hasPrefix(".") }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
            .map { "\(root)/\($0)/bin/\(name)" }
    }

    /// Uses the path from Settings if given (expanding `~`), otherwise searches.
    public func locate(_ provider: Provider, override: String? = nil) -> URL? {
        if let override = override?.trimmingCharacters(in: .whitespacesAndNewlines), !override.isEmpty {
            let expanded = override.hasPrefix("~") ? home.path + override.dropFirst() : override
            return isExecutable(expanded) ? URL(fileURLWithPath: expanded) : nil
        }
        return candidates(for: provider).first(where: isExecutable).map { URL(fileURLWithPath: $0) }
    }

    /// PATH for the child process: the binary's folder plus common ones, so an npm-installed
    /// `claude` or `codex` can find `node`.
    public func childPath(for binary: URL) -> String {
        let dirs = [binary.deletingLastPathComponent().path, "\(home.path)/.local/bin", "/opt/homebrew/bin",
                    "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
            + pathEnvironment.split(separator: ":").map(String.init)
        var seen = Set<String>()
        return dirs.filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: ":")
    }
}
