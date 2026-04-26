import Foundation

enum ProcessRunner {
    struct Result {
        var stdout: Data
        var stderr: String
        var exitCode: Int32
    }

    static func run(binary: String, args: [String]) async throws -> Result {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Result, Error>) in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: binary)
            proc.arguments = args

            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            // Inherit a sane PATH; .app launched from Finder has a minimal one.
            var env = ProcessInfo.processInfo.environment
            if env["PATH"] == nil {
                env["PATH"] = "/usr/bin:/bin:/usr/local/bin:/opt/homebrew/bin"
            }
            proc.environment = env

            // Drain both pipes concurrently to avoid backpressure deadlock:
            // a single Pipe buffer is ~64 KB; if the child writes more before
            // we read, it blocks on write and the process never terminates.
            let group = DispatchGroup()
            // Use locks/boxes since the readers run on background queues.
            let outBox = DataBox()
            let errBox = DataBox()

            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                outBox.data = outPipe.fileHandleForReading.readDataToEndOfFile()
                group.leave()
            }
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                errBox.data = errPipe.fileHandleForReading.readDataToEndOfFile()
                group.leave()
            }

            proc.terminationHandler = { p in
                // Resume only after both pipes hit EOF (child closed stdout/stderr).
                group.notify(queue: .global()) {
                    let errStr = String(data: errBox.data, encoding: .utf8) ?? ""
                    cont.resume(returning: Result(
                        stdout: outBox.data,
                        stderr: errStr,
                        exitCode: p.terminationStatus
                    ))
                }
            }

            do {
                try proc.run()
            } catch {
                cont.resume(throwing: error)
            }
        }
    }

    private final class DataBox: @unchecked Sendable {
        var data = Data()
    }
}
