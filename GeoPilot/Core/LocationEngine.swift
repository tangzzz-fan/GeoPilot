import CoreLocation
import Foundation
import MapKit
import Observation
import UIKit

@MainActor
@Observable
final class LocationEngine: NSObject, CLLocationManagerDelegate {
    // MARK: - Pairing & Connection
    var pairingIdentity: PairingIdentity?
    var isPairingInProgress = false
    var pairingPinCode: String?
    var pairingStatusMessage: String?
    var pairingListenerPort: UInt16 = 0

    var discoveredDevices: [DiscoveredDevice] = []
    var selectedDevice: DiscoveredDevice?
    var manualHost: String = ""
    var manualPort: String = ""

    var sessionStatus: SessionStatus = .disconnected
    /// Whether at least one simulated location has been successfully sent and not
    /// yet confirmed cleared. Kept separate from `sessionStatus` so an error after a
    /// successful update never hides the Stop & Restore entry.
    private(set) var isSimulationActive = false
    var lastError: String?
    var diagnosticLog: [String] = []

    // MARK: - Map & Selection
    var realUserCoordinate: CLLocationCoordinate2D?
    var selectedPlace: SavedPlace?
    var activeSimulatedCoordinate: CLLocationCoordinate2D?
    var followSimulatedLocation: Bool = true

    // MARK: - Joystick (5Hz)
    var isJoystickPresented: Bool = false
    var joystickMode: MovementMode = .walking
    var joystickCurrentSpeedMPS: Double = 0
    private var joystickVector: CGVector = .zero
    private var joystickTask: Task<Void, Never>?

    // MARK: - Route Simulation (5Hz)
    var routeMode: MovementMode = .walking
    var routeSpeedMPS: Double = MovementMode.walking.defaultSpeedMPS
    var previewedRouteCoordinates: [CLLocationCoordinate2D] = []
    var routeTotalDistanceMeters: Double = 0
    var routeRemainingDistanceMeters: Double = 0
    var routeProgress: Double = 0
    var isRoutePaused: Bool = false
    var isRouteActive: Bool = false
    private var routeTask: Task<Void, Never>?

    // MARK: - Preferences & Saved Places
    var unitSystem: UnitSystem = .metric
    var correctionMode: CoordinateCorrectionMode = .automatic
    var favorites: [SavedPlace] = []
    var history: [SavedPlace] = []

    // MARK: - Built-in Local Loopback VPN Tunnel
    let tunnelManager = LocalTunnelManager()

    // MARK: - Private Services
    private var session: GeoPilotSessionHandle?
    private let pairingHost = BonjourPairingHost()
    private let discovery = BonjourDeviceDiscovery()
    private let clManager = CLLocationManager()

    private let favoritesKey = "geopilot.favorites.v1"
    private let historyKey = "geopilot.history.v1"

    override init() {
        super.init()
        pairingIdentity = KeychainPairingStore.load()
        loadSavedPlaces()

        clManager.delegate = self
        clManager.desiredAccuracy = kCLLocationAccuracyBest
        clManager.requestWhenInUseAuthorization()
        clManager.startUpdatingLocation()

        discovery.onUpdate = { [weak self] devices in
            Task { @MainActor in
                self?.discoveredDevices = devices
                if self?.selectedDevice == nil, let first = devices.first {
                    self?.selectedDevice = first
                }
            }
        }
        discovery.onError = { [weak self] msg in
            Task { @MainActor in
                self?.log("Discovery: \(msg)")
            }
        }
        tunnelManager.onConnected = { [weak self] in
            Task { @MainActor in
                self?.log("Built-in Local Tunnel connected (10.7.0.1)")
                self?.refreshDiscovery()
            }
        }
        discovery.start()
    }

