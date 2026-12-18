import CoreLocation
import XCTest
@testable import GeoPilot

private struct ScenarioTestError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

@MainActor
private final class FakeScenarioDriver: ScenarioDriving {
    enum Call: Equatable {
        case prepare
        case setLocation(String?, Double, Double)
        case wait(Double)
        case route(String?, MovementMode, Double?, [RoutePoint])
        case stop
    }

    var calls: [Call] = []
    var isSimulationActive = false
    var activeSimulatedCoordinate: CLLocationCoordinate2D?

    var prepareError: Error?
    var setLocationError: Error?
    var waitError: Error?
    var routeError: Error?
    var stopError: Error?

    func prepareForScenario() async throws {
        calls.append(.prepare)
        if let prepareError { throw prepareError }
    }

    func setFixedLocation(name: String?, latitude: Double, longitude: Double) async throws {
        calls.append(.setLocation(name, latitude, longitude))
        if let setLocationError { throw setLocationError }
        isSimulationActive = true
        activeSimulatedCoordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    func wait(seconds: Double) async throws {
        calls.append(.wait(seconds))
        if let waitError { throw waitError }
    }

    func playRoute(
        name: String?,
        mode: MovementMode,
        speedMPS: Double?,
        points: [RoutePoint]
    ) async throws {
        calls.append(.route(name, mode, speedMPS, points))
        if let routeError { throw routeError }
        isSimulationActive = true
        activeSimulatedCoordinate = points.last?.coordinate
    }

    func stopSimulation() async throws {
        calls.append(.stop)
        if let stopError { throw stopError }
        isSimulationActive = false
        activeSimulatedCoordinate = nil
    }
}

final class ScenarioExecutorTests: XCTestCase {
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)
    private let firstPoint = RoutePoint(CLLocationCoordinate2D(latitude: 37.7955, longitude: -122.3937))
    private let secondPoint = RoutePoint(CLLocationCoordinate2D(latitude: 37.8000, longitude: -122.4000))

    @MainActor
    private func makeExecutor(driver: FakeScenarioDriver) -> ScenarioExecutor {
        ScenarioExecutor(driver: driver, now: { [fixedDate] in fixedDate })
    }

    @MainActor
    func testRunsAllStepsAndCompletesReport() async {
        let driver = FakeScenarioDriver()
        let executor = makeExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Walk",
            steps: [
                .setLocation(name: "Start", latitude: 37.7955, longitude: -122.3937),
                .wait(seconds: 0.5),
                .route(
                    name: "Path",
                    mode: .walking,
                    speedMPS: 1.5,
                    points: [firstPoint, secondPoint]
                ),
                .stopSimulation,
            ]
        )

        let report = await executor.run(scenario)

