import CoreLocation
import Foundation

enum ScenarioExecutionError: LocalizedError, Equatable {
    case engine(String)
    case locationNotActive
    case routeNotStarted
    case simulationStillActive

    var errorDescription: String? {
        switch self {
        case .engine(let message):
            return message
        case .locationNotActive:
            return String(localized: "The scenario could not apply the simulated location.")
        case .routeNotStarted:
            return String(localized: "The scenario route did not start.")
        case .simulationStillActive:
            return String(localized: "The simulated location is still active after stopping the scenario.")
        }
    }
}

@MainActor
final class LocationEngineScenarioDriver: ScenarioDriving {
    private let engine: LocationEngine

    init(engine: LocationEngine) {
        self.engine = engine
    }

    var isSimulationActive: Bool {
        engine.isSimulationActive
    }

    var activeSimulatedCoordinate: CLLocationCoordinate2D? {
        engine.activeSimulatedCoordinate
    }

    func prepareForScenario() async throws {
        engine.lastError = nil
        let needsStop = engine.isSimulationActive
            || engine.isRouteActive
            || engine.isJoystickPresented

        if needsStop {
            await engine.stopAndRestore()
            if let error = engine.lastError {
                throw ScenarioExecutionError.engine(error)
            }
            guard !engine.isSimulationActive,
                  !engine.isRouteActive,
                  !engine.isJoystickPresented else {
                throw ScenarioExecutionError.simulationStillActive
            }
        }

        engine.clearRoutePreview()
        engine.selectedPlace = nil
        engine.lastError = nil
    }

    func setFixedLocation(name: String?, latitude: Double, longitude: Double) async throws {
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let place = SavedPlace(
            name: trimmedName.isEmpty ? String(localized: "Scenario Location") : trimmedName,
            subtitle: String(format: "%.5f, %.5f", latitude, longitude),
            latitude: latitude,
            longitude: longitude,
            isManualCoordinate: true
        )

        engine.clearRoutePreview()
        engine.selectedPlace = place
        engine.lastError = nil
        await engine.startOrUpdateFixedLocation(place: place)

        if let error = engine.lastError {
            throw ScenarioExecutionError.engine(error)
        }
        guard engine.isSimulationActive else {
            throw ScenarioExecutionError.locationNotActive
        }
    }

    func playRoute(
        name: String?,
        mode: MovementMode,
        speedMPS: Double?,
        points: [RoutePoint]
    ) async throws {
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let routeName = trimmedName.isEmpty ? String(localized: "Scenario Route") : trimmedName
        let route = SavedRoute(
            name: routeName,
            points: points,
            mode: mode,
            speedMPS: speedMPS ?? mode.defaultSpeedMPS
        )

        engine.lastError = nil
        try engine.loadSavedRoute(route)
        await engine.startRouteSimulation()

        if let error = engine.lastError {
            throw ScenarioExecutionError.engine(error)
        }
        guard engine.isRouteActive else {
            throw ScenarioExecutionError.routeNotStarted
        }

        while engine.isRouteActive {
            try await Task.sleep(for: .milliseconds(100))
        }

        if let error = engine.lastError {
            throw ScenarioExecutionError.engine(error)
        }
    }

    func wait(seconds: Double) async throws {
        guard seconds > 0 else { return }
        try await Task.sleep(for: .seconds(seconds))
    }

    func stopSimulation() async throws {
        engine.lastError = nil
        await engine.stopAndRestore()

        if let error = engine.lastError {
            throw ScenarioExecutionError.engine(error)
        }
        guard !engine.isSimulationActive else {
            throw ScenarioExecutionError.simulationStillActive
        }
    }
}
