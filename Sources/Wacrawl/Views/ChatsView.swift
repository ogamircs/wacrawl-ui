import SwiftUI

struct ChatsView: View {
    @Environment(AppState.self) private var app
    @State private var chats: [Chat] = []
    @State private var loading = false
    @State private var query = ""
    @State private var sort: ChatSort = .recency
    @State private var kindFilter: KindFilter = .all
    var onOpen: (Chat) -> Void
    @Binding var openedChat: Chat?

    enum ChatSort: String, CaseIterable, Identifiable {
        case recency, count, name
        var id: String { rawValue }
        var label: String {
            switch self {
            case .recency: return "Most recent"
            case .count: return "Most messages"
            case .name: return "Name"
            }
        }
    }

    enum KindFilter: String, CaseIterable, Identifiable {
        case all, dm, group, newsletter
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: return "All"
            case .dm: return "DMs"
            case .group: return "Groups"
            case .newsletter: return "Newsletters"
            }
        }
        var icon: String {
            switch self {
            case .all: return "tray.full"
            case .dm: return "person"
            case .group: return "person.3"
            case .newsletter: return "newspaper"
            }
        }
        func matches(_ chat: Chat) -> Bool {
            switch self {
            case .all: return true
            case .dm: return chat.kind.lowercased() == "dm"
            case .group: return chat.kind.lowercased() == "group"
            case .newsletter: return chat.kind.lowercased() == "newsletter"
            }
        }
    }

    var body: some View {
        Group {
            if let chat = openedChat {
                MessagesView(chat: chat, onClose: { openedChat = nil })
            } else {
                listBody
            }
        }
        .navigationTitle(openedChat?.name ?? "Chats")
        .task { await load() }
    }

    private var listBody: some View {
        VStack(spacing: 0) {
            kindTabs
            Divider()
            sortRow
            Divider()
            List {
                ForEach(filtered) { chat in
                    Button { onOpen(chat) } label: { row(chat) }
                        .buttonStyle(.plain)
                }
            }
            .listStyle(.inset)
            .searchable(text: $query, placement: .toolbar, prompt: "Filter chats")
        }
    }

    private var kindTabs: some View {
        HStack(spacing: 8) {
            ForEach(KindFilter.allCases) { kind in
                kindTab(kind)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func kindTab(_ kind: KindFilter) -> some View {
        let selected = kindFilter == kind
        let count = kind == .all ? chats.count : chats.filter { kind.matches($0) }.count
        return Button {
            kindFilter = kind
        } label: {
            HStack(spacing: 6) {
                Image(systemName: kind.icon)
                    .font(.system(size: 12, weight: .medium))
                Text(kind.label)
                    .font(.callout.weight(selected ? .semibold : .regular))
                if count > 0 {
                    Text("\(count)")
                        .font(.caption.monospacedDigit())
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(
                            (selected ? Color.white.opacity(0.25) : Color.secondary.opacity(0.18)),
                            in: Capsule()
                        )
                }
            }
            .foregroundStyle(selected ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(
                selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.thinMaterial),
                in: Capsule()
            )
            .overlay(
                Capsule().stroke(selected ? Color.clear : Color.secondary.opacity(0.2), lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var sortRow: some View {
        HStack(spacing: 8) {
            Text("Sort").foregroundStyle(.secondary).font(.callout)
            Picker("Sort", selection: $sort) {
                ForEach(ChatSort.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 320)
            Spacer()
            if loading {
                ProgressView().controlSize(.small)
            }
            Button {
                Task { await load() }
            } label: { Image(systemName: "arrow.clockwise") }
                .help("Reload chat list")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func row(_ chat: Chat) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: icon(for: chat.kind))
                .frame(width: 18)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(chat.name).font(.body.weight(.semibold))
                Text("\(chat.kind) · \(chat.messageCount) messages")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if let d = chat.last {
                    Text(d, format: .dateTime.month().day().year())
                        .font(.caption).foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func icon(for kind: String) -> String {
        switch kind.lowercased() {
        case "dm": return "person"
        case "group": return "person.3"
        case "newsletter": return "newspaper"
        default: return "bubble.left"
        }
    }

    private var filtered: [Chat] {
        let kindFiltered = chats.filter { kindFilter.matches($0) }
        let sorted: [Chat]
        switch sort {
        case .recency:
            sorted = kindFiltered.sorted { ($0.last ?? .distantPast) > ($1.last ?? .distantPast) }
        case .count:
            sorted = kindFiltered.sorted { $0.messageCount > $1.messageCount }
        case .name:
            sorted = kindFiltered.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        guard !query.isEmpty else { return sorted }
        return sorted.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            chats = try await app.client.chats(limit: 500)
        } catch {
            app.reportError(error)
        }
    }
}
