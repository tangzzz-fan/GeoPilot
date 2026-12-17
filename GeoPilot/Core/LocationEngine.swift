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
    var previewedRouteName: String = String(localized: "GeoPilot Route")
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
    var savedRoutes: [SavedRoute] = []

    // MARK: - Built-in Local Loopback VPN Tunnel
    let tunnelManager = LocalTunnelManager()

    // MARK: - Private Services
    /// Internal so unit tests can inject a test double; production code only stores
    /// `GeoPilotSessionHandle` values here.
    @ObservationIgnored var session: (any LocationSession)?
    /// Unit-test seam for recovering from a dead session without a paired device.
    @ObservationIgnored var sessionFactory: (() async throws -> any LocationSession)?
    private let pairingHost = BonjourPairingHost()
    private let discovery = BonjourDeviceDiscovery()
    private let clManager = CLLocationManager()

    private let favoritesKey = "geopilot.favorites.v1"
    private let historyKey = "geopilot.history.v1"
    private let routesKey = "geopilot.routes.v1"
    private let unitSystemKey = "geopilot.unitSystem.v1"
    private let correctionModeKey = "geopilot.correctionMode.v1"
    private let followSimulatedLocationKey = "geopilot.followSimulatedLocation.v1"
    private let maximumSavedRouteCount = 50
    private let maximumSavedRoutePoints = 20_000

    private var runtimeServicesEnabled = false
    private var activeSimulationWasManual = false
    private var simulationEpoch = 0
    private var connectionTask: Task<any LocationSession, Error>?
    private var recoveryTask: Task<Void, Never>?

    override init() {
        super.init()
        bootstrap(runRuntimeServices: true)
    }

    init(runRuntimeServices: Bool) {
        super.init()
        bootstrap(runRuntimeServices: runRuntimeServices)
    }

    private func bootstrap(runRuntimeServices: Bool) {
        pairingIdentity = KeychainPairingStore.load()
        loadSavedPlaces()
        loadSavedRoutes()
        loadPreferences()

        runtimeServicesEnabled = runRuntimeServices
        guard runRuntimeServices else { return }

        clManager.delegate = self
        clManager.desiredAccuracy = kCLLocationAccuracyBest
        clManager.pausesLocationUpdatesAutomatically = false
        clManager.showsBackgroundLocationIndicator = true
        clManager.activityType = .other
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

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus.rawValue
        Task { @MainActor in
            self.log("Location authorization status: \(status)")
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

    // MARK: - Connection Health & Diagnostics

    func makeConnectionHealthReport() -> ConnectionHealthReport {
        let items: [ConnectionHealthItem] = [
            pairingHealthItem(),
            locationPermissionHealthItem(),
            tunnelHealthItem(),
            discoveryHealthItem(),
            sessionHealthItem(),
            simulationHealthItem(),
            backgroundHealthItem(),
            errorHealthItem(),
        ]
        return ConnectionHealthReport(generatedAt: Date(), items: items)
    }

    func makeDiagnosticsReportText() -> String {
        let report = makeConnectionHealthReport()
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let formatter = ISO8601DateFormatter()

        var lines: [String] = [
            "GeoPilot Diagnostics Report",
            "Generated: \(formatter.string(from: report.generatedAt))",
            "App: GeoPilot \(version) (Build \(build))",
            "iOS: \(UIDevice.current.systemVersion)",
            "Device: \(UIDevice.current.model)",
            "Units: \(unitSystem.title)",
            "Coordinate correction: \(correctionMode.title)",
            "",
            "Connection Health: \(report.overall.title)",
        ]
        for item in report.items {
            lines.append("[\(item.level.title)] \(item.title): \(item.detail)")
        }
        lines.append("")
        lines.append("Diagnostics Log (\(diagnosticLog.count) entries, newest first):")
        if diagnosticLog.isEmpty {
            lines.append("(empty)")
        } else {
            lines.append(contentsOf: diagnosticLog)
        }
        lines.append("")
        lines.append("Pairing keys, pairing XML, and other pairing secrets are intentionally excluded.")
        return lines.joined(separator: "\n") + "\n"
    }

    private func pairingHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.pairing.title", defaultValue: "On-device pairing")
        if let identity = pairingIdentity, identity.isPaired {
            let device = identity.pairedDeviceName ?? String(localized: "This iPhone")
            let dateText = identity.pairedAt.map {
                $0.formatted(date: .abbreviated, time: .shortened)
            } ?? String(localized: "unknown date")
            return ConnectionHealthItem(
                id: "pairing",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.pairing.paired",
                    defaultValue: "Paired with \(device) (saved \(dateText))."
                )
            )
        }
        return ConnectionHealthItem(
            id: "pairing",
            title: title,
            level: .warning,
            detail: String(
                localized: "health.pairing.unpaired",
                defaultValue: "Not paired yet. Open Device to pair this iPhone."
            )
        )
    }

    private func locationPermissionHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.location.title", defaultValue: "Location permission")
        switch clManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return ConnectionHealthItem(
                id: "location-permission",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.location.authorized",
                    defaultValue: "Authorized; available for real-position display and background keep-alive."
                )
            )
        case .notDetermined:
            return ConnectionHealthItem(
                id: "location-permission",
                title: title,
                level: .warning,
                detail: String(
                    localized: "health.location.notDetermined",
                    defaultValue: "Not determined yet. Allow location access for map centering and background keep-alive."
                )
            )
        case .denied, .restricted:
            return ConnectionHealthItem(
                id: "location-permission",
                title: title,
                level: .error,
                detail: String(
                    localized: "health.location.denied",
                    defaultValue: "Denied or restricted. Map centering and background keep-alive are unavailable."
                )
            )
        @unknown default:
            return ConnectionHealthItem(
                id: "location-permission",
                title: title,
                level: .warning,
                detail: String(
                    localized: "health.location.unknown",
                    defaultValue: "Unknown authorization status."
                )
            )
        }
    }

    private func tunnelHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.tunnel.title", defaultValue: "Built-in Local Tunnel")
        if tunnelManager.isConnected {
            return ConnectionHealthItem(
                id: "tunnel",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.tunnel.connected",
                    defaultValue: "Connected (10.7.0.1)."
                )
            )
        }
        let detail = tunnelManager.lastError.map {
            "\(tunnelManager.statusText): \($0)"
        } ?? tunnelManager.statusText
        return ConnectionHealthItem(
            id: "tunnel",
            title: title,
            level: .warning,
            detail: detail
        )
    }

    private func discoveryHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.discovery.title", defaultValue: "Device discovery")
        let count = discoveredDevices.count
        let countText = String(count)
        let manual = manualHost.trimmingCharacters(in: .whitespacesAndNewlines)
        if !manual.isEmpty, let port = UInt16(manualPort.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return ConnectionHealthItem(
                id: "discovery",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.discovery.manual",
                    defaultValue: "Manual endpoint \(manual):\(String(port)) enabled; \(countText) discovered service(s)."
                )
            )
        }
        if let device = selectedDevice ?? discoveredDevices.first {
            return ConnectionHealthItem(
                id: "discovery",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.discovery.service",
                    defaultValue: "\(countText) service(s); \(device.serviceName) at \(device.host):\(String(device.port))."
                )
            )
        }
        return ConnectionHealthItem(
            id: "discovery",
            title: title,
            level: .warning,
            detail: String(
                localized: "health.discovery.none",
                defaultValue: "No _remotepairing._tcp service discovered yet. Connect the built-in tunnel and refresh discovery."
            )
        )
    }

    private func sessionHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.session.title", defaultValue: "DVT session")
        if let session, session.isAlive {
            return ConnectionHealthItem(
                id: "session",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.session.connected",
                    defaultValue: "Connected LocationSimulation session."
                )
            )
        }
        if isSimulationActive {
            return ConnectionHealthItem(
                id: "session",
                title: title,
                level: .error,
                detail: String(
                    localized: "health.session.lost",
                    defaultValue: "Simulation is active but the native session is not alive. Automatic recovery will retry."
                )
            )
        }
        if session != nil {
            return ConnectionHealthItem(
                id: "session",
                title: title,
                level: .warning,
                detail: String(
                    localized: "health.session.stale",
                    defaultValue: "A stale session is still attached; it will be replaced on the next connection."
                )
            )
        }
        return ConnectionHealthItem(
            id: "session",
            title: title,
            level: .info,
            detail: String(
                localized: "health.session.none",
                defaultValue: "No active DVT session."
            )
        )
    }

    private func simulationHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.simulation.title", defaultValue: "Location simulation")
        if isSimulationActive, let coordinate = activeSimulatedCoordinate {
            return ConnectionHealthItem(
                id: "simulation",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.simulation.active",
                    defaultValue: "\(sessionStatus.shortLabel) at \(String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude))."
                )
            )
        }
        return ConnectionHealthItem(
            id: "simulation",
            title: title,
            level: .info,
            detail: String(
                localized: "health.simulation.inactive",
                defaultValue: "Simulation is not active."
            )
        )
    }

    private func backgroundHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.background.title", defaultValue: "Background keep-alive")
        guard isSimulationActive else {
            return ConnectionHealthItem(
                id: "background",
                title: title,
                level: .info,
                detail: String(
                    localized: "health.background.notRequired",
                    defaultValue: "Not required while simulation is inactive."
                )
            )
        }
        let authorization = clManager.authorizationStatus
        let authorized = authorization == .authorizedWhenInUse || authorization == .authorizedAlways
        if runtimeServicesEnabled, clManager.allowsBackgroundLocationUpdates, authorized {
            return ConnectionHealthItem(
                id: "background",
                title: title,
                level: .ok,
                detail: String(
                    localized: "health.background.enabled",
                    defaultValue: "Background location updates are enabled; iOS may show the location indicator."
                )
            )
        }
        if !authorized {
            return ConnectionHealthItem(
                id: "background",
                title: title,
                level: .warning,
                detail: String(
                    localized: "health.background.permissionMissing",
                    defaultValue: "Location permission is missing or denied, so the app may be suspended in the background."
                )
            )
        }
        return ConnectionHealthItem(
            id: "background",
            title: title,
            level: .warning,
            detail: String(
                localized: "health.background.disabled",
                defaultValue: "Background location updates are not enabled."
            )
        )
    }

    private func errorHealthItem() -> ConnectionHealthItem {
        let title = String(localized: "health.lastError.title", defaultValue: "Last error")
        if let lastError {
            return ConnectionHealthItem(
                id: "last-error",
                title: title,
                level: .warning,
                detail: lastError
            )
        }
        return ConnectionHealthItem(
            id: "last-error",
            title: title,
            level: .ok,
            detail: String(
                localized: "health.lastError.none",
                defaultValue: "No current error."
            )
        )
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
            pairingStatusMessage = String(
                localized: "pairing.advertising",
                defaultValue: "Advertising GeoPilot over Bonjour. Open Settings -> Privacy & Security -> Developer Mode -> Pair with GeoPilot."
            )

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
                        self?.pairingStatusMessage = String(
                            localized: "pairing.enterCode",
                            defaultValue: "Enter this 6-digit code in iOS Settings:"
                        )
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
                                self.pairingStatusMessage = String(
                                    localized: "pairing.paired",
                                    defaultValue: "Paired with \(peerName)!"
                                )
                                self.log("Pairing completed with \(peerName)")
                                self.refreshDiscovery()
                            } catch {
                                self.pairingStatusMessage = String(
                                    localized: "pairing.keychainFailed",
                                    defaultValue: "Failed to save pairing to Keychain: \(error.localizedDescription)"
                                )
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
        pairingStatusMessage = String(
            localized: "pairing.removed",
            defaultValue: "Pairing removed."
        )
        log("Pairing removed from Keychain")
    }

    // MARK: - Session Management
    private func ensureConnectedSession() async throws -> any LocationSession {
        if let existing = session {
            if existing.isAlive {
                return existing
            }
            existing.disconnect()
            session = nil
        }

        if let connectionTask {
            return try await connectionTask.value
        }

        let task = Task { [weak self] () -> any LocationSession in
            guard let self else {
                throw GeoPilotBridgeError.nativeError("Location engine was released.")
            }
            return try await self.openSession()
        }
        self.connectionTask = task
        do {
            let handle = try await task.value
            self.connectionTask = nil
            return handle
        } catch {
            self.connectionTask = nil
            throw error
        }
    }

    private func openSession() async throws -> any LocationSession {
        if let sessionFactory {
            let handle = try await sessionFactory()
            self.session = handle
            return handle
        }

        guard let identity = pairingIdentity, identity.isPaired else {
            throw GeoPilotBridgeError.nativeError(
                String(
                    localized: "error.notPaired",
                    defaultValue: "This iPhone is not paired yet. Open Device first."
                )
            )
        }

        var tunnelWasStarted = false
        if !tunnelManager.isConnected {
            sessionStatus = .connecting(
                String(
                    localized: "status.connecting.tunnel",
                    defaultValue: "Starting built-in Local Tunnel..."
                )
            )
            log("Starting built-in Local Tunnel...")
            let connected = await tunnelManager.startTunnel()
            guard connected else {
                throw GeoPilotBridgeError.nativeError(
                    tunnelManager.lastError ?? String(
                        localized: "error.tunnel.notConnected",
                        defaultValue: "The built-in Local Tunnel did not connect."
                    )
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
                    String(
                        localized: "error.noDevice",
                        defaultValue: "No _remotepairing._tcp service found. Make sure the built-in Local Tunnel is connected and try Refresh Discovery."
                    )
                )
            }
            // When our built-in loopback tunnel (10.7.0.1/24) is active, connect to the
            // virtual peer 10.7.0.2 so packets flow through PacketTunnelProvider and iOS
            // remoted sees a remote peer instead of rejecting same-IP loopback connections.
            targetHost = tunnelManager.isConnected ? "10.7.0.2" : device.host
            targetPort = device.port
            log("Resolved \(device.serviceName) (\(device.host):\(device.port)) -> connecting via \(targetHost):\(targetPort)")
        }

        sessionStatus = .connecting(
            String(
                localized: "status.connecting.session",
                defaultValue: "Connecting to \(targetHost):\(String(targetPort))..."
            )
        )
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

    private func sendCoordinate(
        _ coord: CLLocationCoordinate2D,
        isManualCoordinate: Bool,
        expectedEpoch: Int? = nil
    ) async throws {
        let handle = try await ensureConnectedSession()
        if let expectedEpoch, expectedEpoch != simulationEpoch {
            throw SimulationOperationError.superseded
        }
        let adjusted = CoordinateTransform.prepareForSimulation(
            coord,
            mode: correctionMode,
            isManualCoordinate: isManualCoordinate
        )
        try await handle.setLocation(latitude: adjusted.latitude, longitude: adjusted.longitude)
        if let expectedEpoch, expectedEpoch != simulationEpoch {
            if !isSimulationActive {
                // A Stop/restore completed while this attempt was in flight; undo it.
                try? await handle.clearLocation()
            }
            throw SimulationOperationError.superseded
        }
        isSimulationActive = true
        activeSimulatedCoordinate = coord
        activeSimulationWasManual = isManualCoordinate
        updateBackgroundLocationUpdates()
        startRecoveryWatchdog()
    }

    // MARK: - Background Keep-Alive & Recovery

    private func updateBackgroundLocationUpdates() {
        guard runtimeServicesEnabled else { return }
        let shouldEnable = isSimulationActive
        guard clManager.allowsBackgroundLocationUpdates != shouldEnable else { return }

        clManager.allowsBackgroundLocationUpdates = shouldEnable
        log(shouldEnable ? "Background location updates enabled for keep-alive." : "Background location updates disabled.")

        if shouldEnable {
            switch clManager.authorizationStatus {
            case .denied, .restricted:
                log("Location permission is unavailable; background keep-alive may not run.")
            default:
                break
            }
        }
    }

    private func startRecoveryWatchdog() {
        guard runtimeServicesEnabled, recoveryTask == nil else { return }

        recoveryTask = Task { [weak self] in
            var retryDelay: TimeInterval = 2
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    break
                }
                guard let self, !Task.isCancelled else { break }
                guard self.isSimulationActive else { break }

                if self.session?.isAlive == true {
                    retryDelay = 2
                    continue
                }

                self.log("Simulation session lost; attempting automatic recovery...")
                let recovered = await self.reapplyActiveSimulation()
                if recovered {
                    retryDelay = 2
                } else if self.isSimulationActive {
                    self.log("Automatic recovery failed; retrying in \(Int(retryDelay)) seconds.")
                    do {
                        try await Task.sleep(for: .seconds(retryDelay))
                    } catch {
                        break
                    }
                    retryDelay = min(30, retryDelay * 2)
                }
            }
        }
    }

    private func stopRecoveryWatchdog() {
        recoveryTask?.cancel()
        recoveryTask = nil
    }

    private func markSimulationStopped() {
        isSimulationActive = false
        activeSimulationWasManual = false
        stopRecoveryWatchdog()
        updateBackgroundLocationUpdates()
    }

    /// Reapplies the last known simulated coordinate. Used when returning to the
    /// foreground and by the watchdog after a lost DVT session.
    private func reapplyActiveSimulation() async -> Bool {
        guard isSimulationActive, let coordinate = activeSimulatedCoordinate else { return false }
        let epoch = simulationEpoch

        do {
            try await sendCoordinate(
                coordinate,
                isManualCoordinate: activeSimulationWasManual,
                expectedEpoch: epoch
            )
            sessionStatus = currentSimulationStatus(for: coordinate)
            lastError = nil
            log("Simulated location reapplied after recovery.")
            return true
        } catch SimulationOperationError.superseded {
            return false
        } catch {
            let message = String(
                localized: "error.recovery.failed",
                defaultValue: "Automatic recovery failed: \(error.localizedDescription)"
            )
            lastError = message
            sessionStatus = .error(message)
            log(message)
            return false
        }
    }

    private func currentSimulationStatus(for coordinate: CLLocationCoordinate2D) -> SessionStatus {
        if isRouteActive {
            return .connectedRoute(coordinate, routeMode, isPaused: isRoutePaused)
        }
        if isJoystickPresented {
            return .connectedJoystick(coordinate)
        }
        return .connectedFixed(coordinate)
    }

    /// Called when the app returns to the foreground. The watchdog cannot run while
    /// the app is suspended, so verify/reapply the session here as well.
    func handleAppBecameActive() async {
        guard isSimulationActive else { return }
        log("App became active; verifying the simulated-location session...")
        _ = await reapplyActiveSimulation()
    }

    // MARK: - Fixed Location
    func startOrUpdateFixedLocation(place: SavedPlace) async {
        stopMovementLoops()
        simulationEpoch &+= 1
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
        simulationEpoch &+= 1
        stopMovementLoops()
        isJoystickPresented = false
        sessionStatus = .restoring
        lastError = nil

        if let handle = session {
            do {
                try await handle.clearLocation()
                log("Sent stopLocationSimulation")
                markSimulationStopped()
                handle.disconnect()
                session = nil
            } catch {
                if !handle.isAlive {
                    let message = String(
                        localized: "error.restore.deadSession",
                        defaultValue: "The location session ended before GeoPilot could confirm restoring your real location. Check your position in Maps before relying on location."
                    )
                    handle.disconnect()
                    session = nil
                    markSimulationStopped()
                    activeSimulatedCoordinate = nil
                    previewedRouteCoordinates = []
                    sessionStatus = .disconnected
                    lastError = message
                    log("Clear location failed on a dead session; session disconnected: \(error.localizedDescription)")
                    return
                }
                let message = String(
                    localized: "error.restore.failed",
                    defaultValue: "Failed to restore the real location: \(error.localizedDescription)"
                )
                lastError = message
                sessionStatus = .error(message)
                log("Clear location failed; keeping the session for retry: \(error.localizedDescription)")
                return
            }
        } else {
            markSimulationStopped()
        }

        activeSimulatedCoordinate = nil
        previewedRouteCoordinates = []
        sessionStatus = .disconnected
        clManager.startUpdatingLocation()
    }

    private func disconnectSessionOnly() {
        simulationEpoch &+= 1
        stopMovementLoops()
        session?.disconnect()
        session = nil
        markSimulationStopped()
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
        simulationEpoch &+= 1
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
    @discardableResult
    func importGPXRoute(data: Data, fallbackName: String? = nil) throws -> GPXRoute {
        guard !isRouteActive else {
            throw GPXRouteError.routeActive
        }

        let route = try GPXRouteCodec.parse(data: data)
        guard route.points.count >= 2 else {
            throw GPXRouteError.notEnoughPoints
        }

        let tracker = RouteProgressTracker(points: route.points)
        previewedRouteCoordinates = route.points

        let routeName = route.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let fallback = fallbackName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !routeName.isEmpty {
            previewedRouteName = routeName
        } else if !fallback.isEmpty {
            previewedRouteName = fallback
        } else {
            previewedRouteName = String(localized: "Imported Route")
        }

        routeTotalDistanceMeters = tracker.totalDistance
        routeRemainingDistanceMeters = tracker.totalDistance
        routeProgress = 0
        isRoutePaused = false
        lastError = nil
        log("Imported GPX route '\(previewedRouteName)' (\(route.points.count) points, \(unitSystem.formatDistance(meters: tracker.totalDistance)))")
        return route
    }

    // MARK: - Route Library

    @discardableResult
    func saveRoute(
        points: [CLLocationCoordinate2D],
        name: String,
        mode: MovementMode,
        speedMPS: Double
    ) throws -> SavedRoute {
        guard points.count >= 2 else {
            throw RouteLibraryError.notEnoughPoints
        }
        guard points.count <= maximumSavedRoutePoints else {
            throw RouteLibraryError.tooManyPoints(maximum: maximumSavedRoutePoints)
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmedName.isEmpty ? String(localized: "Custom Route") : trimmedName
        let clampedSpeed = min(max(speedMPS, 0.5), mode.maxSpeedMPS)
        let route = SavedRoute(
            name: finalName,
            coordinates: points,
            mode: mode,
            speedMPS: clampedSpeed
        )

        savedRoutes.insert(route, at: 0)
        if savedRoutes.count > maximumSavedRouteCount {
            savedRoutes.removeLast(savedRoutes.count - maximumSavedRouteCount)
        }
        persistSavedRoutes()
        log("Saved route '\(finalName)' (\(route.pointCount) points).")
        return route
    }

    @discardableResult
    func saveCurrentRouteToLibrary(name: String? = nil) throws -> SavedRoute {
        guard previewedRouteCoordinates.count >= 2 else {
            throw RouteLibraryError.notEnoughPoints
        }
        let candidateName = name ?? previewedRouteName
        let cleanedName = candidateName.trimmingCharacters(in: .whitespacesAndNewlines)
        return try saveRoute(
            points: previewedRouteCoordinates,
            name: cleanedName.isEmpty ? String(localized: "Saved Route") : cleanedName,
            mode: routeMode,
            speedMPS: routeSpeedMPS
        )
    }

    func loadSavedRoute(_ route: SavedRoute) throws {
        guard !isRouteActive else {
            throw RouteLibraryError.routeActive
        }
        guard !isJoystickPresented else {
            throw RouteLibraryError.movementActive
        }
        guard route.pointCount >= 2 else {
            throw RouteLibraryError.notEnoughPoints
        }

        let points = route.coordinates
        let tracker = RouteProgressTracker(points: points)
        previewedRouteCoordinates = points
        previewedRouteName = route.name
        routeMode = route.mode
        routeSpeedMPS = min(max(route.speedMPS, 0.5), route.mode.maxSpeedMPS)
        routeTotalDistanceMeters = tracker.totalDistance
        routeRemainingDistanceMeters = tracker.totalDistance
        routeProgress = 0
        isRoutePaused = false
        lastError = nil
        log("Loaded saved route '\(route.name)' (\(route.pointCount) points, \(unitSystem.formatDistance(meters: tracker.totalDistance))).")
    }

    func clearRoutePreview() {
        guard !isRouteActive else { return }
        previewedRouteCoordinates = []
        previewedRouteName = String(localized: "GeoPilot Route")
        routeTotalDistanceMeters = 0
        routeRemainingDistanceMeters = 0
        routeProgress = 0
        isRoutePaused = false
    }

    func deleteSavedRoute(id: UUID) {
        guard let index = savedRoutes.firstIndex(where: { $0.id == id }) else { return }
        let removed = savedRoutes.remove(at: index)
        persistSavedRoutes()
        log("Deleted saved route '\(removed.name)'.")
    }

    func previewRoute(to destination: SavedPlace, mode: MovementMode) async {
        let origin = activeSimulatedCoordinate
            ?? realUserCoordinate
            ?? CLLocationCoordinate2D(latitude: 37.3349, longitude: -122.0090)

        routeMode = mode
        routeSpeedMPS = mode.defaultSpeedMPS
        let destinationName = destination.name.trimmingCharacters(in: .whitespacesAndNewlines)
        previewedRouteName = destinationName.isEmpty ? String(localized: "Apple Maps Route") : destinationName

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
        simulationEpoch &+= 1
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
            var tracker = RouteProgressTracker(points: points)
            self.routeTotalDistanceMeters = tracker.totalDistance

            while !Task.isCancelled && !tracker.isFinished {
                do {
                    try await Task.sleep(for: .milliseconds(200))
                } catch {
                    break
                }
                if Task.isCancelled { break }
                if self.isRoutePaused { continue }

                tracker.advance(by: self.routeSpeedMPS * dt)
                self.routeProgress = tracker.progress
                self.routeRemainingDistanceMeters = tracker.remainingDistance
                guard let currentCoord = tracker.currentCoordinate else { break }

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

    // MARK: - Preferences & Backup

    func setUnitSystem(_ value: UnitSystem) {
        unitSystem = value
        persistPreferences()
    }

    func setCorrectionMode(_ value: CoordinateCorrectionMode) {
        correctionMode = value
        persistPreferences()
    }

    func setFollowSimulatedLocation(_ value: Bool) {
        followSimulatedLocation = value
        persistPreferences()
    }

    func makeAppBackup() -> AppBackup {
        let appearance = UserDefaults.standard.string(forKey: AppAppearance.defaultsKey)
            .flatMap(AppAppearance.init(rawValue:)) ?? .system
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return AppBackup(
            schemaVersion: AppBackup.currentSchemaVersion,
            exportedAt: Date(),
            appVersion: "\(version) (\(build))",
            favorites: favorites,
            history: history,
            savedRoutes: savedRoutes,
            settings: AppBackupSettings(
                unitSystem: unitSystem,
                correctionMode: correctionMode,
                followSimulatedLocation: followSimulatedLocation,
                appearance: appearance
            )
        )
    }

    func restoreAppBackup(_ backup: AppBackup) throws {
        guard backup.schemaVersion == AppBackup.currentSchemaVersion else {
            throw BackupError.unsupportedSchemaVersion(backup.schemaVersion)
        }

        favorites = backup.favorites
        history = Array(backup.history.prefix(30))
        savedRoutes = Array(
            backup.savedRoutes
                .filter { $0.pointCount >= 2 }
                .prefix(maximumSavedRouteCount)
        )
        unitSystem = backup.settings.unitSystem
        correctionMode = backup.settings.correctionMode
        followSimulatedLocation = backup.settings.followSimulatedLocation
        UserDefaults.standard.set(
            backup.settings.appearance.rawValue,
            forKey: AppAppearance.defaultsKey
        )
        persistPreferences()
        persistSavedPlaces()
        persistSavedRoutes()
        log(
            "Restored backup from \(backup.exportedAt.formatted(date: .abbreviated, time: .shortened)): "
                + "\(favorites.count) favourite(s), \(history.count) history item(s), "
                + "\(savedRoutes.count) saved route(s)."
        )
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

    private func loadSavedRoutes() {
        if let data = UserDefaults.standard.data(forKey: routesKey),
           let decoded = try? JSONDecoder().decode([SavedRoute].self, from: data) {
            savedRoutes = decoded
        }
    }

    private func persistSavedRoutes() {
        if let data = try? JSONEncoder().encode(savedRoutes) {
            UserDefaults.standard.set(data, forKey: routesKey)
        }
    }

    private func loadPreferences() {
        if let raw = UserDefaults.standard.string(forKey: unitSystemKey),
           let value = UnitSystem(rawValue: raw) {
            unitSystem = value
        }
        if let raw = UserDefaults.standard.string(forKey: correctionModeKey),
           let value = CoordinateCorrectionMode(rawValue: raw) {
            correctionMode = value
        }
        if UserDefaults.standard.object(forKey: followSimulatedLocationKey) != nil {
            followSimulatedLocation = UserDefaults.standard.bool(forKey: followSimulatedLocationKey)
        }
    }

    private func persistPreferences() {
        UserDefaults.standard.set(unitSystem.rawValue, forKey: unitSystemKey)
        UserDefaults.standard.set(correctionMode.rawValue, forKey: correctionModeKey)
        UserDefaults.standard.set(followSimulatedLocation, forKey: followSimulatedLocationKey)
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
}

private enum SimulationOperationError: Error {
    case superseded
}
