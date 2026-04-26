import Foundation
import Observation

@Observable
@MainActor
final class AppState {
    // Persisted via raw UserDefaults (avoid @AppStorage on a non-View Observable).
    private let defaults = UserDefaults.standard
    private static let kBinary = "wacrawl.binaryPath"
    private static let kDb = "wacrawl.dbPath"
    private static let kSource = "wacrawl.sourcePath"

    var binaryPath: String {
        didSet { defaults.set(binaryPath, forKey: Self.kBinary); refreshClient() }
    }
    var dbPath: String {
        didSet { defaults.set(dbPath, forKey: Self.kDb); refreshClient() }
    }
    var sourcePath: String {
        didSet { defaults.set(sourcePath, forKey: Self.kSource); refreshClient() }
    }

    var lastStatus: Status?
    var lastError: String?
    var isImporting = false

    let client: WacrawlClient

    init() {
        let resolvedBinary = AppState.resolveBinaryPath(stored: UserDefaults.standard.string(forKey: Self.kBinary))
        let storedDb = UserDefaults.standard.string(forKey: Self.kDb) ?? ""
        let storedSource = UserDefaults.standard.string(forKey: Self.kSource) ?? ""

        self.binaryPath = resolvedBinary
        self.dbPath = storedDb
        self.sourcePath = storedSource

        // didSet observers don't fire during init, so seed the client with the
        // persisted overrides directly — otherwise commands run against the
        // default db/source until the user re-edits settings.
        self.client = WacrawlClient(config: .init(
            binaryPath: resolvedBinary,
            dbPath: storedDb.isEmpty ? nil : storedDb,
            sourcePath: storedSource.isEmpty ? nil : storedSource
        ))
    }

    private func refreshClient() {
        let cfg = WacrawlClient.Config(
            binaryPath: binaryPath,
            dbPath: dbPath.isEmpty ? nil : dbPath,
            sourcePath: sourcePath.isEmpty ? nil : sourcePath
        )
        Task { await client.updateConfig(cfg) }
    }

    func reportError(_ err: Error) {
        self.lastError = err.localizedDescription
    }

    func clearError() { self.lastError = nil }

    func refreshStatus() async {
        do {
            self.lastStatus = try await client.status()
        } catch {
            reportError(error)
        }
    }

    func runImport() async {
        guard !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        do {
            _ = try await client.runImport()
            await refreshStatus()
        } catch {
            reportError(error)
        }
    }

    // MARK: - Binary resolution

    private static func resolveBinaryPath(stored: String?) -> String {
        if let s = stored, !s.isEmpty, FileManager.default.isExecutableFile(atPath: s) {
            return s
        }
        // Probe known locations + PATH lookup.
        let candidates = [
            "\(NSHomeDirectory())/.local/bin/wacrawl",
            "/opt/homebrew/bin/wacrawl",
            "/usr/local/bin/wacrawl"
        ]
        for c in candidates where FileManager.default.isExecutableFile(atPath: c) {
            return c
        }
        if let viaPath = whichWacrawl() {
            return viaPath
        }
        return candidates[0] // fallback; UI will surface "binary not found"
    }

    private static func whichWacrawl() -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        proc.arguments = ["which", "wacrawl"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return nil
        }
        guard proc.terminationStatus == 0 else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let path = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (path?.isEmpty == false) ? path : nil
    }
}
