import Foundation

/// Finds the `claude` binary. Apps started from Finder don't get the shell's PATH,
/// so this checks the usual install locations.
public struct ClaudeLocator: Sendable {
    public var home: URL
    public var pathEnvironment: String
    public var isExecutable: @Sendable (String) -> Bool

    public init(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                pathEnvironment: String = ProcessInfo.processInfo.environment["PATH"] ?? "",
                isExecutable: @escaping @Sendable (String) -> Bool = { ClaudeLocator.isExecutableFile($0) }) {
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
    public var candidates: [String] {
        let h = home.path
        var list = [
            "\(h)/.local/bin/claude",
            "\(h)/.claude/local/claude",
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude",
            "\(h)/.npm-global/bin/claude",
            "\(h)/.bun/bin/claude",
            "\(h)/.volta/bin/claude",
        ]
        list += pathEnvironment.split(separator: ":").map { "\($0)/claude" }
        var seen = Set<String>()
        return list.filter { seen.insert($0).inserted }
    }

    /// Uses the path from Settings if given (expanding `~`), otherwise searches.
    public func locate(override: String? = nil) -> URL? {
        if let override = override?.trimmingCharacters(in: .whitespacesAndNewlines), !override.isEmpty {
            let expanded = override.hasPrefix("~") ? home.path + override.dropFirst() : override
            return isExecutable(expanded) ? URL(fileURLWithPath: expanded) : nil
        }
        return candidates.first(where: isExecutable).map { URL(fileURLWithPath: $0) }
    }

    /// PATH for the child process: the binary's folder plus common ones, so an npm-installed
    /// `claude` can find `node`.
    public func childPath(for binary: URL) -> String {
        let dirs = [binary.deletingLastPathComponent().path, "\(home.path)/.local/bin", "/opt/homebrew/bin",
                    "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
            + pathEnvironment.split(separator: ":").map(String.init)
        var seen = Set<String>()
        return dirs.filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: ":")
    }
}
