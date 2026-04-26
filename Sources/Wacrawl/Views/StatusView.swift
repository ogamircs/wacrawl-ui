import SwiftUI

struct StatusView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let s = app.lastStatus {
                    grid(s)
                    pathsCard(s)
                } else {
                    ProgressView("Loading status…")
                        .padding(.top, 40)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task { await app.refreshStatus() }
        .navigationTitle("Status")
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "chart.bar.doc.horizontal")
                .font(.system(size: 28))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Archive Status")
                    .font(.title2.bold())
                Text("Live snapshot of `wacrawl --json status`")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
            Spacer()
            Button {
                Task { await app.refreshStatus() }
            } label: {
                Label("Refresh", systemImage: "arrow.clockwise")
            }
        }
    }

    private func grid(_ s: Status) -> some View {
        let cols = [GridItem(.adaptive(minimum: 160), spacing: 12)]
        return LazyVGrid(columns: cols, spacing: 12) {
            stat("Messages", value: s.messages, icon: "text.bubble")
            stat("Chats", value: s.chats, icon: "bubble.left.and.bubble.right")
            stat("Contacts", value: s.contacts, icon: "person.2")
            stat("Groups", value: s.groups, icon: "person.3")
            stat("Participants", value: s.participants, icon: "person.crop.circle.badge.checkmark")
            stat("Media messages", value: s.mediaMessages, icon: "photo.on.rectangle")
        }
    }

    private func stat(_ label: String, value: Int, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icon).foregroundStyle(.secondary)
                Text(label).foregroundStyle(.secondary).font(.callout)
            }
            Text(value, format: .number)
                .font(.title.bold().monospacedDigit())
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func pathsCard(_ s: Status) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            row("Oldest message", date: s.oldestMessage)
            row("Newest message", date: s.newestMessage)
            row("Last import", date: s.lastImportAt)
            Divider()
            kvRow("DB", s.dbPath, mono: true)
            kvRow("Source", s.lastSource, mono: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func row(_ label: String, date: Date?) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            if let d = date, d != .distantPast {
                Text(d, format: .dateTime.year().month().day().hour().minute())
                    .monospacedDigit()
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
        }
    }

    private func kvRow(_ label: String, _ value: String, mono: Bool = false) -> some View {
        HStack(alignment: .top) {
            Text(label).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
            Text(value)
                .font(mono ? .system(.callout, design: .monospaced) : .callout)
                .textSelection(.enabled)
                .lineLimit(2)
                .truncationMode(.middle)
            Spacer()
        }
    }
}
