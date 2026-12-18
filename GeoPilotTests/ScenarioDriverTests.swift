import CoreLocation
import XCTest
@testable import GeoPilot

final class ScenarioDriverTests: XCTestCase {
    private let routeStart = CLLocationCoordinate2D(latitude: 0, longitude: 0)
    private let routeEnd = CLLocationCoordinate2D(latitude: 0, longitude: 0.000002)

    @MainActor
    private func makeEngine() -> (LocationEngine, FakeLocationSession) {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        return (engine, session)
    }

    @MainActor
    func testPrepareStopsActiveSimulationAndClearsPreview() async throws {
        let (engine, session) = makeEngine()
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Existing", subtitle: "", latitude: 1, longitude: 2)
        )
        engine.previewedRouteCoordinates = [routeStart, routeEnd]
        engine.selectedPlace = SavedPlace(name: "Old", subtitle: "", latitude: 3, longitude: 4)
        let driver = LocationEngineScenarioDriver(engine: engine)

        try await driver.prepareForScenario()

        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNil(engine.activeSimulatedCoordinate)
        XCTAssertTrue(engine.previewedRouteCoordinates.isEmpty)
        XCTAssertNil(engine.selectedPlace)
        XCTAssertNil(engine.lastError)
        XCTAssertEqual(session.clearCalls, 1)
        XCTAssertEqual(session.disconnectCalls, 1)
    }

    @MainActor
    func testPrepareThrowsWhenRestoringTheRealLocationFails() async {
        let (engine, session) = makeEngine()
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Existing", subtitle: "", latitude: 1, longitude: 2)
        )
        session.failClear(TestSessionError(message: "clear failed"))
        let driver = LocationEngineScenarioDriver(engine: engine)

        do {
            try await driver.prepareForScenario()
            XCTFail("Expected preparation to throw.")
        } catch {
            guard case .engine(let message)? = error as? ScenarioExecutionError else {
                return XCTFail("Expected an engine scenario error, got \(error).")
            }
            XCTAssertTrue(message.contains("clear failed"))
        }
        XCTAssertTrue(engine.isSimulationActive)
    }

    @MainActor
    func testSetFixedLocationUpdatesEngineAndUsesRawCoordinates() async throws {
        let (engine, session) = makeEngine()
        let driver = LocationEngineScenarioDriver(engine: engine)

        try await driver.setFixedLocation(
            name: "Beijing",
            latitude: 39.9087,
            longitude: 116.3975
        )

        XCTAssertTrue(engine.isSimulationActive)
        XCTAssertEqual(engine.activeSimulatedCoordinate?.latitude ?? .nan, 39.9087, accuracy: 1e-9)
        XCTAssertEqual(engine.activeSimulatedCoordinate?.longitude ?? .nan, 116.3975, accuracy: 1e-9)
        XCTAssertEqual(engine.selectedPlace?.name, "Beijing")
        XCTAssertEqual(engine.selectedPlace?.isManualCoordinate, true)
        XCTAssertEqual(session.lastSetLatitude ?? .nan, 39.9087, accuracy: 1e-9)
        XCTAssertEqual(session.lastSetLongitude ?? .nan, 116.3975, accuracy: 1e-9)
    }

    @MainActor
    func testSetFixedLocationThrowsWhenEngineFails() async {
        let (engine, session) = makeEngine()
        session.failSet(TestSessionError(message: "set failed"))
        let driver = LocationEngineScenarioDriver(engine: engine)

        do {
            try await driver.setFixedLocation(name: "Failure", latitude: 1, longitude: 2)
            XCTFail("Expected setting the location to throw.")
        } catch {
            guard case .engine(let message)? = error as? ScenarioExecutionError else {
                return XCTFail("Expected an engine scenario error, got \(error).")
            }
            XCTAssertEqual(message, "set failed")
        }
        XCTAssertFalse(engine.isSimulationActive)
    }

    @MainActor
    func testPlayRouteWaitsForRouteToFinish() async throws {
        let (engine, _) = makeEngine()
        let driver = LocationEngineScenarioDriver(engine: engine)
        let points = [
            RoutePoint(routeStart),
            RoutePoint(routeEnd),
        ]

        try await driver.playRoute(
            name: "Short",
            mode: .walking,
            speedMPS: 3.5,
            points: points
        )

        XCTAssertFalse(engine.isRouteActive)
        XCTAssertEqual(engine.previewedRouteName, "Short")
        XCTAssertEqual(engine.routeMode, .walking)
        XCTAssertEqual(engine.routeSpeedMPS, 3.5, accuracy: 1e-9)
        XCTAssertEqual(engine.previewedRouteCoordinates.count, 2)
        XCTAssertEqual(engine.routeProgress, 1, accuracy: 1e-9)
        XCTAssertTrue(engine.isSimulationActive)
        XCTAssertEqual(engine.activeSimulatedCoordinate?.latitude ?? .nan, routeEnd.latitude, accuracy: 1e-6)
        XCTAssertEqual(engine.activeSimulatedCoordinate?.longitude ?? .nan, routeEnd.longitude, accuracy: 1e-6)
        XCTAssertNil(engine.lastError)
    }

    @MainActor
    func testPlayRouteThrowsWhenSimulationCannotStart() async {
        let (engine, session) = makeEngine()
        session.failSet(TestSessionError(message: "route set failed"))
        let driver = LocationEngineScenarioDriver(engine: engine)

        do {
            try await driver.playRoute(
                name: "Failure",
                mode: .walking,
                speedMPS: 1.5,
                points: [RoutePoint(routeStart), RoutePoint(routeEnd)]
            )
            XCTFail("Expected the route to throw.")
        } catch {
            guard case .engine(let message)? = error as? ScenarioExecutionError else {
                return XCTFail("Expected an engine scenario error, got \(error).")
            }
            XCTAssertTrue(message.contains("route set failed"))
        }
        XCTAssertFalse(engine.isRouteActive)
    }

    @MainActor
    func testStopSimulationClearsActiveSession() async throws {
        let (engine, session) = makeEngine()
        let driver = LocationEngineScenarioDriver(engine: engine)
        try await driver.setFixedLocation(name: "Start", latitude: 1, longitude: 2)

        try await driver.stopSimulation()

        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNil(engine.activeSimulatedCoordinate)
        XCTAssertEqual(session.clearCalls, 1)
        XCTAssertEqual(session.disconnectCalls, 1)
    }
}
