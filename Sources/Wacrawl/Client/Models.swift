import Foundation

struct Status: Codable, Equatable {
    var dbPath: String
    var chats: Int
    var contacts: Int
    var groups: Int
    var participants: Int
    var messages: Int
    var mediaMessages: Int
    var oldestMessage: Date?
    var newestMessage: Date?
    var lastImportAt: Date?
    var lastSource: String

    enum CodingKeys: String, CodingKey {
        case dbPath = "db_path"
        case chats, contacts, groups, participants, messages
        case mediaMessages = "media_messages"
        case oldestMessage = "oldest_message"
        case newestMessage = "newest_message"
        case lastImportAt = "last_import_at"
        case lastSource = "last_source"
    }
}

struct Message: Codable, Identifiable, Hashable {
    var sourcePk: Int
    var chatJid: String
    var chatName: String?
    var messageId: String
    var senderJid: String?
    var senderName: String?
    var timestamp: Date
    var fromMe: Bool
    var text: String?
    var rawType: Int
    var messageType: String?
    var mediaType: String?
    var mediaTitle: String?
    var mediaUrl: String?
    var snippet: String?

    var id: Int { sourcePk }

    enum CodingKeys: String, CodingKey {
        case sourcePk = "source_pk"
        case chatJid = "chat_jid"
        case chatName = "chat_name"
        case messageId = "message_id"
        case senderJid = "sender_jid"
        case senderName = "sender_name"
        case timestamp
        case fromMe = "from_me"
        case text
        case rawType = "raw_type"
        case messageType = "message_type"
        case mediaType = "media_type"
        case mediaTitle = "media_title"
        case mediaUrl = "media_url"
        case snippet
    }
}

struct Chat: Identifiable, Hashable {
    var jid: String
    var name: String
    var kind: String
    var messageCount: Int
    var last: Date?
    var lastRaw: String

    var id: String { jid }
}

struct DoctorReport {
    var lines: [(key: String, value: String)]
    var raw: String
}

enum WacrawlError: LocalizedError {
    case binaryNotFound(String)
    case nonZeroExit(code: Int32, stderr: String)
    case decode(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .binaryNotFound(let p): return "wacrawl binary not found at \(p)"
        case .nonZeroExit(let c, let e): return "wacrawl exited with code \(c): \(e)"
        case .decode(let s): return "Failed to decode wacrawl output: \(s)"
        case .empty: return "No output from wacrawl"
        }
    }
}
