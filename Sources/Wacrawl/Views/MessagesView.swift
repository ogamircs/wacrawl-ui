import SwiftUI

struct MessagesView: View {
    @Environment(AppState.self) private var app
    let chat: Chat
    var onClose: () -> Void
    var initialFocusMessageId: String? = nil

    @State private var messages: [Message] = []
    @State private var loading = false
    @State private var fromMe = false
    @State private var limit = 200

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .navigationTitle(chat.name)
        .task(id: refreshKey) { await load() }
    }

    private var refreshKey: String { "\(chat.jid)|\(fromMe)|\(limit)" }

    private var header: some View {
        HStack {
            Button {
                onClose()
            } label: { Label("Back", systemImage: "chevron.left") }
                .buttonStyle(.borderless)

            Text(chat.name).font(.headline).lineLimit(1)
            if !chat.kind.isEmpty {
                Text(chat.kind)
                    .font(.caption)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.tint.opacity(0.15), in: Capsule())
            }
            Spacer()

            Toggle("From me", isOn: $fromMe).toggleStyle(.switch).controlSize(.small)

            Picker("Limit", selection: $limit) {
                Text("100").tag(100)
                Text("200").tag(200)
                Text("500").tag(500)
                Text("1000").tag(1000)
            }
            .frame(width: 90)

            Button {
                Task { await load() }
            } label: { Image(systemName: "arrow.clockwise") }

            Button {
                Exporter.exportMessages(messages, suggestedName: chat.name)
            } label: { Label("Export", systemImage: "square.and.arrow.up") }
                .disabled(messages.isEmpty)
        }
        .padding(12)
    }

    @ViewBuilder
    private var content: some View {
        if loading && messages.isEmpty {
            VStack { ProgressView("Loading messages…") }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if messages.isEmpty {
            ContentUnavailableView("No messages",
                systemImage: "tray",
                description: Text("Try toggling 'From me' or raising the limit."))
        } else {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(messages.reversed()) { m in
                            MessageBubble(message: m).id(m.messageId)
                        }
                    }
                    .padding(12)
                }
                .onAppear {
                    if let id = initialFocusMessageId {
                        reader.scrollTo(id, anchor: .center)
                    }
                }
            }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            messages = try await app.client.messages(
                chat: chat.jid,
                fromMe: fromMe,
                limit: limit
            )
            // Server returns newest-first via the timestamp DESC ordering observed in CLI;
            // reverse not needed here — the LazyVStack above already reverses for display.
        } catch {
            app.reportError(error)
        }
    }
}

struct MessageBubble: View {
    let message: Message

    var body: some View {
        HStack(alignment: .top) {
            if message.fromMe { Spacer(minLength: 60) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(message.senderName ?? message.senderJid ?? (message.fromMe ? "Me" : "?"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(message.fromMe ? .white : .primary)
                    Text(message.timestamp, format: .dateTime.month().day().hour().minute())
                        .font(.caption2)
                        .foregroundStyle(message.fromMe ? .white.opacity(0.85) : .secondary)
                }
                if let t = message.text, !t.isEmpty {
                    Text(t)
                        .textSelection(.enabled)
                        .foregroundStyle(message.fromMe ? .white : .primary)
                }
                if let mt = message.mediaType {
                    HStack(spacing: 4) {
                        Image(systemName: icon(forMedia: mt))
                        Text(mt).font(.caption)
                        if let title = message.mediaTitle {
                            Text("· \(title)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(message.fromMe ? .white.opacity(0.85) : .secondary)
                }
            }
            .padding(10)
            .background(
                message.fromMe
                    ? AnyShapeStyle(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    : AnyShapeStyle(.regularMaterial),
                in: RoundedRectangle(cornerRadius: 10)
            )
            .frame(maxWidth: 540, alignment: message.fromMe ? .trailing : .leading)
            if !message.fromMe { Spacer(minLength: 60) }
        }
    }

    private func icon(forMedia kind: String) -> String {
        switch kind.lowercased() {
        case "image", "photo": return "photo"
        case "video": return "video"
        case "audio": return "waveform"
        case "document", "file": return "doc"
        case "link", "url": return "link"
        default: return "paperclip"
        }
    }
}
