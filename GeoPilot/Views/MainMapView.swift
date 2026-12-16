import CoreLocation
import MapKit
import SwiftUI
import UniformTypeIdentifiers

struct MainMapView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.scenePhase) private var scenePhase

    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var searchText = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearching = false

    @State private var showPairingSheet = false
    @State private var showSavedPlaces = false
    @State private var showSettings = false
    @State private var showStopConfirm = false
    @State private var showGPXImporter = false
    @State private var gpxExportURL: URL?
    @State private var showGPXExportShare = false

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
        .sheet(isPresented: $showPairingSheet) {
            PairingSetupView()
                .environment(engine)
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
        .sheet(isPresented: $showGPXExportShare) {
            if let gpxExportURL {
                ActivityShareSheet(activityItems: [gpxExportURL])
            }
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
                withAnimation(.easeInOut(duration: 0.2)) {
                    cameraPosition = .region(
                        MKCoordinateRegion(
                            center: coord,
                            latitudinalMeters: 600,
                            longitudinalMeters: 600
                        )
                    )
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await engine.handleAppBecameActive() }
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
                        .stroke(.blue, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .onTapGesture { screenPoint in
                if let coord = proxy.convert(screenPoint, from: .local) {
                    let place = SavedPlace(
                        name: "Dropped Pin",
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
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .glassEffect(
                        .regular.interactive(),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )

                    Button {
                        showPairingSheet = true
                    } label: {
                        Image(systemName: statusIconName)
                            .font(.headline)
                            .foregroundStyle(statusColor)
                            .frame(width: 42, height: 42)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                }
            }

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        showPairingSheet = true
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(statusColor)
                                .frame(width: 8, height: 8)
                            Text(engine.sessionStatus.shortLabel)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Capsule())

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
                    .accessibilityLabel("Joystick")

                    Button {
                        showSavedPlaces = true
                    } label: {
                        Image(systemName: "heart.fill")
                            .font(.subheadline)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("Saved Places")

                    Menu {
                        Button {
                            showGPXImporter = true
                        } label: {
                            Label("Import GPX Route", systemImage: "square.and.arrow.down")
                        }

                        Button {
                            exportCurrentGPX()
                        } label: {
                            Label("Export Current Route", systemImage: "square.and.arrow.up")
                        }
                        .disabled(engine.previewedRouteCoordinates.count < 2)
                    } label: {
                        Image(systemName: "map")
                            .font(.subheadline)
                            .frame(width: 36, height: 36)
                    }
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("GPX route import and export")

                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.subheadline)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("Settings")
                }
            }
        }
    }

    private var statusIconName: String {
        if engine.isSimulationActive {
            return "location.fill"
        } else if engine.pairingIdentity?.isPaired == true {
            return "checkmark.shield.fill"
        } else {
            return "antenna.radiowaves.left.and.right.slash"
        }
    }

    private var statusColor: Color {
        if engine.isSimulationActive {
            return .green
        } else if engine.pairingIdentity?.isPaired == true {
            return .blue
        } else {
            return .orange
        }
    }

    private var searchResultsList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(searchResults, id: \.self) { item in
                    Button {
                        let coord = item.placemark.coordinate
                        let place = SavedPlace(
                            name: item.name ?? "Selected Place",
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
                            Text(item.name ?? "Place")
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

    // MARK: - Bottom Overlay
    @ViewBuilder
    private var bottomOverlay: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(spacing: 10) {
                if engine.isJoystickPresented {
                    JoystickOverlayView()
                        .environment(engine)
                } else if !engine.previewedRouteCoordinates.isEmpty {
                    routeControlCard
                } else if let place = engine.selectedPlace {
                    selectedPlaceCard(place)
                }

                if engine.isSimulationActive {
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
                }
                Button {
                    engine.selectedPlace = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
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
                        engine.previewedRouteCoordinates = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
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

    // MARK: - Search & Helpers
    private func selectPlace(_ place: SavedPlace, recenter: Bool) {
        engine.selectedPlace = place
        if recenter {
            withAnimation {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: place.coordinate,
                        latitudinalMeters: 1500,
                        longitudinalMeters: 1500
                    )
                )
            }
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
                name: "Coordinates",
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
            engine.lastError = "Search failed: \(error.localizedDescription)"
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
        withAnimation {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: center,
                    span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
                )
            )
        }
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
