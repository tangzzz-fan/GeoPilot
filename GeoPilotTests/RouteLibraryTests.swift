import CoreLocation
import XCTest
@testable import GeoPilot

final class RouteLibraryTests: XCTestCase {
    private let routesKey = "geopilot.routes.v1"

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: routesKey)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: routesKey)
        super.tearDown()
    }

    private var sampleCoordinates: [CLLocationCoordinate2D] {
        [
            CLLocationCoordinate2D(latitude: 37.7955, longitude: -122.3937),
            CLLocationCoordinate2D(latitude: 37.8000, longitude: -122.4000),
            CLLocationCoordinate2D(latitude: 37.8050, longitude: -122.4100),
        ]
    }

    @MainActor
    func testSaveCurrentRoutePersistsAcrossEngineInstances() throws {
        let engine = LocationEngine(runRuntimeServices: false)
        engine.previewedRouteCoordinates = sampleCoordinates
        engine.previewedRouteName = "Preview Route"
        engine.routeMode = .cycling
        engine.routeSpeedMPS = 4.5

        let saved = try engine.saveCurrentRouteToLibrary(name: "  Commute  ")

        XCTAssertEqual(saved.name, "Commute")
        XCTAssertEqual(saved.pointCount, 3)
        XCTAssertEqual(saved.mode, .cycling)
        XCTAssertEqual(saved.speedMPS, 4.5, accuracy: 0.0001)
        XCTAssertEqual(engine.savedRoutes.first?.id, saved.id)

        let reloaded = LocationEngine(runRuntimeServices: false)
        XCTAssertEqual(reloaded.savedRoutes.first?.id, saved.id)
        XCTAssertEqual(reloaded.savedRoutes.first?.name, "Commute")
        XCTAssertEqual(reloaded.savedRoutes.first?.points.count, 3)
    }

    @MainActor
    func testLoadSavedRouteSetsPreviewAndMetrics() throws {
        let engine = LocationEngine(runRuntimeServices: false)
        let saved = try engine.saveRoute(
            points: sampleCoordinates,
            name: "Trail",
            mode: .walking,
            speedMPS: 1.5
        )

        try engine.loadSavedRoute(saved)

        XCTAssertEqual(engine.previewedRouteCoordinates.count, 3)
        XCTAssertEqual(engine.previewedRouteCoordinates.first?.latitude ?? 0, 37.7955, accuracy: 0.000001)
        XCTAssertEqual(engine.previewedRouteCoordinates.first?.longitude ?? 0, -122.3937, accuracy: 0.000001)
        XCTAssertEqual(engine.previewedRouteName, "Trail")
        XCTAssertEqual(engine.routeMode, .walking)
        XCTAssertEqual(engine.routeSpeedMPS, 1.5, accuracy: 0.0001)
        XCTAssertEqual(engine.routeTotalDistanceMeters, saved.totalDistanceMeters, accuracy: 0.0001)
        XCTAssertEqual(engine.routeRemainingDistanceMeters, saved.totalDistanceMeters, accuracy: 0.0001)
        XCTAssertEqual(engine.routeProgress, 0, accuracy: 0.0001)
        XCTAssertFalse(engine.isRoutePaused)
        XCTAssertFalse(engine.isRouteActive)
    }

    @MainActor
    func testLoadSavedRouteRejectsActiveRouteAndJoystick() throws {
        let engine = LocationEngine(runRuntimeServices: false)
        let saved = try engine.saveRoute(
            points: sampleCoordinates,
            name: "Trail",
            mode: .walking,
            speedMPS: 1.5
        )

        engine.isRouteActive = true
        XCTAssertThrowsError(try engine.loadSavedRoute(saved)) { error in
            XCTAssertEqual(error as? RouteLibraryError, .routeActive)
        }

        engine.isRouteActive = false
        engine.isJoystickPresented = true
        XCTAssertThrowsError(try engine.loadSavedRoute(saved)) { error in
            XCTAssertEqual(error as? RouteLibraryError, .movementActive)
        }
    }

    @MainActor
    func testSaveRouteRejectsInvalidPointCounts() throws {
        let engine = LocationEngine(runRuntimeServices: false)

        XCTAssertThrowsError(try engine.saveRoute(points: [], name: "Empty", mode: .walking, speedMPS: 1)) { error in
            XCTAssertEqual(error as? RouteLibraryError, .notEnoughPoints)
        }

        let tooMany = Array(
            repeating: CLLocationCoordinate2D(latitude: 37.0, longitude: -122.0),
            count: 20_001
        )
        XCTAssertThrowsError(try engine.saveRoute(points: tooMany, name: "Too Long", mode: .walking, speedMPS: 1)) { error in
            XCTAssertEqual(error as? RouteLibraryError, .tooManyPoints(maximum: 20_000))
        }
    }

    @MainActor
    func testDeleteSavedRoutePersists() throws {
        let engine = LocationEngine(runRuntimeServices: false)
        let first = try engine.saveRoute(
            points: sampleCoordinates,
            name: "First",
            mode: .walking,
            speedMPS: 1.5
        )
        let second = try engine.saveRoute(
            points: sampleCoordinates,
            name: "Second",
            mode: .driving,
            speedMPS: 13.9
        )

        engine.deleteSavedRoute(id: first.id)

        XCTAssertEqual(engine.savedRoutes.map(\.id), [second.id])
        let reloaded = LocationEngine(runRuntimeServices: false)
        XCTAssertEqual(reloaded.savedRoutes.map(\.id), [second.id])
    }
}