    // MARK: - CLLocationManagerDelegate
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            if !self.isSimulationActive {
                self.realUserCoordinate = loc.coordinate
            }
        }
    }

    // MARK: - Logging
    func log(_ message: String) {
        let ts = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        diagnosticLog.insert("[\(ts)] \(message)", at: 0)
        if diagnosticLog.count > 80 {
            diagnosticLog.removeLast()
        }
    }

    // MARK: - Discovery
    func refreshDiscovery() {
        log("Refreshing _remotepairing._tcp discovery...")
        discovery.start()
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - iOS 27+ Device-Initiated Pairing
    func startPairing() {
        BonjourPairingHost.requestNotificationPermission()
        stopPairing()

        do {
            let generated = try GeoPilotBridge.generatePairingIdentity(hostName: "GeoPilot")
            let pendingIdentity = PairingIdentity(
                hostName: "GeoPilot",
                identifier: generated.identifier,
                altIrkHex: generated.altIrkHex,
                pairingXML: generated.pairingXML,
                pairedDeviceName: nil,
                pairedAt: nil
            )
            isPairingInProgress = true
            pairingPinCode = nil
            pairingStatusMessage = "Advertising GeoPilot over Bonjour. Open Settings -> Privacy & Security -> Developer Mode -> Pair with GeoPilot."

            pairingHost.onPublished = { [weak self] port in
                Task { @MainActor in
                    self?.pairingListenerPort = port
                    self?.log("PairableHost published on port \(port)")
                }
            }
            pairingHost.onPublishError = { [weak self] err in
                Task { @MainActor in
                    self?.pairingStatusMessage = err
                    self?.isPairingInProgress = false
                    self?.log(err)
                }
            }

            try pairingHost.start(
                identity: pendingIdentity,
                txtRecords: generated.txtRecords,
                onPin: { [weak self] pin in
                    Task { @MainActor in
                        self?.pairingPinCode = pin
                        self?.pairingStatusMessage = "Enter this 6-digit code in iOS Settings:"
                        self?.log("Received pairing PIN from iOS")
                    }
                },
                onDone: { [weak self] result in
                    Task { @MainActor in
                        guard let self else { return }
                        self.isPairingInProgress = false
                        switch result {
                        case .success(let (updatedXML, peerName)):
                            var saved = pendingIdentity
                            saved.pairingXML = updatedXML
                            saved.pairedDeviceName = peerName
                            saved.pairedAt = Date()
                            do {
                                try KeychainPairingStore.save(saved)
                                self.pairingIdentity = saved
                                self.pairingPinCode = nil
                                self.pairingStatusMessage = "Paired with \(peerName)!"
                                self.log("Pairing completed with \(peerName)")
                                self.refreshDiscovery()
                            } catch {
                                self.pairingStatusMessage = "Failed to save pairing to Keychain: \(error.localizedDescription)"
                            }
                        case .failure(let error):
                            self.pairingStatusMessage = error.localizedDescription
                            self.log("Pairing failed: \(error.localizedDescription)")
                        }
                    }
                }
            )
        } catch {
            isPairingInProgress = false
            pairingStatusMessage = error.localizedDescription
            log("Failed to start pairing: \(error.localizedDescription)")
        }
    }

    func stopPairing() {
        pairingHost.stop()
        isPairingInProgress = false
        pairingPinCode = nil
    }

    func removePairing() {
        stopPairing()
        disconnectSessionOnly()
        KeychainPairingStore.delete()
        pairingIdentity = nil
        pairingStatusMessage = "Pairing removed."
        log("Pairing removed from Keychain")
    }

    // MARK: - Session Management
    private func ensureConnectedSession() async throws -> GeoPilotSessionHandle {
        if let existing = session, existing.isAlive {
            return existing
        }

        guard let identity = pairingIdentity, identity.isPaired else {
            throw GeoPilotBridgeError.nativeError("This iPhone is not paired yet. Open Pairing Setup first.")
        }

        var tunnelWasStarted = false
        if !tunnelManager.isConnected {
            sessionStatus = .connecting("Starting built-in Local Tunnel...")
            log("Starting built-in Local Tunnel...")
            let connected = await tunnelManager.startTunnel()
            guard connected else {
                throw GeoPilotBridgeError.nativeError(
                    tunnelManager.lastError ?? "The built-in Local Tunnel did not connect."
                )
            }
            tunnelWasStarted = true
            refreshDiscovery()
        }

        let targetHost: String
        let targetPort: UInt16

        if !manualHost.trimmingCharacters(in: .whitespaces).isEmpty,
           let port = UInt16(manualPort.trimmingCharacters(in: .whitespaces)) {
            targetHost = manualHost.trimmingCharacters(in: .whitespaces)
            targetPort = port
        } else {
            var device = selectedDevice ?? discoveredDevices.first
            if device == nil {
                if !tunnelWasStarted {
                    refreshDiscovery()
                }
                device = await waitForDiscoveredDevice()
            }
            guard let device else {
                throw GeoPilotBridgeError.nativeError(
                    "No _remotepairing._tcp service found. Make sure the built-in Local Tunnel is connected and try Refresh Discovery."
                )
            }
            // When our built-in loopback tunnel (10.7.0.1/24) is active, connect to the
            // virtual peer 10.7.0.2 so packets flow through PacketTunnelProvider and iOS
            // remoted sees a remote peer instead of rejecting same-IP loopback connections.
            targetHost = tunnelManager.isConnected ? "10.7.0.2" : device.host
            targetPort = device.port
            log("Resolved \(device.serviceName) (\(device.host):\(device.port)) -> connecting via \(targetHost):\(targetPort)")
        }

        sessionStatus = .connecting("Connecting to \(targetHost):\(targetPort)...")
        log("Connecting session to \(targetHost):\(targetPort)")

        let handle = try await GeoPilotSessionHandle.connect(
            host: targetHost,
            port: targetPort,
            pairingXML: identity.pairingXML,
            sendingHost: identity.hostName
        )
        self.session = handle
        log("Connected DVT LocationSimulation session")
        return handle
    }

    private func waitForDiscoveredDevice(timeout: TimeInterval = 4) async -> DiscoveredDevice? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let device = selectedDevice ?? discoveredDevices.first {
                return device
            }
            do {
                try await Task.sleep(for: .milliseconds(150))
            } catch {
                break
            }
        }
        return selectedDevice ?? discoveredDevices.first
    }

    private func sendCoordinate(_ coord: CLLocationCoordinate2D, isManualCoordinate: Bool) async throws {
        let handle = try await ensureConnectedSession()
        let adjusted = CoordinateTransform.prepareForSimulation(
            coord,
            mode: correctionMode,
            isManualCoordinate: isManualCoordinate
        )
        try await handle.setLocation(latitude: adjusted.latitude, longitude: adjusted.longitude)
        isSimulationActive = true
        activeSimulatedCoordinate = coord
    }

    // MARK: - Fixed Location
    func startOrUpdateFixedLocation(place: SavedPlace) async {
        stopMovementLoops()
        lastError = nil
        do {
            try await sendCoordinate(place.coordinate, isManualCoordinate: place.isManualCoordinate)
            sessionStatus = .connectedFixed(place.coordinate)
            recordHistory(place)
            log("Fixed location set: \(String(format: "%.5f, %.5f", place.latitude, place.longitude))")
        } catch {
            lastError = error.localizedDescription
            sessionStatus = .error(error.localizedDescription)
            log("Fixed location error: \(error.localizedDescription)")
        }
    }

    // MARK: - Stop & Restore
    func stopAndRestore() async {
        stopMovementLoops()
        isJoystickPresented = false
        sessionStatus = .restoring
        lastError = nil

        if let handle = session {
            do {
                try await handle.clearLocation()
                log("Sent stopLocationSimulation")
                isSimulationActive = false
                handle.disconnect()
                session = nil
            } catch {
                if !handle.isAlive {
                    let message = "The location session ended before GeoPilot could confirm restoring your real location. Check your position in Maps before relying on location."
                    handle.disconnect()
                    session = nil
                    isSimulationActive = false
                    activeSimulatedCoordinate = nil
                    previewedRouteCoordinates = []
                    sessionStatus = .disconnected
                    lastError = message
                    log("Clear location failed on a dead session; session disconnected: \(error.localizedDescription)")
                    return
                }
                let message = "Failed to restore the real location: \(error.localizedDescription)"
                lastError = message
                sessionStatus = .error(message)
                log("Clear location failed; keeping the session for retry: \(error.localizedDescription)")
                return
            }
        } else {
            isSimulationActive = false
        }

        activeSimulatedCoordinate = nil
        previewedRouteCoordinates = []
        sessionStatus = .disconnected
        clManager.startUpdatingLocation()
    }

    private func disconnectSessionOnly() {
        stopMovementLoops()
        session?.disconnect()
        session = nil
        isSimulationActive = false
        activeSimulatedCoordinate = nil
        sessionStatus = .disconnected
    }

    private func stopMovementLoops() {
        joystickTask?.cancel()
        joystickTask = nil
        joystickVector = .zero
        joystickCurrentSpeedMPS = 0

        routeTask?.cancel()
        routeTask = nil
        isRouteActive = false
        isRoutePaused = false
    }

    // MARK: - 5Hz Virtual Joystick
    func startJoystickSession() async {
        stopMovementLoops()
        let startCoord = activeSimulatedCoordinate
            ?? selectedPlace?.coordinate
            ?? realUserCoordinate
            ?? CLLocationCoordinate2D(latitude: 37.3349, longitude: -122.0090)

        do {
            try await sendCoordinate(startCoord, isManualCoordinate: false)
            sessionStatus = .connectedJoystick(startCoord)
            isJoystickPresented = true
            followSimulatedLocation = true
            startJoystickLoop()
        } catch {
            lastError = error.localizedDescription
            sessionStatus = .error(error.localizedDescription)
        }
    }

    func updateJoystickVector(_ vector: CGVector) {
        joystickVector = vector
        let magnitude = min(1.0, hypot(vector.dx, vector.dy))
        joystickCurrentSpeedMPS = magnitude * joystickMode.maxSpeedMPS
    }

    private func startJoystickLoop() {
        joystickTask?.cancel()
        joystickTask = Task { [weak self] in
            let dt = 0.2 // 5 Hz
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard let self, !Task.isCancelled else { break }
                let vec = self.joystickVector
                let magnitude = min(1.0, hypot(vec.dx, vec.dy))
                guard magnitude > 0.05, let current = self.activeSimulatedCoordinate else {
                    continue
                }
                let speed = magnitude * self.joystickMode.maxSpeedMPS
                let distanceMeters = speed * dt
                // Map UI drag: +dx = East, -dy = North (screen Y points down)
                let bearingRad = atan2(vec.dx, -vec.dy)
                let nextCoord = Self.offsetCoordinate(current, distanceMeters: distanceMeters, bearingRad: bearingRad)
                do {
                    try await self.sendCoordinate(nextCoord, isManualCoordinate: false)
                    self.sessionStatus = .connectedJoystick(nextCoord)
                } catch {
                    self.lastError = error.localizedDescription
                    self.log("Joystick write error: \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Route Preview & 5Hz Simulation
    func previewRoute(to destination: SavedPlace, mode: MovementMode) async {
        let origin = activeSimulatedCoordinate
            ?? realUserCoordinate
            ?? CLLocationCoordinate2D(latitude: 37.3349, longitude: -122.0090)

        routeMode = mode
        routeSpeedMPS = mode.defaultSpeedMPS

        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.coordinate))
        request.transportType = mode.mkTransportType

        do {
            let directions = MKDirections(request: request)
            let response = try await directions.calculate()
            if let route = response.routes.first {
                let coords = Self.extractCoordinates(from: route.polyline)
                previewedRouteCoordinates = coords
                routeTotalDistanceMeters = route.distance
                routeRemainingDistanceMeters = route.distance
                routeProgress = 0
                log("Calculated \(mode.title) route: \(unitSystem.formatDistance(meters: route.distance))")
            } else {
                fallbackStraightLineRoute(from: origin, to: destination.coordinate)
            }
        } catch {
            log("Apple Maps directions unavailable (\(error.localizedDescription)); using direct line.")
            fallbackStraightLineRoute(from: origin, to: destination.coordinate)
        }
    }

    private func fallbackStraightLineRoute(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) {
        previewedRouteCoordinates = [start, end]
        let dist = CLLocation(latitude: start.latitude, longitude: start.longitude)
            .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
        routeTotalDistanceMeters = dist
        routeRemainingDistanceMeters = dist
        routeProgress = 0
    }

    func startRouteSimulation() async {
        guard previewedRouteCoordinates.count >= 2 else { return }
        stopMovementLoops()
        isJoystickPresented = false
        lastError = nil

        let points = previewedRouteCoordinates
        do {
            try await sendCoordinate(points[0], isManualCoordinate: false)
        } catch {
            lastError = error.localizedDescription
            sessionStatus = .error(error.localizedDescription)
            return
        }

        isRouteActive = true
        isRoutePaused = false
        followSimulatedLocation = true
        sessionStatus = .connectedRoute(points[0], routeMode, isPaused: false)

        routeTask = Task { [weak self] in
            guard let self else { return }
            let dt = 0.2 // 5 Hz
            var segmentIndex = 0
            var segmentOffsetMeters = 0.0
            var traveledMeters = 0.0
            let totalMeters = max(1.0, Self.polylineLength(points))
            self.routeTotalDistanceMeters = totalMeters

            while !Task.isCancelled && segmentIndex < points.count - 1 {
                try? await Task.sleep(for: .milliseconds(200))
                if Task.isCancelled { break }
                if self.isRoutePaused { continue }

                var stepMeters = self.routeSpeedMPS * dt
                while stepMeters > 0 && segmentIndex < points.count - 1 {
                    let a = points[segmentIndex]
                    let b = points[segmentIndex + 1]
                    let segLen = CLLocation(latitude: a.latitude, longitude: a.longitude)
                        .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
                    if segLen < 0.01 {
                        segmentIndex += 1
                        segmentOffsetMeters = 0
                        continue
                    }
                    let remainingInSeg = segLen - segmentOffsetMeters
                    if stepMeters >= remainingInSeg {
                        stepMeters -= remainingInSeg
                        traveledMeters += remainingInSeg
                        segmentIndex += 1
                        segmentOffsetMeters = 0
                    } else {
                        segmentOffsetMeters += stepMeters
                        traveledMeters += stepMeters
                        stepMeters = 0
                    }
                }

                let currentCoord: CLLocationCoordinate2D
                if segmentIndex >= points.count - 1 {
                    currentCoord = points.last!
                } else {
                    let a = points[segmentIndex]
                    let b = points[segmentIndex + 1]
                    let segLen = max(0.01, CLLocation(latitude: a.latitude, longitude: a.longitude)
                        .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)))
                    let t = min(1.0, segmentOffsetMeters / segLen)
                    currentCoord = CLLocationCoordinate2D(
                        latitude: a.latitude + (b.latitude - a.latitude) * t,
                        longitude: a.longitude + (b.longitude - a.longitude) * t
                    )
                }

                self.routeProgress = min(1.0, traveledMeters / totalMeters)
                self.routeRemainingDistanceMeters = max(0, totalMeters - traveledMeters)

                do {
                    try await self.sendCoordinate(currentCoord, isManualCoordinate: false)
                    self.sessionStatus = .connectedRoute(currentCoord, self.routeMode, isPaused: self.isRoutePaused)
                } catch {
                    self.lastError = error.localizedDescription
                    self.log("Route write error: \(error.localizedDescription)")
                }
            }

            if !Task.isCancelled, let finalCoord = points.last {
                self.isRouteActive = false
                self.routeProgress = 1.0
                self.routeRemainingDistanceMeters = 0
                self.sessionStatus = .connectedFixed(finalCoord)
                self.log("Route finished at destination.")
            }
        }
    }

    func toggleRoutePause() {
        guard isRouteActive else { return }
        isRoutePaused.toggle()
        if let coord = activeSimulatedCoordinate {
            sessionStatus = .connectedRoute(coord, routeMode, isPaused: isRoutePaused)
        }
    }

    func reverseAndRestartRoute() async {
        guard previewedRouteCoordinates.count >= 2 else { return }
        previewedRouteCoordinates.reverse()
        await startRouteSimulation()
    }

    // MARK: - Favorites & History
    func toggleFavorite(_ place: SavedPlace) {
        if let idx = favorites.firstIndex(where: {
            abs($0.latitude - place.latitude) < 1e-5 && abs($0.longitude - place.longitude) < 1e-5
        }) {
            favorites.remove(at: idx)
        } else {
            var fav = place
            fav.isFavorite = true
            favorites.insert(fav, at: 0)
        }
        persistSavedPlaces()
    }

    func isFavorite(_ place: SavedPlace) -> Bool {
        favorites.contains {
            abs($0.latitude - place.latitude) < 1e-5 && abs($0.longitude - place.longitude) < 1e-5
        }
    }

    private func recordHistory(_ place: SavedPlace) {
        history.removeAll {
            abs($0.latitude - place.latitude) < 1e-5 && abs($0.longitude - place.longitude) < 1e-5
        }
        var item = place
        item.updatedAt = Date()
        history.insert(item, at: 0)
        if history.count > 30 {
            history = Array(history.prefix(30))
        }
        persistSavedPlaces()
    }

    private func loadSavedPlaces() {
        if let data = UserDefaults.standard.data(forKey: favoritesKey),
           let decoded = try? JSONDecoder().decode([SavedPlace].self, from: data) {
            favorites = decoded
        }
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let decoded = try? JSONDecoder().decode([SavedPlace].self, from: data) {
            history = decoded
        }
    }

    private func persistSavedPlaces() {
        if let data = try? JSONEncoder().encode(favorites) {
            UserDefaults.standard.set(data, forKey: favoritesKey)
        }
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }

    // MARK: - Geodesic Helpers
    private static func offsetCoordinate(
        _ origin: CLLocationCoordinate2D,
        distanceMeters: Double,
        bearingRad: Double
    ) -> CLLocationCoordinate2D {
        let earthRadius = 6_371_000.0
        let angDist = distanceMeters / earthRadius
        let lat1 = origin.latitude * .pi / 180.0
        let lon1 = origin.longitude * .pi / 180.0

        let lat2 = asin(sin(lat1) * cos(angDist) + cos(lat1) * sin(angDist) * cos(bearingRad))
        let lon2 = lon1 + atan2(
            sin(bearingRad) * sin(angDist) * cos(lat1),
            cos(angDist) - sin(lat1) * sin(lat2)
        )
        return CLLocationCoordinate2D(latitude: lat2 * 180.0 / .pi, longitude: lon2 * 180.0 / .pi)
    }

    private static func extractCoordinates(from polyline: MKPolyline) -> [CLLocationCoordinate2D] {
        var coords = [CLLocationCoordinate2D](
            repeating: kCLLocationCoordinate2DInvalid,
            count: polyline.pointCount
        )
        polyline.getCoordinates(&coords, range: NSRange(location: 0, length: polyline.pointCount))
        return coords
    }

    private static func polylineLength(_ coords: [CLLocationCoordinate2D]) -> Double {
        guard coords.count >= 2 else { return 0 }
        var total = 0.0
        for i in 0..<(coords.count - 1) {
            total += CLLocation(latitude: coords[i].latitude, longitude: coords[i].longitude)
                .distance(from: CLLocation(latitude: coords[i + 1].latitude, longitude: coords[i + 1].longitude))
        }
        return total
    }
}
