import SwiftUI
import UniformTypeIdentifiers

struct ScenarioView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Binding var scenario: LocationScenario?
    @Binding var report: ScenarioRunReport?

    @State private var showImporter = false
    @State private var isRunning = false
    @State private var runTask: Task<Void, Never>?
    @State private var errorMessage: String?
    @State private var showRunConfirmation = false
    @State private var showStopConfirm = false
    @State private var reportURL: URL?
    @State private var showReportShare = false

    var body: some View {
        NavigationStack {
            List {
                scenarioSection

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                if isRunning {
                    Section {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Running scenario…")
                        }
                    }
                }

                if let scenario, report == nil {
                    Section("Steps") {
                        ForEach(Array(scenario.steps.enumerated()), id: \.offset) { _, step in
                            ScenarioStepRow(step: step, status: nil, message: nil)
                        }
                    }
                }

                if let report {
                    reportSections(report)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Run Scenario")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .disabled(isRunning)
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomStopBar
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .sheet(isPresented: $showReportShare) {
                if let reportURL {
                    ActivityShareSheet(activityItems: [reportURL])
                }
            }
            .confirmationDialog(
                "Run Scenario?",
                isPresented: $showRunConfirmation,
                titleVisibility: .visible
            ) {
                Button("Stop Current Simulation & Run", role: .destructive) {
                    startRun()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Starting a scenario stops the current simulation and restores your real location first.")
            }
            .confirmationDialog(
                "Stop Location Simulation?",
                isPresented: $showStopConfirm,
                titleVisibility: .visible
            ) {
                Button("Stop & Restore Real Location", role: .destructive) {
                    if isRunning {
                        runTask?.cancel()
                    } else {
                        Task { await engine.stopAndRestore() }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Keep GeoPilot open for a few seconds while iOS reacquires your real GPS location.")
            }
            .interactiveDismissDisabled(isRunning)
            .onDisappear {
                if isRunning {
                    runTask?.cancel()
                }
            }
        }
    }

    private var scenarioSection: some View {
        Section {
            if let scenario {
                VStack(alignment: .leading, spacing: 2) {
                    Text(scenario.name)
                        .font(.headline)
                    Text("\(scenario.steps.count) steps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("No scenario loaded. Import a JSON scenario file to replay locations and routes.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button {
                showImporter = true
            } label: {
                Label("Import Scenario", systemImage: "square.and.arrow.down")
            }
            .disabled(isRunning)

            if scenario != nil, !isRunning {
                Button {
                    attemptRun()
                } label: {
                    Label("Run Scenario", systemImage: "play.fill")
                }
            }
        } header: {
            Text("Scenario")
        } footer: {
            Text("Starting a scenario stops the current simulation. Use Stop Scenario to cancel playback and restore your real location.")
        }
    }

    @ViewBuilder
    private func reportSections(_ report: ScenarioRunReport) -> some View {
        Section {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: report.status.systemImage)
                    .foregroundStyle(report.status.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(report.status.title)
                        .font(.headline)
                    if let message = report.message {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            LabeledContent(
                "Started",
                value: report.startedAt.formatted(date: .abbreviated, time: .shortened)
            )
            LabeledContent(
                "Finished",
                value: report.finishedAt.formatted(date: .abbreviated, time: .shortened)
            )
            LabeledContent(
                "Final simulation",
                value: report.finalSimulationActive
                    ? String(localized: "Active")
                    : String(localized: "Inactive")
            )
            if let latitude = report.finalLatitude, let longitude = report.finalLongitude {
                LabeledContent(
                    "Final coordinate",
                    value: String(format: "%.5f, %.5f", latitude, longitude)
                )
            }

            Button {
                exportReport(report)
            } label: {
                Label("Export Report", systemImage: "square.and.arrow.up")
            }
        } header: {
            Text("Run Report")
        }

        Section("Step Results") {
            ForEach(report.steps, id: \.index) { result in
                ScenarioStepRow(
                    step: result.step,
                    status: result.status,
                    message: result.message
                )
            }
        }
    }

    @ViewBuilder
    private var bottomStopBar: some View {
        if isRunning || engine.isSimulationActive {
            VStack(spacing: 0) {
                Divider()
                Button(role: .destructive) {
                    showStopConfirm = true
                } label: {
                    Group {
                        if isRunning {
                            Label("Stop Scenario", systemImage: "stop.circle.fill")
                        } else {
                            Label("Stop & Restore Real Location", systemImage: "stop.circle.fill")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .controlSize(.large)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .background(.bar)
        }
    }

    private var hasActiveSimulation: Bool {
        engine.isSimulationActive || engine.isRouteActive || engine.isJoystickPresented
    }

    private func attemptRun() {
        guard scenario != nil, !isRunning else { return }
        if hasActiveSimulation {
            showRunConfirmation = true
        } else {
            startRun()
        }
    }

    private func startRun() {
        guard let currentScenario = scenario, !isRunning else { return }
        errorMessage = nil
        report = nil
        isRunning = true

        let driver = LocationEngineScenarioDriver(engine: engine)
        let executor = ScenarioExecutor(driver: driver)
        runTask = Task { @MainActor in
            let result = await executor.run(currentScenario)
            report = result
            isRunning = false
            runTask = nil
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            errorMessage = error.localizedDescription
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
                let decoded = try ScenarioCodec.decode(data)
                scenario = decoded
                report = nil
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func exportReport(_ report: ScenarioRunReport) {
        do {
            reportURL = try ScenarioReportCodec.writeTemporaryFile(report)
            showReportShare = true
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ScenarioStepRow: View {
    let step: ScenarioStep
    let status: ScenarioStepStatus?
    let message: String?

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: status?.systemImage ?? step.systemImage)
                .foregroundStyle(status?.tint ?? .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                ScenarioStepDetails(step: step)

                if let status {
                    Text(status.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let message {
                        Text(message)
                            .font(.caption2)
                            .foregroundStyle(.red)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ScenarioStepDetails: View {
    let step: ScenarioStep

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(titleKey)
                .font(.subheadline.weight(.medium))
            detail
        }
    }

    private var titleKey: LocalizedStringKey {
        switch step {
        case .setLocation:
            return "Set Location"
        case .wait:
            return "Wait"
        case .route:
            return "Run Route"
        case .stopSimulation:
            return "Stop & Restore Real Location"
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch step {
        case .setLocation(let name, let latitude, let longitude):
            Text(locationText(name: name, latitude: latitude, longitude: longitude))
                .font(.caption)
                .foregroundStyle(.secondary)
        case .wait(let seconds):
            Text(verbatim: "\(seconds.formatted(.number.precision(.fractionLength(1)))) s")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        case .route(let name, let mode, _, let points):
            if let routeName = trimmed(name) {
                Text(routeName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            (Text("\(points.count) points") + Text(" · ") + Text(mode.title))
                .font(.caption)
                .foregroundStyle(.secondary)
        case .stopSimulation:
            EmptyView()
        }
    }

    private func locationText(name: String?, latitude: Double, longitude: Double) -> String {
        let coordinate = String(format: "%.5f, %.5f", latitude, longitude)
        guard let name = trimmed(name) else { return coordinate }
        return "\(name) · \(coordinate)"
    }

    private func trimmed(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

private extension ScenarioStep {
    var systemImage: String {
        switch self {
        case .setLocation: return "mappin.and.ellipse"
        case .wait: return "hourglass"
        case .route: return "point.topleft.down.curvedto.point.bottomright.up"
        case .stopSimulation: return "stop.circle"
        }
    }
}

private extension ScenarioRunStatus {
    var title: String {
        switch self {
        case .completed: return String(localized: "Completed")
        case .failed: return String(localized: "Failed")
        case .cancelled: return String(localized: "Cancelled")
        }
    }

    var systemImage: String {
        switch self {
        case .completed: return "checkmark.circle.fill"
        case .failed: return "xmark.octagon.fill"
        case .cancelled: return "stop.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .completed: return .green
        case .failed: return .red
        case .cancelled: return .orange
        }
    }
}

private extension ScenarioStepStatus {
    var title: String {
        switch self {
        case .completed: return String(localized: "Completed")
        case .failed: return String(localized: "Failed")
        case .cancelled: return String(localized: "Cancelled")
        case .skipped: return String(localized: "Skipped")
        }
    }

    var systemImage: String {
        switch self {
        case .completed: return "checkmark.circle.fill"
        case .failed: return "xmark.octagon.fill"
        case .cancelled: return "stop.circle.fill"
        case .skipped: return "minus.circle"
        }
    }

    var tint: Color {
        switch self {
        case .completed: return .green
        case .failed: return .red
        case .cancelled: return .orange
        case .skipped: return .secondary
        }
    }
}
