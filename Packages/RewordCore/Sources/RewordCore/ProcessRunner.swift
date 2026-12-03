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

/// Runs a command and returns its output. A protocol so the Rewriter can be tested without `claude`.
public protocol ProcessRunning: Sendable {
    func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
             workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult
}

public struct ProcessRunner: ProcessRunning {
    public init() {}

    public func run(executable: URL, arguments: [String], stdin: String, environment: [String: String],
                    workingDirectory: URL, timeout: TimeInterval) async throws -> ProcessResult {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = workingDirectory

        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        process.standardInput = inPipe
        process.standardOutput = outPipe
        process.standardError = errPipe

        let box = OutputBox()
        outPipe.fileHandleForReading.readabilityHandler = { box.appendOut($0.availableData) }
        errPipe.fileHandleForReading.readabilityHandler = { box.appendErr($0.availableData) }

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ProcessResult, Error>) in
                let once = Once()
                process.terminationHandler = { proc in
                    outPipe.fileHandleForReading.readabilityHandler = nil
                    errPipe.fileHandleForReading.readabilityHandler = nil
                    box.appendOut(outPipe.fileHandleForReading.readDataToEndOfFile())
                    box.appendErr(errPipe.fileHandleForReading.readDataToEndOfFile())
                    once.run {
                        continuation.resume(returning: ProcessResult(
                            stdout: box.out, stderr: box.err, exitCode: proc.terminationStatus))
                    }
                }
                do {
                    try process.run()
                } catch {
                    once.run { continuation.resume(throwing: error) }
                    return
                }
                let input = inPipe.fileHandleForWriting
                try? input.write(contentsOf: Data(stdin.utf8))
                try? input.close()

                DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                    once.run {
                        if process.isRunning { process.terminate() }
                        continuation.resume(throwing: ProcessTimedOut())
                    }
                }
            }
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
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

private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func run(_ body: () -> Void) {
        let first = lock.withLock { () -> Bool in
            if done { return false }
            done = true
            return true
        }
        if first { body() }
    }
}
