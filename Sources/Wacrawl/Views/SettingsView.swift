import SwiftUI
import AppKit

struct SettingsView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        @Bindable var app = app
        return Form {
            Section("Wacrawl binary") {
                HStack {
                    TextField("Path", text: $app.binaryPath)
                        .font(.system(.body, design: .monospaced))
                    Button("Browse…") { pick(currentPath: app.binaryPath) { app.binaryPath = $0 } }
                }
                statusLabel(for: app.binaryPath, kind: .executable)
            }

            Section("Archive DB override") {
                TextField("--db (leave blank for default ~/.wacrawl/wacrawl.db)", text: $app.dbPath)
                    .font(.system(.body, design: .monospaced))
                if !app.dbPath.isEmpty {
                    statusLabel(for: app.dbPath, kind: .file)
                }
            }

            Section("WhatsApp source override") {
                TextField("--source (blank = ~/Library/Group Containers/group.net.whatsapp.WhatsApp.shared)",
                          text: $app.sourcePath)
                    .font(.system(.body, design: .monospaced))
                if !app.sourcePath.isEmpty {
                    statusLabel(for: app.sourcePath, kind: .directory)
                }
            }

            Section {
                HStack {
                    Spacer()
                    Button("Test connection") {
                        Task { await app.refreshStatus() }
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Settings")
    }

    private enum PathKind { case executable, file, directory }

    @ViewBuilder
    private func statusLabel(for path: String, kind: PathKind) -> some View {
        let fm = FileManager.default
        let exists: Bool = {
            switch kind {
            case .executable: return fm.isExecutableFile(atPath: path)
            case .file: return fm.fileExists(atPath: path)
            case .directory:
                var isDir: ObjCBool = false
                return fm.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
            }
        }()
        HStack(spacing: 6) {
            Image(systemName: exists ? "checkmark.circle.fill" : "xmark.octagon.fill")
                .foregroundStyle(exists ? .green : .red)
            Text(exists ? "OK" : "Not found")
                .foregroundStyle(.secondary)
                .font(.caption)
        }
    }

    private func pick(currentPath: String, completion: @escaping (String) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: (currentPath as NSString).deletingLastPathComponent)
        if panel.runModal() == .OK, let url = panel.url {
            completion(url.path)
        }
    }
}
