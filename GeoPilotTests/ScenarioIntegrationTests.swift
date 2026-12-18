import CoreLocation
import XCTest
@testable import GeoPilot

final class ScenarioIntegrationTests: XCTestCase {
    @MainActor
    func testCancellingDuringRouteStopsSimulationAndReturnsCancelledReport() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        let driver = LocationEngineScenarioDriver(engine: engine)
        let executor = ScenarioExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Long route",
            steps: [
                .route(
                    name: "Long",
                    mode: .walking,
                    speedMPS: 0.5,
                    points: [
                        RoutePoint(CLLocationCoordinate2D(latitude: 0, longitude: 0)),
                        RoutePoint(CLLocationCoordinate2D(latitude: 0, longitude: 0.1)),
                    ]
                ),
            ]
        )

        let task = Task { @MainActor in
            await executor.run(scenario)
        }

        var didStartRoute = false
        for _ in 0..<100 {
            if engine.isRouteActive {
                didStartRoute = true
                break
            }
            try? await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(didStartRoute, "The scenario route never started.")

        task.cancel()
        let report = await task.value

        XCTAssertEqual(report.status, .cancelled)
        XCTAssertEqual(report.steps.map(\.status), [.cancelled])
        XCTAssertFalse(engine.isRouteActive)
        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNil(engine.activeSimulatedCoordinate)
        XCTAssertNil(engine.lastError)
    }
}
