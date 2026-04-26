import SwiftUI

struct SearchView: View {
    @Environment(AppState.self) private var app
    @State private var query: String = ""
    @State private var fromMe = false
    @State private var limit = 100
    @State private var results: [Message] = []
    @State private var loading = false
    @State private var debounceTask: Task<Void, Never>? = nil
    var openChat: (_ jid: String, _ name: String?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            content
        }
        .navigationTitle("Search")
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Full-text search messages…", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { runNow() }
                    .onChange(of: query) { _, _ in scheduleDebounced() }

                Toggle("From me", isOn: $fromMe).toggleStyle(.switch).controlSize(.small)
                    .onChange(of: fromMe) { _, _ in runNow() }
                Picker("Limit", selection: $limit) {
                    Text("50").tag(50)
                    Text("100").tag(100)
                    Text("250").tag(250)
                    Text("500").tag(500)
                }
                .frame(width: 90)
                .onChange(of: limit) { _, _ in runNow() }

                if loading { ProgressView().controlSize(.small) }
            }
            HStack {
                if !results.isEmpty {
                    Text("\(results.count) result\(results.count == 1 ? "" : "s")")
                        .foregroundStyle(.secondary)
                        .font(.callout)
                }
                Spacer()
                Button {
                    Exporter.exportMessages(results, suggestedName: "search-\(query)")
                } label: { Label("Export results", systemImage: "square.and.arrow.up") }
                    .disabled(results.isEmpty)
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private var content: some View {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView("Type to search",
                systemImage: "magnifyingglass",
                description: Text("Searches the FTS5 index over all archived messages."))
        } else if loading && results.isEmpty {
            ProgressView("Searching…").frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if results.isEmpty {
            ContentUnavailableView("No matches",
                systemImage: "questionmark.text.page",
                description: Text("No messages match \"\(query)\"."))
        } else {
            List(results) { m in
                Button {
                    openChat(m.chatJid, m.chatName)
                } label: {
                    resultRow(m)
                }
                .buttonStyle(.plain)
            }
            .listStyle(.inset)
        }
    }

    private func resultRow(_ m: Message) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "bubble.left.fill").foregroundStyle(.tint).font(.caption)
                Text(m.chatName ?? m.chatJid).font(.callout.weight(.semibold))
                Text("·")
                Text(m.senderName ?? (m.fromMe ? "Me" : "?")).foregroundStyle(.secondary).font(.callout)
                Spacer()
                Text(m.timestamp, format: .dateTime.year().month().day().hour().minute())
                    .foregroundStyle(.secondary).font(.caption.monospacedDigit())
            }
            highlight(m.snippet ?? m.text ?? "")
                .font(.body)
                .lineLimit(3)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    /// Render `[match]` brackets from FTS snippet as bold accent.
    private func highlight(_ s: String) -> Text {
        var out = Text("")
        var current = s[...]
        while let open = current.firstIndex(of: "[") {
            out = out + Text(current[..<open])
            let after = current.index(after: open)
            if let close = current[after...].firstIndex(of: "]") {
                let token = current[after..<close]
                out = out + Text(token).foregroundColor(.accentColor).bold()
                current = current[current.index(after: close)...]
            } else {
                out = out + Text(current[open...])
                current = current[current.endIndex...]
            }
        }
        out = out + Text(current)
        return out
    }

    // MARK: - Search runner

    private func scheduleDebounced() {
        debounceTask?.cancel()
        debounceTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
            await run()
        }
    }

    private func runNow() {
        debounceTask?.cancel()
        Task { await run() }
    }

    private func run() async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { results = []; return }
        loading = true
        defer { loading = false }
        do {
            results = try await app.client.search(query: q, fromMe: fromMe, limit: limit)
        } catch {
            app.reportError(error)
            results = []
        }
    }
}
