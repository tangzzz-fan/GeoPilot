import SwiftUI

enum DeviceTab: String, CaseIterable, Identifiable {
    case setup
    case health
    case diagnostics

    var id: String { rawValue }

    var title: String {
        switch self {
        case .setup: return String(localized: "Setup")
        case .health: return String(localized: "Health")
        case .diagnostics: return String(localized: "Diagnostics")
        }
    }
}

struct DeviceView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var tab: DeviceTab

    init(initialTab: DeviceTab = .setup) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Device section", selection: $tab) {
                    ForEach(DeviceTab.allCases) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 6)

                switch tab {
                case .setup:
                    DeviceSetupView()
                case .health:
                    ConnectionHealthView()
                case .diagnostics:
                    DiagnosticsView()
                }
            }
            .navigationTitle("Device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
    }
}
