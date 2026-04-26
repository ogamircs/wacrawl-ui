import SwiftUI

enum SidebarItem: String, Hashable, CaseIterable, Identifiable {
    case status, chats, search, doctor, settings
    var id: String { rawValue }

    var label: String {
        switch self {
        case .status: return "Status"
        case .chats: return "Chats"
        case .search: return "Search"
        case .doctor: return "Doctor"
        case .settings: return "Settings"
        }
    }

    var icon: String {
        switch self {
        case .status: return "chart.bar.doc.horizontal"
        case .chats: return "bubble.left.and.bubble.right"
        case .search: return "magnifyingglass"
        case .doctor: return "stethoscope"
        case .settings: return "gear"
        }
    }
}

struct RootView: View {
    @Environment(AppState.self) private var app
    @State private var selection: SidebarItem? = .status
    @State private var openedChat: Chat? = nil

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                NavigationLink(value: item) {
                    Label(item.label, systemImage: item.icon)
                }
            }
            .navigationTitle("Wacrawl")
            .frame(minWidth: 180)
        } detail: {
            detailView
                .toolbar { toolbarContent }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    statusBar
                }
        }
        .alert("Error", isPresented: .init(
            get: { app.lastError != nil },
            set: { if !$0 { app.clearError() } }
        )) {
            Button("OK") { app.clearError() }
        } message: {
            Text(app.lastError ?? "")
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch selection {
        case .status:
            StatusView()
        case .chats:
            ChatsView(onOpen: { chat in
                openedChat = chat
                selection = .chats
            }, openedChat: $openedChat)
        case .search:
            SearchView(openChat: { jid, name in
                openedChat = Chat(jid: jid, name: name ?? jid, kind: "", messageCount: 0, last: nil, lastRaw: "")
                selection = .chats
            })
        case .doctor:
            DoctorView()
        case .settings:
            SettingsView()
        case .none:
            ContentUnavailableView("Pick a section", systemImage: "sidebar.left")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                Task { await app.runImport() }
            } label: {
                if app.isImporting {
                    ProgressView().controlSize(.small)
                } else {
                    Label("Import", systemImage: "arrow.clockwise")
                }
            }
            .disabled(app.isImporting)
            .help("Snapshot WhatsApp Desktop data into the archive")
        }

    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            if let s = app.lastStatus {
                Image(systemName: "circle.fill")
                    .foregroundStyle(.green)
                    .font(.system(size: 6))
                Text("\(s.messages.formatted()) messages · \(s.chats) chats")
                    .foregroundStyle(.secondary)
            } else {
                Text("—").foregroundStyle(.tertiary)
            }
            Spacer()
            if app.isImporting {
                ProgressView().controlSize(.mini)
                Text("Importing…").foregroundStyle(.secondary)
            } else if let last = app.lastStatus?.lastImportAt {
                Image(systemName: "clock").foregroundStyle(.tertiary)
                Text("Imported \(last, format: .relative(presentation: .named))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(Divider(), alignment: .top)
    }
}
