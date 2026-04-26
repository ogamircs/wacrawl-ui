import Foundation

actor WacrawlClient {
    struct Config: Equatable {
        var binaryPath: String
        var dbPath: String?
        var sourcePath: String?
    }

    private var config: Config

    init(config: Config) {
        self.config = config
    }

    func updateConfig(_ new: Config) {
        self.config = new
    }

    // MARK: - Public commands

    func status() async throws -> Status {
        let data = try await runJSON(["status"])
        return try Self.decoder.decode(Status.self, from: data)
    }

    func chats(limit: Int = 200) async throws -> [Chat] {
        // JSON path bombs on year-11001 status row (v0.1.1). Parse text instead.
        let res = try await run(["chats", "--limit", String(limit)], json: false)
        guard let str = String(data: res.stdout, encoding: .utf8) else {
            throw WacrawlError.decode("non-utf8 chats output")
        }
        return Self.parseChatsTable(str)
    }

    func messages(chat: String? = nil, fromMe: Bool = false, limit: Int = 200) async throws -> [Message] {
        var args = ["messages", "--limit", String(limit)]
        if let chat, !chat.isEmpty { args.append(contentsOf: ["--chat", chat]) }
        if fromMe { args.append("--from-me") }
        let data = try await runJSON(args)
        return try Self.decodeMessages(data)
    }

    func search(query: String, fromMe: Bool = false, limit: Int = 100) async throws -> [Message] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var args = ["search", q, "--limit", String(limit)]
        if fromMe { args.append("--from-me") }
        let data = try await runJSON(args)
        return try Self.decodeMessages(data)
    }

    /// wacrawl emits the literal `null` (not `[]`) when zero messages match.
    private static func decodeMessages(_ data: Data) throws -> [Message] {
        let trimmed = (String(data: data, encoding: .utf8) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "null" || trimmed.isEmpty { return [] }
        return try decoder.decode([Message].self, from: data)
    }

    func doctor() async throws -> DoctorReport {
        let res = try await run(["doctor"], json: false)
        let str = String(data: res.stdout, encoding: .utf8) ?? ""
        return DoctorReport(
            lines: Self.parseKeyValueLines(str),
            raw: str
        )
    }

    func runImport() async throws -> String {
        let res = try await run(["import"], json: false)
        if res.exitCode != 0 {
            throw WacrawlError.nonZeroExit(code: res.exitCode, stderr: res.stderr)
        }
        return String(data: res.stdout, encoding: .utf8) ?? ""
    }

    // MARK: - Internals

    private func runJSON(_ subArgs: [String]) async throws -> Data {
        let res = try await run(subArgs, json: true)
        guard !res.stdout.isEmpty else { throw WacrawlError.empty }
        return res.stdout
    }

    private func run(_ subArgs: [String], json: Bool) async throws -> ProcessRunner.Result {
        let bin = config.binaryPath
        guard FileManager.default.isExecutableFile(atPath: bin) else {
            throw WacrawlError.binaryNotFound(bin)
        }

        var args: [String] = []
        if let db = config.dbPath, !db.isEmpty {
            args.append(contentsOf: ["--db", db])
        }
        if let src = config.sourcePath, !src.isEmpty {
            args.append(contentsOf: ["--source", src])
        }
        if json { args.append("--json") }
        args.append(contentsOf: subArgs)

        let res = try await ProcessRunner.run(binary: bin, args: args)
        if res.exitCode != 0 {
            throw WacrawlError.nonZeroExit(code: res.exitCode, stderr: res.stderr)
        }
        return res
    }

    // MARK: - Parsers

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        let isoFractional = ISO8601DateFormatter()
        isoFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = isoFractional.date(from: s) { return date }
            if let date = iso.date(from: s) { return date }
            // wacrawl can emit out-of-range timestamps; degrade to distantPast.
            return Date.distantPast
        }
        return d
    }()

    /// Parses output of `wacrawl chats`. First line is a header.
    /// Format (v0.1.1, columns separated by 2+ spaces):
    ///   LAST                   KIND        MESSAGES  JID                            NAME
    ///   2026-04-26T03:32:32Z   dm          4770      14379820663@s.whatsapp.net     Samira ❤️🐣🐥
    static func parseChatsTable(_ text: String) -> [Chat] {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        guard lines.count >= 2 else { return [] }

        var chats: [Chat] = []
        for line in lines.dropFirst() {
            // Split on runs of 2+ spaces to keep multi-word names intact.
            let cols = line.components(separatedBy: "  ")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            guard cols.count >= 5 else { continue }

            let lastRaw = cols[0]
            let kind = cols[1]
            let count = Int(cols[2]) ?? 0
            let jid = cols[3]
            let name = cols[4...].joined(separator: " ")

            // Skip the year-11001 WhatsApp status synthetic row.
            if jid == "0@status" { continue }

            chats.append(Chat(
                jid: jid,
                name: name,
                kind: kind,
                messageCount: count,
                last: iso.date(from: lastRaw),
                lastRaw: lastRaw
            ))
        }
        return chats
    }

    /// Parses lines of the form `key=value` (used by `doctor` and text `status`).
    static func parseKeyValueLines(_ text: String) -> [(key: String, value: String)] {
        text.split(separator: "\n").compactMap { line in
            guard let eq = line.firstIndex(of: "=") else { return nil }
            let k = line[..<eq].trimmingCharacters(in: .whitespaces)
            let v = line[line.index(after: eq)...].trimmingCharacters(in: .whitespaces)
            return (String(k), String(v))
        }
    }
}
