import SwiftUI

struct DiagnosticsView: View {
    @Environment(LocationEngine.self) private var engine
    @State private var shareURL: URL?
    @State private var showShareSheet = false
    @State private var exportError: String?

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "hand.raised.fill")
                        .foregroundStyle(.blue)
                    Text("The exported report includes app version, device information, health results, and recent logs. It never includes pairing records or keys. Logs may contain coordinates and the device name.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Recent logs · newest first") {
                if engine.diagnosticLog.isEmpty {
                    Text("No events recorded yet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(engine.diagnosticLog.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.caption2.monospaced())
                            .textSelection(.enabled)
                    }
                }
            }

            Section {
                Button {
                    exportDiagnostics()
                } label: {
                    Label("Export Diagnostics", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            } footer: {
                Text("Opens the system share panel. Nothing is sent automatically.")
            }

            if let exportError {
                Section {
                    Text(exportError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
        }
        .listStyle(.insetGrouped)
        .onAppear {
            exportError = nil
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                ActivityShareSheet(activityItems: [shareURL])
            }
        }
    }

    private func exportDiagnostics() {
        do {
            let text = engine.makeDiagnosticsReportText()
            shareURL = try DiagnosticsExporter.writeTemporaryFile(text: text)
            exportError = nil
            showShareSheet = true
        } catch {
            exportError = String(
                localized: "diagnostics.export.failed",
                defaultValue: "Failed to export diagnostics: \(error.localizedDescription)"
            )
        }
    }
}
