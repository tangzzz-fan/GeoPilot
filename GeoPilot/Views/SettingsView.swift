import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppAppearance.defaultsKey) private var appearanceRaw = AppAppearance.system.rawValue

    @State private var showBackupShare = false
    @State private var backupShareURL: URL?
    @State private var showBackupImporter = false
    @State private var pendingBackup: AppBackup?
    @State private var showRestoreConfirmation = false
    @State private var showBackupAlert = false
    @State private var backupAlertMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Theme", selection: $appearanceRaw) {
                        ForEach(AppAppearance.allCases) { appearance in
                            Text(appearance.title).tag(appearance.rawValue)
                        }
                    }
                } header: {
                    Text("Appearance")
                } footer: {
                    Text("System follows your iPhone's light or dark appearance. The map, controls, and sheets adapt automatically.")
                }

                Section("Units & Map") {
                    Picker(
                        "Distance & Speed",
                        selection: Binding(
                            get: { engine.unitSystem },
                            set: { engine.setUnitSystem($0) }
                        )
                    ) {
                        ForEach(UnitSystem.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }

                    Toggle(
                        "Follow Simulated Location",
                        isOn: Binding(
                            get: { engine.followSimulatedLocation },
                            set: { engine.setFollowSimulatedLocation($0) }
                        )
                    )
                }

                Section("Location Compatibility") {
                    Picker(
                        "Mainland China Correction",
                        selection: Binding(
                            get: { engine.correctionMode },
                            set: { engine.setCorrectionMode($0) }
                        )
                    ) {
                        ForEach(CoordinateCorrectionMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    Text("Automatic converts GCJ-02 Apple Maps selections in Mainland China to WGS-84 before sending to iOS LocationSimulation, while leaving manually entered coordinates unchanged.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button {
                        exportBackup()
                    } label: {
                        Label("Export Backup", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        showBackupImporter = true
                    } label: {
                        Label("Import Backup", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Backup & Restore")
                } footer: {
                    Text("Includes favorites, history, saved routes, units, correction mode, follow setting, and appearance. Pairing keys, pairing XML, tunnel setup, and diagnostics logs are never included.")
                }

                Section("About GeoPilot") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Protocol Core", value: "Rust idevice 0.1.68 (XCFramework)")
                    LabeledContent("Target OS", value: "iOS 27.0+")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showBackupShare) {
                if let backupShareURL {
                    ActivityShareSheet(activityItems: [backupShareURL])
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleBackupImport(result)
            }
            .alert("Backup", isPresented: $showBackupAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(backupAlertMessage)
            }
            .confirmationDialog(
                "Replace Saved Data?",
                isPresented: $showRestoreConfirmation,
                titleVisibility: .visible
            ) {
                Button("Replace", role: .destructive) {
                    applyPendingBackup()
                }
                Button("Cancel", role: .cancel) {
                    pendingBackup = nil
                }
            } message: {
                Text(restoreConfirmationMessage)
            }
        }
    }

    private var restoreConfirmationMessage: String {
        guard let pendingBackup else { return "" }
        return String(
            localized: "backup.restore.confirmation",
            defaultValue: "This replaces favorites (\(pendingBackup.favorites.count)), history (\(pendingBackup.history.count)), saved routes (\(pendingBackup.savedRoutes.count)), and settings. Pairing and tunnel setup are unchanged."
        )
    }

    private func exportBackup() {
        do {
            let backup = engine.makeAppBackup()
            backupShareURL = try AppBackupCodec.writeTemporaryFile(backup)
            showBackupShare = true
        } catch {
            showBackupError(
                String(
                    localized: "backup.error.export",
                    defaultValue: "Failed to export backup: \(error.localizedDescription)"
                )
            )
        }
    }

    private func handleBackupImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            showBackupError(
                String(
                    localized: "backup.error.import",
                    defaultValue: "Failed to import backup: \(error.localizedDescription)"
                )
            )
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                pendingBackup = try AppBackupCodec.decode(data)
                showRestoreConfirmation = true
            } catch {
                showBackupError(error.localizedDescription)
            }
        }
    }

    private func applyPendingBackup() {
        guard let pendingBackup else { return }
        do {
            try engine.restoreAppBackup(pendingBackup)
            appearanceRaw = pendingBackup.settings.appearance.rawValue
            self.pendingBackup = nil
            showBackupAlert = true
            backupAlertMessage = String(
                localized: "backup.restore.success",
                defaultValue: "Restored \(pendingBackup.favorites.count) favorite(s), \(pendingBackup.history.count) history item(s), and \(pendingBackup.savedRoutes.count) saved route(s)."
            )
        } catch {
            self.pendingBackup = nil
            showBackupError(error.localizedDescription)
        }
    }

    private func showBackupError(_ message: String) {
        backupAlertMessage = message
        showBackupAlert = true
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (Build \(build))"
    }
}
