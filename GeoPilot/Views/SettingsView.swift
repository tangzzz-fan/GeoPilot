import SwiftUI

struct SettingsView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var bindableEngine = engine
        NavigationStack {
            Form {
                Section("Units & Map") {
                    Picker("Distance & Speed", selection: $bindableEngine.unitSystem) {
                        ForEach(UnitSystem.allCases) { unit in
                            Text(unit.title).tag(unit)
                        }
                    }
                    Toggle("Follow Simulated Location", isOn: $bindableEngine.followSimulatedLocation)
                }

                Section("Location Compatibility") {
                    Picker("Mainland China Correction", selection: $bindableEngine.correctionMode) {
                        ForEach(CoordinateCorrectionMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    Text("Automatic converts GCJ-02 Apple Maps selections in Mainland China to WGS-84 before sending to iOS LocationSimulation, while leaving manually entered coordinates unchanged.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (Build \(build))"
    }
}
