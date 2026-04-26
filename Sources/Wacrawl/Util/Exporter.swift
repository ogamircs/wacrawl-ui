import Foundation
import AppKit
import UniformTypeIdentifiers

enum Exporter {
    static func exportMessages(_ messages: [Message], suggestedName: String) {
        guard !messages.isEmpty else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [
            UTType(filenameExtension: "md") ?? .plainText,
            .plainText
        ]
        panel.nameFieldStringValue = sanitize(suggestedName) + ".md"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        let isMarkdown = url.pathExtension.lowercased() == "md"
        let body = isMarkdown ? renderMarkdown(messages) : renderPlain(messages)
        do {
            try body.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private static func renderMarkdown(_ messages: [Message]) -> String {
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime]
        var out = ""
        if let first = messages.first {
            out += "# \(first.chatName ?? first.chatJid)\n\n"
        }
        for m in messages {
            let sender = m.senderName ?? (m.fromMe ? "Me" : "Unknown")
            let ts = fmt.string(from: m.timestamp)
            out += "### \(sender) — \(ts)\n\n"
            if let text = m.text, !text.isEmpty {
                out += text + "\n\n"
            }
            if let mt = m.mediaType {
                out += "_[\(mt)\(m.mediaTitle.map { " · \($0)" } ?? "")]_\n\n"
            }
        }
        return out
    }

    private static func renderPlain(_ messages: [Message]) -> String {
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime]
        return messages.map { m in
            let sender = m.senderName ?? (m.fromMe ? "Me" : "Unknown")
            let ts = fmt.string(from: m.timestamp)
            let body = m.text ?? "[\(m.mediaType ?? "media")]"
            return "[\(ts)] \(sender): \(body)"
        }.joined(separator: "\n")
    }

    private static func sanitize(_ name: String) -> String {
        let invalid: Set<Character> = ["/", "\\", ":", "?", "*", "\"", "<", ">", "|"]
        let s = String(name.map { invalid.contains($0) ? "_" : $0 })
            .trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? "wacrawl-export" : s
    }
}
