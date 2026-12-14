import Foundation

/// Runs the system `jq` binary as a subprocess.
enum JQRunner {
    struct Result {
        var output: String
        var isError: Bool
    }

    static let candidatePaths = [
        "/opt/homebrew/bin/jq",   // Homebrew (Apple silicon)
        "/usr/local/bin/jq",      // Homebrew (Intel)
        "/opt/local/bin/jq",      // MacPorts
        "/usr/bin/jq",            // Ships with macOS 15+
    ]

    private static let lock = NSLock()
    private static var cachedURL: URL?

    /// Returns the jq binary, caching it once found.
    static func locate() -> URL? {
        lock.lock(); defer { lock.unlock() }
        if let url = cachedURL, FileManager.default.isExecutableFile(atPath: url.path) { return url }
        cachedURL = findJQ()
        return cachedURL
    }

    /// Looks in the usual install locations, then asks the user's login shell
    /// (GUI apps don't inherit the PATH from ~/.zshrc etc.).
    private static func findJQ() -> URL? {
        if let path = candidatePaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            return URL(fileURLWithPath: path)
        }
        return pathFromLoginShell()
    }

    private static func pathFromLoginShell() -> URL? {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: shell)
        process.arguments = ["-l", "-c", "command -v jq"]
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch { return nil }

        let killer = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 3, execute: killer)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        killer.cancel()

        let path = String(decoding: data, as: UTF8.self)
            .split(separator: "\n").last.map(String.init)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        guard process.terminationStatus == 0, path.hasPrefix("/"),
              FileManager.default.isExecutableFile(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Runs `locate()` off the main thread.
    static func detect() async -> URL? {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async { cont.resume(returning: locate()) }
        }
    }

    static func run(query: String, input: String, options: [String], timeout: TimeInterval = 5) async -> Result {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                cont.resume(returning: runSync(query: query, input: input, options: options, timeout: timeout))
            }
        }
    }

    private final class Box: @unchecked Sendable {
        var out = Data()
        var err = Data()
        var timedOut = false
    }

    private static let maxChars = 2_000_000

    static func runSync(query: String, input: String, options: [String], timeout: TimeInterval) -> Result {
        guard let jq = locate() else {
            return Result(output: "jq was not found.\n\nInstall it with:  brew install jq\n(macOS 15 and later include /usr/bin/jq.)", isError: true)
        }

        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let noInput = input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        var args = ["-M"] + options
        if noInput { args.append("-n") }            // lets queries like `1 + 1` work without JSON
        args.append(trimmedQuery.isEmpty ? "." : query)

        let process = Process()
        process.executableURL = jq
        process.arguments = args

        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        process.standardInput = inPipe
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
        } catch {
            return Result(output: "Could not start jq: \(error.localizedDescription)", isError: true)
        }

        let box = Box()
        let group = DispatchGroup()

        // Feed stdin and drain stdout/stderr concurrently to avoid pipe deadlocks.
        DispatchQueue.global().async {
            let handle = inPipe.fileHandleForWriting
            if !noInput { try? handle.write(contentsOf: Data(input.utf8)) }
            try? handle.close()
        }
        group.enter()
        DispatchQueue.global().async {
            box.out = outPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        group.enter()
        DispatchQueue.global().async {
            box.err = errPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        // Kill runaway queries (e.g. `repeat(.)`).
        let killer = DispatchWorkItem {
            if process.isRunning {
                box.timedOut = true
                process.terminate()
            }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)

        process.waitUntilExit()
        killer.cancel()
        group.wait()

        if box.timedOut {
            return Result(output: "jq was stopped after \(Int(timeout)) seconds (query took too long).", isError: true)
        }

        var out = String(decoding: box.out, as: UTF8.self)
        let err = String(decoding: box.err, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)

        if process.terminationStatus != 0 {
            return Result(output: err.isEmpty ? "jq exited with status \(process.terminationStatus)" : err, isError: true)
        }

        if out.count > maxChars {
            out = String(out.prefix(maxChars)) + "\n\n… output truncated …"
        }
        if !err.isEmpty {
            out += (out.hasSuffix("\n") ? "" : "\n") + "\n— stderr —\n" + err
        }
        return Result(output: out, isError: false)
    }
}