        XCTAssertEqual(
            driver.calls,
            [
                .prepare,
                .setLocation("Start", 37.7955, -122.3937),
                .wait(0.5),
                .route("Path", .walking, 1.5, [firstPoint, secondPoint]),
                .stop,
            ]
        )
        XCTAssertEqual(report.status, .completed)
        XCTAssertEqual(report.steps.map(\.status), [.completed, .completed, .completed, .completed])
        XCTAssertEqual(report.steps.map(\.index), [0, 1, 2, 3])
        XCTAssertTrue(report.steps.allSatisfy {
            $0.startedAt == fixedDate && $0.finishedAt == fixedDate
        })
        XCTAssertEqual(report.startedAt, fixedDate)
        XCTAssertEqual(report.finishedAt, fixedDate)
        XCTAssertEqual(report.schemaVersion, ScenarioRunReport.currentSchemaVersion)
        XCTAssertNil(report.message)
        XCTAssertFalse(report.finalSimulationActive)
        XCTAssertNil(report.finalLatitude)
        XCTAssertNil(report.finalLongitude)
    }

    @MainActor
    func testSuccessfulRunWithoutStopCapturesFinalSimulation() async {
        let driver = FakeScenarioDriver()
        let executor = makeExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Hold",
            steps: [
                .setLocation(name: "Final", latitude: 1, longitude: 2),
            ]
        )

        let report = await executor.run(scenario)

        XCTAssertEqual(report.status, .completed)
        XCTAssertEqual(report.steps.map(\.status), [.completed])
        XCTAssertTrue(report.finalSimulationActive)
        XCTAssertEqual(report.finalLatitude, 1)
        XCTAssertEqual(report.finalLongitude, 2)
        XCTAssertEqual(driver.calls, [.prepare, .setLocation("Final", 1, 2)])
    }

    @MainActor
    func testFailureStopsPlaybackAndMarksRemainingStepsSkipped() async {
        let driver = FakeScenarioDriver()
        driver.waitError = ScenarioTestError(message: "wait failed")
        let executor = makeExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Failure",
            steps: [
                .setLocation(name: "Start", latitude: 1, longitude: 2),
                .wait(seconds: 2),
                .stopSimulation,
            ]
        )

        let report = await executor.run(scenario)

        XCTAssertEqual(report.status, .failed)
        XCTAssertEqual(report.message, "wait failed")
        XCTAssertEqual(report.steps.map(\.status), [.completed, .failed, .skipped])
        XCTAssertEqual(report.steps[1].message, "wait failed")
        XCTAssertNil(report.steps[2].startedAt)
        XCTAssertTrue(report.finalSimulationActive)
        XCTAssertEqual(report.finalLatitude, 1)
        XCTAssertEqual(report.finalLongitude, 2)
        XCTAssertEqual(driver.calls, [.prepare, .setLocation("Start", 1, 2), .wait(2)])
    }

    @MainActor
    func testPreparationFailureMarksEveryStepSkipped() async {
        let driver = FakeScenarioDriver()
        driver.prepareError = ScenarioTestError(message: "prepare failed")
        driver.isSimulationActive = true
        driver.activeSimulatedCoordinate = CLLocationCoordinate2D(latitude: 3, longitude: 4)
        let executor = makeExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Preparation failure",
            steps: [
                .setLocation(name: "Start", latitude: 1, longitude: 2),
            ]
        )

        let report = await executor.run(scenario)

        XCTAssertEqual(report.status, .failed)
        XCTAssertEqual(report.message, "prepare failed")
        XCTAssertEqual(report.steps.map(\.status), [.skipped])
        XCTAssertEqual(driver.calls, [.prepare])
        XCTAssertTrue(report.finalSimulationActive)
        XCTAssertEqual(report.finalLatitude, 3)
        XCTAssertEqual(report.finalLongitude, 4)
    }

    @MainActor
    func testCancellationMarksStepCancelledAndRestoresSimulation() async {
        let driver = FakeScenarioDriver()
        driver.waitError = CancellationError()
        let executor = makeExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Cancel",
            steps: [
                .setLocation(name: "Start", latitude: 1, longitude: 2),
                .wait(seconds: 10),
                .stopSimulation,
            ]
        )

        let report = await executor.run(scenario)

        XCTAssertEqual(report.status, .cancelled)
        XCTAssertEqual(report.steps.map(\.status), [.completed, .cancelled, .skipped])
        XCTAssertEqual(driver.calls, [.prepare, .setLocation("Start", 1, 2), .wait(10), .stop])
        XCTAssertFalse(report.finalSimulationActive)
        XCTAssertNil(report.finalLatitude)
        XCTAssertNil(report.finalLongitude)
        XCTAssertNil(report.message)
    }

    @MainActor
    func testCancellationReportsCleanupFailure() async {
        let driver = FakeScenarioDriver()
        driver.waitError = CancellationError()
        driver.stopError = ScenarioTestError(message: "restore failed")
        let executor = makeExecutor(driver: driver)
        let scenario = LocationScenario(
            name: "Cancel cleanup failure",
            steps: [
                .setLocation(name: "Start", latitude: 1, longitude: 2),
                .wait(seconds: 10),
                .stopSimulation,
            ]
        )

        let report = await executor.run(scenario)

        XCTAssertEqual(report.status, .cancelled)
        XCTAssertEqual(report.message, "restore failed")
        XCTAssertTrue(report.finalSimulationActive)
        XCTAssertEqual(report.finalLatitude, 1)
        XCTAssertEqual(report.finalLongitude, 2)
    }
}
