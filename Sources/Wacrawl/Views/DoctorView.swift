import SwiftUI

struct DoctorView: View {
    @Environment(AppState.self) private var app
    @State private var report: DoctorReport? = nil
    @State private var loading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "stethoscope")
                        .font(.system(size: 26))
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading) {
                        Text("Doctor").font(.title2.bold())
                        Text("Validates WhatsApp source paths and archive DB.")
                            .foregroundStyle(.secondary).font(.callout)
                    }
                    Spacer()
                    Button {
                        Task { await run() }
                    } label: {
                        if loading {
                            ProgressView().controlSize(.small)
                        } else {
                            Label("Run", systemImage: "play.fill")
                        }
                    }
                    .disabled(loading)
                }

                if let report {
                    if report.lines.isEmpty {
                        Text(report.raw)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(report.lines.enumerated()), id: \.offset) { _, kv in
                                HStack(alignment: .top) {
                                    Text(kv.key)
                                        .font(.callout.weight(.semibold))
                                        .frame(width: 220, alignment: .leading)
                                    Text(kv.value)
                                        .font(.system(.callout, design: .monospaced))
                                        .textSelection(.enabled)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.vertical, 6)
                                .padding(.horizontal, 10)
                                .background(.background.secondary)
                                Divider()
                            }
                        }
                        .background(RoundedRectangle(cornerRadius: 10).stroke(.separator))
                    }
                } else if !loading {
                    ContentUnavailableView("Click Run to start",
                        systemImage: "play.circle",
                        description: Text("Runs `wacrawl doctor` and parses the result."))
                }
            }
            .padding(20)
        }
        .navigationTitle("Doctor")
    }

    private func run() async {
        loading = true
        defer { loading = false }
        do {
            report = try await app.client.doctor()
        } catch {
            app.reportError(error)
        }
    }
}
