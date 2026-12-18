import CoreLocation
import Combine
import MapKit
import SwiftUI
import UniformTypeIdentifiers

struct MainMapView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("geopilot.onboarding.completed.v1") private var onboardingCompleted = false

    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var searchText = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearching = false

    @State private var showDeviceSheet = false
    @State private var showOnboarding = false
    @State private var pendingOpenDevice = false
    @State private var suppressOnboardingForIntent = false
    @State private var showSavedPlaces = false
    @State private var showSettings = false
    @State private var showStopConfirm = false
    @State private var showGPXImporter = false
    @State private var gpxExportURL: URL?
    @State private var showGPXExportShare = false
    @State private var showRouteLibrary = false
    @State private var showScenarioSheet = false
    @State private var loadedScenario: LocationScenario?
    @State private var scenarioRunReport: ScenarioRunReport?
    @State private var isDrawingRoute = false
    @State private var routeDraftCoordinates: [CLLocationCoordinate2D] = []
    @State private var routeDraftName = ""
    @State private var routeDraftMode: MovementMode = .walking
    @State private var routeDraftError: String?

    var body: some View {
        ZStack(alignment: .top) {
            mapLayer

            VStack(spacing: 10) {
                topBar
                if !searchResults.isEmpty {
                    searchResultsList
                }
                if let err = engine.lastError {
                    errorBanner(err)
                }
                Spacer()
                bottomOverlay
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .sheet(isPresented: $showDeviceSheet) {
            DeviceView()
                .environment(engine)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showSavedPlaces) {
            SavedPlacesView { place in
                selectPlace(place, recenter: true)
            }
            .environment(engine)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environment(engine)
        }
        .sheet(isPresented: $showRouteLibrary) {
            RouteLibraryView()
                .environment(engine)
        }
        .sheet(isPresented: $showScenarioSheet) {
            ScenarioView(scenario: $loadedScenario, report: $scenarioRunReport)
                .environment(engine)
        }
        .sheet(isPresented: $showGPXExportShare) {
            if let gpxExportURL {
                ActivityShareSheet(activityItems: [gpxExportURL])
            }
        }
        .fullScreenCover(isPresented: $showOnboarding, onDismiss: {
            if pendingOpenDevice {
                pendingOpenDevice = false
                showDeviceSheet = true
            }
        }) {
            OnboardingView(
                onOpenDevice: {
                    onboardingCompleted = true
                    pendingOpenDevice = true
                    showOnboarding = false
                },
                onDismiss: {
                    onboardingCompleted = true
                    showOnboarding = false
                }
            )
        }
        .fileImporter(
            isPresented: $showGPXImporter,
            allowedContentTypes: [.gpx],
            allowsMultipleSelection: false
        ) { result in
            handleGPXImportResult(result)
        }
        .confirmationDialog(
            "Stop Location Simulation?",
            isPresented: $showStopConfirm,
            titleVisibility: .visible
        ) {
            Button("Stop & Restore Real Location", role: .destructive) {
                Task { await engine.stopAndRestore() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Keep GeoPilot open for a few seconds while iOS reacquires your real GPS location.")
        }
        .onChange(of: FollowedCoordinate(engine.activeSimulatedCoordinate)) { _, followed in
            if engine.followSimulatedLocation,
               let latitude = followed.latitude,
               let longitude = followed.longitude {
                let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
                setCameraRegion(
                    MKCoordinateRegion(
                        center: coord,
                        latitudinalMeters: 600,
                        longitudinalMeters: 600
                    )
                )
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await engine.handleAppBecameActive() }
            _ = consumePendingIntentIfNeeded()
        }
        .task {
            let handledAtLaunch = consumePendingIntentIfNeeded()
            if !handledAtLaunch,
               !suppressOnboardingForIntent,
               !onboardingCompleted,
               engine.pairingIdentity?.isPaired != true {
                showOnboarding = true
            }
            try? await Task.sleep(for: .milliseconds(350))
            _ = consumePendingIntentIfNeeded()
        }
        .onOpenURL { url in
            handleIncomingURL(url)
        }
        .onReceive(
            NotificationCenter.default.publisher(for: GeoPilotIntentStore.notification)
                .receive(on: RunLoop.main)
        ) { _ in
            _ = consumePendingIntentIfNeeded()
        }
    }

    // MARK: - Map Layer
    private var mapLayer: some View {
        MapReader { proxy in
            Map(position: $cameraPosition) {
                UserAnnotation()

                if let selected = engine.selectedPlace {
                    Marker(selected.name, coordinate: selected.coordinate)
                        .tint(.blue)
                }

                if let simulated = engine.activeSimulatedCoordinate {
                    Annotation("Simulated", coordinate: simulated) {
                        ZStack {
                            Circle()
                                .fill(Color.green.opacity(0.25))
                                .frame(width: 34, height: 34)
                            Circle()
                                .fill(Color.green)
                                .frame(width: 14, height: 14)
                                .overlay(Circle().stroke(.white, lineWidth: 2.5))
                        }
                    }
                }

                if engine.previewedRouteCoordinates.count >= 2 {
                    MapPolyline(coordinates: engine.previewedRouteCoordinates)
                        .stroke(
                            .blue.opacity(isDrawingRoute ? 0.22 : 1),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                        )
                }

                if isDrawingRoute, routeDraftCoordinates.count >= 2 {
                    MapPolyline(coordinates: routeDraftCoordinates)
                        .stroke(
                            .blue,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [8, 6])
                        )
                }

                if isDrawingRoute {
                    ForEach(Array(routeDraftCoordinates.enumerated()), id: \.offset) { index, coordinate in
                        Annotation("", coordinate: coordinate) {
                            Circle()
                                .fill(Color.accentColor)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                                .shadow(radius: 2)
                                .accessibilityLabel("Route point \(index + 1)")
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .onTapGesture { screenPoint in
                if let coord = proxy.convert(screenPoint, from: .local) {
                    if isDrawingRoute {
                        routeDraftCoordinates.append(coord)
                        routeDraftError = nil
                        return
                    }
                    let place = SavedPlace(
                        name: String(localized: "Dropped Pin"),
                        subtitle: String(format: "%.5f, %.5f", coord.latitude, coord.longitude),
                        latitude: coord.latitude,
                        longitude: coord.longitude,
                        isManualCoordinate: false
                    )
                    selectPlace(place, recenter: false)
                }
            }
            .ignoresSafeArea()
        }
    }

    // MARK: - Top Bar
    private var topBar: some View {
        VStack(spacing: 8) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search place or lat, lon", text: $searchText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .accessibilityLabel("Search place or coordinates")
                            .onSubmit {
                                Task { await performSearch() }
                            }
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                                searchResults = []
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityLabel("Clear search")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
                    .glassEffect(
                        .regular.interactive(),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )

                    Menu {
                        Button {
                            showSavedPlaces = true
                        } label: {
                            Label("Saved Places", systemImage: "heart.fill")
                        }

                        Divider()

                        Button {
                            beginRouteDrawing()
                        } label: {
                            Label("Draw Route", systemImage: "pencil.and.outline")
                        }
                        .disabled(engine.isRouteActive || engine.isJoystickPresented || isDrawingRoute)

                        Button {
                            showRouteLibrary = true
                        } label: {
                            Label("Saved Routes", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                        }
                        .disabled(isDrawingRoute)

                        Button {
                            showGPXImporter = true
                        } label: {
                            Label("Import GPX Route", systemImage: "square.and.arrow.down")
                        }
                        .disabled(engine.isRouteActive || isDrawingRoute)

                        Button {
                            exportCurrentGPX()
                        } label: {
                            Label("Export Current Route", systemImage: "square.and.arrow.up")
                        }
                        .disabled(engine.previewedRouteCoordinates.count < 2 || isDrawingRoute)

                        Divider()

                        Button {
                            showScenarioSheet = true
                        } label: {
                            Label("Run Scenario", systemImage: "play.rectangle")
                        }
                        .disabled(isDrawingRoute)

                        Button {
                            showSettings = true
                        } label: {
                            Label("Settings", systemImage: "gearshape.fill")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.headline)
                            .frame(width: 44, height: 44)
                    }
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("More tools")
                }
            }

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        showDeviceSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(statusColor)
                                .frame(width: 8, height: 8)
                            Text(topStatusLabel)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .flipsForRightToLeftLayoutDirection(true)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityLabel("\(topStatusLabel). Open Device.")

                    Spacer()

                    Button {
                        Task {
                            if engine.isJoystickPresented {
                                engine.isJoystickPresented = false
                            } else {
                                await engine.startJoystickSession()
                            }
                        }
                    } label: {
                        Image(systemName: "gamecontroller.fill")
                            .font(.subheadline)
                            .foregroundStyle(engine.isJoystickPresented ? Color.accentColor : Color.primary)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .accessibilityLabel("Joystick")
                    .disabled(isDrawingRoute)
                }
            }
        }
    }

    private var isRestoring: Bool {
        if case .restoring = engine.sessionStatus { return true }
        return false
    }

    private var isConnecting: Bool {
        if case .connecting = engine.sessionStatus { return true }
        return false
    }

    private var hasActiveError: Bool {
        if engine.lastError != nil { return true }
        if case .error = engine.sessionStatus { return true }
        return false
    }

    private var isManualEndpointConfigured: Bool {
        let host = engine.manualHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let port = UInt16(engine.manualPort.trimmingCharacters(in: .whitespacesAndNewlines))
        return !host.isEmpty && port != nil
    }

    private var isSetupComplete: Bool {
        guard engine.pairingIdentity?.isPaired == true, engine.tunnelManager.isConnected else {
            return false
        }
        return engine.selectedDevice != nil
            || !engine.discoveredDevices.isEmpty
            || isManualEndpointConfigured
    }

    private var topStatusLabel: String {
        if isRestoring {
            return String(localized: "Restoring real location…")
        }
        if engine.isSimulationActive {
            if engine.isJoystickPresented {
                return String(localized: "Simulating · Joystick")
            }
            if engine.isRouteActive {
                return engine.isRoutePaused
                    ? String(localized: "Route paused · simulating")
                    : String(
                        localized: "status.simulating.mode",
                        defaultValue: "Simulating · \(engine.routeMode.title)"
                    )
            }
            return String(localized: "Simulating · Fixed")
        }
        if case .connecting(let message) = engine.sessionStatus {
            return message
        }
        if hasActiveError {
            return String(localized: "Needs attention")
        }
        if isSetupComplete {
            return String(localized: "Ready")
        }
        return String(localized: "Setup needed")
    }

    private var statusColor: Color {
        if isRestoring || isConnecting {
            return .blue
        }
        if engine.isSimulationActive {
            return .green
        }
        if hasActiveError || !isSetupComplete {
            return .orange
        }
        return .blue
    }

    private var searchResultsList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(searchResults, id: \.self) { item in
                    Button {
                        let coord = item.placemark.coordinate
                        let place = SavedPlace(
                            name: item.name ?? String(localized: "Selected Place"),
                            subtitle: item.placemark.title ?? String(format: "%.5f, %.5f", coord.latitude, coord.longitude),
                            latitude: coord.latitude,
                            longitude: coord.longitude,
                            isManualCoordinate: false
                        )
                        searchResults = []
                        searchText = ""
                        selectPlace(place, recenter: true)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name ?? String(localized: "Place"))
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                            if let title = item.placemark.title {
                                Text(title)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                    }
                    Divider()
                }
            }
        }
        .frame(maxHeight: 220)
        // Search results are content, not a Liquid Glass surface.
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private func errorBanner(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
            Text(message)
                .font(.caption)
                .lineLimit(2)
            Spacer()
            Button {
                engine.lastError = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.bold())
            }
        }
        .padding(10)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private var idleDeck: some View {
        if hasActiveError {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Needs attention")
                        .font(.headline)
                }
                Text(engine.lastError ?? "Check connection health before continuing.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    showDeviceSheet = true
                } label: {
                    Label("Open Device", systemImage: "iphone")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else if isSetupComplete {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Ready to simulate")
                        .font(.headline)
                }
                Text("Choose a destination, or open the joystick.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button {
                        Task { await engine.startJoystickSession() }
                    } label: {
                        Label("Joystick", systemImage: "gamecontroller.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        showSavedPlaces = true
                    } label: {
                        Label("Saved Places", systemImage: "heart.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Setup needed")
                        .font(.headline)
                }
                Text("Pair this iPhone, connect the built-in tunnel, and find your device before simulating.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    showDeviceSheet = true
                } label: {
                    Label("Open Device", systemImage: "iphone")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private var restoringDeck: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ProgressView()
                Text("Restoring real location…")
                    .font(.headline)
            }
            Text("Keep GeoPilot open for a few seconds while iOS reacquires your real GPS location.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var routeDrawingDeck: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Draw Route", systemImage: "pencil.and.outline")
                    .font(.headline)
                Spacer()
                Text("\(routeDraftCoordinates.count) points")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Text("\(engine.unitSystem.formatDistance(meters: routeDraftDistanceMeters)) · Tap the map to add points")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("Route name", text: $routeDraftName)
                .textInputAutocapitalization(.words)
                .textFieldStyle(.roundedBorder)

            Picker("Route mode", selection: $routeDraftMode) {
                ForEach(MovementMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            if let routeDraftError {
                Text(routeDraftError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack(spacing: 8) {
                Button {
                    undoLastRouteDraftPoint()
                } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(routeDraftCoordinates.isEmpty)

                Button {
                    routeDraftCoordinates = []
                    routeDraftError = nil
                } label: {
                    Label("Clear", systemImage: "trash")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(routeDraftCoordinates.isEmpty)
            }

            HStack(spacing: 8) {
                Button("Cancel", role: .cancel) {
                    cancelRouteDrawing()
                }
                .buttonStyle(.bordered)

                Button {
                    saveRouteDraft()
                } label: {
                    Label("Save Route", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(routeDraftCoordinates.count < 2)
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Bottom Overlay
    @ViewBuilder
    private var bottomOverlay: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 10) {
                if isRestoring {
                    restoringDeck
                } else if isDrawingRoute {
                    routeDrawingDeck
                } else if engine.isJoystickPresented {
                    JoystickOverlayView()
                        .environment(engine)
                } else if !engine.previewedRouteCoordinates.isEmpty {
                    routeControlCard
                } else if let place = engine.selectedPlace {
                    selectedPlaceCard(place)
                } else if !engine.isSimulationActive, !isConnecting {
                    idleDeck
                }

                if engine.isSimulationActive, !isRestoring {
                    Button(role: .destructive) {
                        showStopConfirm = true
                    } label: {
                        Label("Stop & Restore Real Location", systemImage: "stop.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.red)
                }
            }
        }
    }

    private func selectedPlaceCard(_ place: SavedPlace) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.headline)
                    Text(place.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    engine.toggleFavorite(place)
                } label: {
                    Image(systemName: engine.isFavorite(place) ? "heart.fill" : "heart")
                        .foregroundStyle(engine.isFavorite(place) ? .pink : .secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(engine.isFavorite(place) ? "Remove from favorites" : "Add to favorites")
                Button {
                    engine.selectedPlace = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Clear selected place")
            }

            HStack(spacing: 8) {
                Button {
                    Task { await engine.startOrUpdateFixedLocation(place: place) }
                } label: {
                    Label(
                        engine.isSimulationActive ? "Update Location" : "Start Location",
                        systemImage: "location.fill"
                    )
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)

                Menu {
                    ForEach(MovementMode.allCases) { mode in
                        Button {
                            Task { await engine.previewRoute(to: place, mode: mode) }
                        } label: {
                            Label("Preview \(mode.title)", systemImage: mode.systemImage)
                        }
                    }
                } label: {
                    Label("Route", systemImage: "point.topleft.down.curvedto.point.bottomright.up")
                        .font(.subheadline.weight(.semibold))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 12)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var routeControlCard: some View {
        @Bindable var bindableEngine = engine
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Label(engine.previewedRouteName, systemImage: engine.routeMode.systemImage)
                        .font(.headline)
                        .lineLimit(1)
                    Text("\(engine.routeMode.title) Route")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(engine.unitSystem.formatDistance(meters: engine.routeRemainingDistanceMeters))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                if !engine.isRouteActive {
                    Button {
                        engine.clearRoutePreview()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Close route preview")
                }
            }

            if engine.isRouteActive {
                ProgressView(value: engine.routeProgress)
            }

            HStack {
                Text("Speed: \(engine.unitSystem.formatSpeed(mps: engine.routeSpeedMPS))")
                    .font(.caption.monospacedDigit())
                Slider(
                    value: $bindableEngine.routeSpeedMPS,
                    in: 0.5...engine.routeMode.maxSpeedMPS
                )
            }

            HStack(spacing: 8) {
                if !engine.isRouteActive {
                    Button {
                        Task { await engine.startRouteSimulation() }
                    } label: {
                        Label("Start \(engine.routeMode.title)", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button {
                        engine.toggleRoutePause()
                    } label: {
                        Label(
                            engine.isRoutePaused ? "Resume" : "Pause",
                            systemImage: engine.isRoutePaused ? "play.fill" : "pause.fill"
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Button {
                    Task { await engine.reverseAndRestartRoute() }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Route Drawing
    private var routeDraftDistanceMeters: Double {
        RouteProgressTracker(points: routeDraftCoordinates).totalDistance
    }

    private func beginRouteDrawing() {
        guard !engine.isRouteActive else {
            engine.lastError = String(localized: "Stop the active route before drawing a new one.")
            return
        }
        guard !engine.isJoystickPresented else {
            engine.lastError = String(localized: "Close the joystick before drawing a route.")
            return
        }

        routeDraftCoordinates = []
        routeDraftName = ""
        routeDraftMode = engine.routeMode
        routeDraftError = nil
        searchResults = []
        searchText = ""
        isDrawingRoute = true
    }

    private func undoLastRouteDraftPoint() {
        guard !routeDraftCoordinates.isEmpty else { return }
        routeDraftCoordinates.removeLast()
        routeDraftError = nil
    }

    private func cancelRouteDrawing() {
        isDrawingRoute = false
        routeDraftCoordinates = []
        routeDraftName = ""
        routeDraftError = nil
    }

    private func saveRouteDraft() {
        do {
            let route = try engine.saveRoute(
                points: routeDraftCoordinates,
                name: routeDraftName,
                mode: routeDraftMode,
                speedMPS: routeDraftMode.defaultSpeedMPS
            )
            try engine.loadSavedRoute(route)
            isDrawingRoute = false
            routeDraftCoordinates = []
            routeDraftName = ""
            routeDraftError = nil
        } catch {
            routeDraftError = error.localizedDescription
        }
    }

    // MARK: - Shortcuts & Deep Links
    @discardableResult
    private func consumePendingIntentIfNeeded() -> Bool {
        guard let request = GeoPilotIntentStore.consume() else { return false }
        handleIntentRequest(request)
        return true
    }

    private func handleIncomingURL(_ url: URL) {
        guard let request = GeoPilotURLScheme.parse(url) else { return }
        handleIntentRequest(request)
    }

    private func handleIntentRequest(_ request: GeoPilotIntentRequest) {
        suppressOnboardingForIntent = true
        showOnboarding = false

        switch request {
        case .openDevice:
            showDeviceSheet = true
        case .openSavedRoutes:
            showRouteLibrary = true
        case .setLocation(let latitude, let longitude, let name):
            guard (-90...90).contains(latitude), (-180...180).contains(longitude) else {
                engine.lastError = String(localized: "The shortcut location is outside the valid coordinate range.")
                return
            }
            let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let place = SavedPlace(
                name: trimmedName.isEmpty ? String(localized: "Shortcut Location") : trimmedName,
                subtitle: String(format: "%.5f, %.5f", latitude, longitude),
                latitude: latitude,
                longitude: longitude,
                isManualCoordinate: true
            )
            searchResults = []
            searchText = ""
            selectPlace(place, recenter: true)
        case .stopSimulation:
            if engine.isSimulationActive {
                showStopConfirm = true
            }
        }
    }

    // MARK: - Search & Helpers
    private func selectPlace(_ place: SavedPlace, recenter: Bool) {
        engine.selectedPlace = place
        if recenter {
            setCameraRegion(
                MKCoordinateRegion(
                    center: place.coordinate,
                    latitudinalMeters: 1500,
                    longitudinalMeters: 1500
                )
            )
        }
    }

    private func setCameraRegion(_ region: MKCoordinateRegion, animated: Bool = true) {
        if animated, !reduceMotion {
            withAnimation(.easeInOut(duration: 0.22)) {
                cameraPosition = .region(region)
            }
        } else {
            cameraPosition = .region(region)
        }
    }

    private func performSearch() async {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        // Check direct "lat, lon" input first
        let parts = trimmed.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count == 2, let lat = Double(parts[0]), let lon = Double(parts[1]),
           abs(lat) <= 90, abs(lon) <= 180 {
            let place = SavedPlace(
                name: String(localized: "Coordinates"),
                subtitle: String(format: "%.5f, %.5f", lat, lon),
                latitude: lat,
                longitude: lon,
                isManualCoordinate: true
            )
            searchResults = []
            searchText = ""
            selectPlace(place, recenter: true)
            return
        }

        isSearching = true
        defer { isSearching = false }
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = trimmed
        do {
            let resp = try await MKLocalSearch(request: req).start()
            searchResults = Array(resp.mapItems.prefix(6))
        } catch {
            engine.lastError = String(
                localized: "search.failed",
                defaultValue: "Search failed: \(error.localizedDescription)"
            )
        }
    }

    // MARK: - GPX Import & Export

    private func handleGPXImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            importGPX(from: url)
        case .failure(let error):
            if (error as NSError).code == NSUserCancelledError {
                return
            }
            let message = "GPX import failed: \(error.localizedDescription)"
            engine.lastError = message
            engine.log(message)
        }
    }

    private func importGPX(from url: URL) {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let data = try Data(contentsOf: url)
            let route = try engine.importGPXRoute(
                data: data,
                fallbackName: url.deletingPathExtension().lastPathComponent
            )
            recenter(on: route.points)
        } catch {
            let message = "GPX import failed: \(error.localizedDescription)"
            engine.lastError = message
            engine.log(message)
        }
    }

    private func exportCurrentGPX() {
        guard engine.previewedRouteCoordinates.count >= 2 else { return }
        do {
            let url = try GPXRouteCodec.writeTemporaryFile(
                name: engine.previewedRouteName,
                points: engine.previewedRouteCoordinates
            )
            gpxExportURL = url
            showGPXExportShare = true
            engine.log("Exported GPX route '\(engine.previewedRouteName)'.")
        } catch {
            let message = "GPX export failed: \(error.localizedDescription)"
            engine.lastError = message
            engine.log(message)
        }
    }

    private func recenter(on points: [CLLocationCoordinate2D]) {
        guard let first = points.first else { return }
        var minLatitude = first.latitude
        var maxLatitude = first.latitude
        var minLongitude = first.longitude
        var maxLongitude = first.longitude
        for point in points.dropFirst() {
            minLatitude = min(minLatitude, point.latitude)
            maxLatitude = max(maxLatitude, point.latitude)
            minLongitude = min(minLongitude, point.longitude)
            maxLongitude = max(maxLongitude, point.longitude)
        }

        let center = CLLocationCoordinate2D(
            latitude: (minLatitude + maxLatitude) / 2,
            longitude: (minLongitude + maxLongitude) / 2
        )
        let latitudeDelta = min(180, max((maxLatitude - minLatitude) * 1.3, 0.002))
        let longitudeDelta = min(360, max((maxLongitude - minLongitude) * 1.3, 0.002))
        setCameraRegion(
            MKCoordinateRegion(
                center: center,
                span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
            )
        )
    }
}

/// Equatable snapshot so the map follows both latitude and longitude changes.
private struct FollowedCoordinate: Equatable {
    let latitude: Double?
    let longitude: Double?

    init(_ coordinate: CLLocationCoordinate2D?) {
        latitude = coordinate?.latitude
        longitude = coordinate?.longitude
    }
}
