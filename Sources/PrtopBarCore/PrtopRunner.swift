import Foundation

public enum PrtopError: Error, Equatable, LocalizedError, Sendable {
    /// prtop could not be started, or is not on the PATH.
    case notFound(String)
    /// This prtop predates `--json`.
    case noJSON
    case failed(code: Int32, message: String)
    case unreadable(String)
    case timedOut(seconds: Int)

    public var errorDescription: String? {
        switch self {
        case .notFound(let message): "prtop not found: \(message)"
        case .noJSON: "This prtop has no --json option: update prtop."
        case .failed(_, let message): message
        case .unreadable(let message): "prtop's output was unreadable: \(message)"
        case .timedOut(let seconds): "prtop gave no answer in \(seconds) s"
        }
    }

    /// The error as prtop or the shell wrote it, read from its stderr and exit code.
    static func from(code: Int32, stderr: String) -> PrtopError {
        if stderr.contains("unrecognized arguments: --json") {
            return .noJSON
        }
        if code == 127 {
            return .notFound(lastLine(of: stderr))
        }
        let message: String? = stderr
            .split(separator: "\n")
            .map { $0.replacingOccurrences(of: "prtop: ", with: "") }
            .last { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return .failed(code: code, message: message ?? "prtop exited with \(code)")
    }

    private static func lastLine(of text: String) -> String {
        text.split(separator: "\n").last.map(String.init) ?? "command not found"
    }
}

/// The PATH a GUI app needs to find prtop, `glab` and `gh`. An app launched at
/// login gets launchd's bare PATH, so the user's own comes from their login
/// shell, with the usual install folders after it.
public enum ShellPath {
    static let marker = "__PRTOP_BAR_PATH__"

    public static let fallbacks = [
        "~/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin",
    ]

    /// The PATH between the markers the probe prints, whatever a shell's
    /// startup files print around it.
    public static func parse(_ output: String) -> String? {
        let parts = output.components(separatedBy: marker)
        guard parts.count >= 3 else { return nil }
        let path = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }

    /// `probed` first, then each fallback it lacks.
    public static func merge(_ probed: String?, home: String) -> String {
        var seen = Set<String>()
        let entries = (probed?.split(separator: ":").map(String.init) ?? [])
            + fallbacks.map { $0.replacingOccurrences(of: "~", with: home) }
        return entries.filter { !$0.isEmpty && seen.insert($0).inserted }.joined(separator: ":")
    }

    /// Asks the user's login shell for its PATH, giving up after `timeout`.
    public static func probe(shell: String, timeout: TimeInterval = 10) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-l", "-i", "-c", "printf '\(marker)%s\(marker)' \"$PATH\""]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            return nil
        }
        let deadline = DispatchTime.now() + timeout
        DispatchQueue.global().asyncAfter(deadline: deadline) {
            if process.isRunning { process.terminate() }
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return parse(String(decoding: data, as: UTF8.self))
    }
}

/// Runs `<command> --json` once and reads its report.
public struct PrtopRunner: Sendable {
    public var command: String
    public var path: String
    public var timeout: TimeInterval

    public init(command: String = "prtop", path: String, timeout: TimeInterval = 120) {
        self.command = command
        self.path = path
        self.timeout = timeout
    }

    public func fetch() async throws -> Report {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result { try fetchNow() })
            }
        }
    }

    /// The shell line that runs prtop.
    public var shellLine: String { "\(command) --json" }

    func fetchNow() throws -> Report {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", shellLine]
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = path
        // The output is read by a program, never shown in a terminal.
        environment["NO_COLOR"] = "1"
        process.environment = environment
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw PrtopError.notFound(error.localizedDescription)
        }

        let timedOut = TimeoutFlag()
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
            if process.isRunning {
                timedOut.set()
                process.terminate()
            }
        }
        // Both pipes drain at once, so neither fills up and stalls prtop.
        let group = DispatchGroup()
        var errData = Data()
        group.enter()
        DispatchQueue.global().async {
            errData = stderr.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        let outData = stdout.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()

        if timedOut.isSet {
            throw PrtopError.timedOut(seconds: Int(timeout))
        }
        guard process.terminationStatus == 0 else {
            throw PrtopError.from(code: process.terminationStatus, stderr: String(decoding: errData, as: UTF8.self))
        }
        return try Self.read(outData)
    }

    /// The report on the last line of output: one fetch prints one line.
    static func read(_ data: Data) throws -> Report {
        let text = String(decoding: data, as: UTF8.self)
        guard let line = text.split(separator: "\n").last(where: { !$0.isEmpty }) else {
            throw PrtopError.unreadable("no output")
        }
        do {
            return try Report.decode(Data(line.utf8))
        } catch {
            throw PrtopError.unreadable(String(line.prefix(120)))
        }
    }
}

private final class TimeoutFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func set() { lock.withLock { value = true } }
    var isSet: Bool { lock.withLock { value } }
}
