import SwiftUI

struct ConnectionHealthView: View {
    @Environment(LocationEngine.self) private var engine
    @State private var report: ConnectionHealthReport?
    @State private var shareURL: URL?
    @State private var showShareSheet = false
    @State private var exportError: String?

    var body: some View {
        List {
            if let report {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: report.overall.systemImage)
                            .font(.title2)
                            .foregroundStyle(color(for: report.overall))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(report.overall.title)
                                .font(.headline)
                            Text("Checked \(report.generatedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Checks") {
                    ForEach(report.items) { item in
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: item.level.systemImage)
                                .foregroundStyle(color(for: item.level))
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.subheadline.weight(.medium))
                                Text(item.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } else {
                Section {
                    ProgressView()
                }
            }

            Section("Actions") {
                Button {
                    refresh()
                } label: {
                    Label("Run Health Check", systemImage: "arrow.clockwise")
                }

                Button {
                    engine.refreshDiscovery()
                    refresh()
                } label: {
                    Label("Refresh Device Discovery", systemImage: "antenna.radiowaves.left.and.right")
                }

                Button {
                    exportDiagnostics()
                } label: {
                    Label("Export Diagnostics", systemImage: "square.and.arrow.up")
                }
            }

            if let exportError {
                Section {
                    Text(exportError)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            Section("Privacy") {
                Text("The exported report contains app/device information, connection health, and the diagnostics log. Pairing keys, pairing XML, and other pairing secrets are excluded. Logs may still contain location coordinates and device names.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.insetGrouped)
        .onAppear {
            refresh()
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                ActivityShareSheet(activityItems: [shareURL])
            }
        }
    }

    private func refresh() {
        report = engine.makeConnectionHealthReport()
        exportError = nil
    }

    private func exportDiagnostics() {
        do {
            let text = engine.makeDiagnosticsReportText()
            shareURL = try DiagnosticsExporter.writeTemporaryFile(text: text)
            report = engine.makeConnectionHealthReport()
            exportError = nil
            showShareSheet = true
        } catch {
            exportError = String(
                localized: "diagnostics.export.failed",
                defaultValue: "Failed to export diagnostics: \(error.localizedDescription)"
            )
        }
    }

    private func color(for level: ConnectionHealthLevel) -> Color {
        switch level {
        case .ok: return .green
        case .info: return .secondary
        case .warning: return .orange
        case .error: return .red
        }
    }
}
