import Darwin
import Foundation

public struct ProcessResult: Sendable, Equatable {
    public var stdout: String
    public var stderr: String
    public var exitCode: Int32

    public init(stdout: String, stderr: String, exitCode: Int32) {
        self.stdout = stdout
        self.stderr = stderr
        self.exitCode = exitCode
    }
}

public struct ProcessTimedOut: Error {}

public struct ProcessLaunchFailed: Error, LocalizedError {
    public let code: Int32
    public var errorDescription: String? { "Couldn't start Claude Code (\(String(cString: strerror(code))))." }
}

/// Runs a command and returns its output. A protocol so the Rewriter can be tested without `claude`.
public protocol ProcessRunning: Sendable {
    func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
             workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult
}

/// Runs a child in its own process group, so a timeout or cancel can stop it and anything it started.
public struct ProcessRunner: ProcessRunning {
    /// How long to wait after SIGTERM before SIGKILL.
    public var killGrace: TimeInterval = 2

    public init() {}

    /// Writing to a child that has already exited raises SIGPIPE, which would kill the app.
    /// Ignore it so the write just fails with EPIPE instead.
    private static let ignoreSIGPIPE: Void = { signal(SIGPIPE, SIG_IGN) }()

    public func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
                    workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult {
        _ = Self.ignoreSIGPIPE
        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        let pid = try spawn(executable: executable, arguments: arguments, environment: environment,
                            workingDirectory: workingDirectory, stdin: inPipe, stdout: outPipe, stderr: errPipe)
        // The child's ends now belong to the child.
        try? inPipe.fileHandleForReading.close()
        try? outPipe.fileHandleForWriting.close()
        try? errPipe.fileHandleForWriting.close()

        let box = OutputBox()
        outPipe.fileHandleForReading.readabilityHandler = { box.appendOut($0.availableData) }
        errPipe.fileHandleForReading.readabilityHandler = { box.appendErr($0.availableData) }
        let timedOut = Flag()
        let reaped = Flag()
        let grace = killGrace

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ProcessResult, Error>) in
                // Timer first, so a child that never reads stdin still times out. On timeout, stop the group;
                // the waitpid thread below reports the timeout once the child has really gone (at most `grace` later).
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                    if timedOut.setIfFirst() { Self.stop(processGroup: pid, grace: grace, reaped: reaped) }
                }

                // Write stdin off the calling thread; a full pipe blocks until the child reads.
                let input = inPipe.fileHandleForWriting
                DispatchQueue.global().async {
                    try? input.write(contentsOf: Data(stdin.utf8))
                    try? input.close()
                }

                DispatchQueue.global().async {
                    var status: Int32 = 0
                    while waitpid(pid, &status, 0) == -1 && errno == EINTR {}
                    // claude has exited: stop anything it left behind in its group straight away, so no leftover
                    // child holds stdout/stderr open (which would block readToEnd below). Done before marking
                    // reaped, so the pgid can't have been reused yet by anything of ours.
                    kill(-pid, SIGKILL)
                    reaped.setIfFirst()
                    outPipe.fileHandleForReading.readabilityHandler = nil
                    errPipe.fileHandleForReading.readabilityHandler = nil
                    // Claim the flag: if the timer got there first this run timed out; otherwise the
                    // timer will now do nothing (so it can't signal a reused pid).
                    guard timedOut.setIfFirst() else {
                        continuation.resume(throwing: ProcessTimedOut())
                        return
                    }
                    box.appendOut((try? outPipe.fileHandleForReading.readToEnd()) ?? Data())
                    box.appendErr((try? errPipe.fileHandleForReading.readToEnd()) ?? Data())
                    continuation.resume(returning: ProcessResult(
                        stdout: box.out, stderr: box.err, exitCode: Self.exitCode(from: status)))
                }
            }
        } onCancel: {
            // The waitpid thread resumes the caller once the child has gone.
            Self.stop(processGroup: pid, grace: grace, reaped: reaped)
        }
    }

    /// SIGTERM to the whole group, then SIGKILL after `grace` unless claude has already been reaped
    /// (in which case its group was already killed, and the pid may since belong to something else).
    static func stop(processGroup pid: pid_t, grace: TimeInterval, reaped: Flag) {
        kill(-pid, SIGTERM)
        DispatchQueue.global().asyncAfter(deadline: .now() + grace) {
            if !reaped.isSet { kill(-pid, SIGKILL) }
        }
    }

    static func exitCode(from status: Int32) -> Int32 {
        let signal = status & 0x7f
        return signal == 0 ? (status >> 8) & 0xff : 128 + signal
    }

    private func spawn(executable: URL, arguments: [String], environment: [String: String], workingDirectory: URL,
                       stdin: Pipe, stdout: Pipe, stderr: Pipe) throws -> pid_t {
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, stdin.fileHandleForReading.fileDescriptor, 0)
        posix_spawn_file_actions_adddup2(&actions, stdout.fileHandleForWriting.fileDescriptor, 1)
        posix_spawn_file_actions_adddup2(&actions, stderr.fileHandleForWriting.fileDescriptor, 2)
        posix_spawn_file_actions_addchdir_np(&actions, workingDirectory.path)

        var attributes: posix_spawnattr_t?
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        // Own process group (so we can signal all of it), no inherited file descriptors,
        // and SIGPIPE back to normal for the child.
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETPGROUP | POSIX_SPAWN_CLOEXEC_DEFAULT | POSIX_SPAWN_SETSIGDEF))
        posix_spawnattr_setpgroup(&attributes, 0)
        var defaults = sigset_t()
        sigemptyset(&defaults)
        sigaddset(&defaults, SIGPIPE)
        posix_spawnattr_setsigdefault(&attributes, &defaults)

        let argv = ([executable.path] + arguments).map { strdup($0) } + [nil]
        let envp = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer {
            argv.forEach { free($0) }
            envp.forEach { free($0) }
        }

        var pid: pid_t = 0
        let rc = posix_spawn(&pid, executable.path, &actions, &attributes, argv, envp)
        guard rc == 0 else { throw ProcessLaunchFailed(code: rc) }
        return pid
    }
}

private final class OutputBox: @unchecked Sendable {
    private let lock = NSLock()
    private var outData = Data(), errData = Data()
    func appendOut(_ d: Data) { lock.withLock { outData.append(d) } }
    func appendErr(_ d: Data) { lock.withLock { errData.append(d) } }
    var out: String { lock.withLock { String(decoding: outData, as: UTF8.self) } }
    var err: String { lock.withLock { String(decoding: errData, as: UTF8.self) } }
}

final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.withLock { value } }
    /// Sets the flag; returns true only for the first caller.
    @discardableResult func setIfFirst() -> Bool {
        lock.withLock {
            if value { return false }
            value = true
            return true
        }
    }
}
