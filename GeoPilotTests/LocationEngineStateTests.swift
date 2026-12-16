import Foundation
import XCTest
@testable import GeoPilot

private struct TestSessionError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private final class FakeLocationSession: LocationSession, @unchecked Sendable {
    private let lock = NSLock()
    private var alive = true
    private var setFailure: Error?
    private var clearFailure: Error?
    private var setCallCount = 0
    private var clearCallCount = 0
    private var disconnectCallCount = 0

    var isAlive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return alive
    }

    var setCalls: Int {
        lock.lock()
        defer { lock.unlock() }
        return setCallCount
    }

    var clearCalls: Int {
        lock.lock()
        defer { lock.unlock() }
        return clearCallCount
    }

    var disconnectCalls: Int {
        lock.lock()
        defer { lock.unlock() }
        return disconnectCallCount
    }

    func failSet(_ error: Error?) {
        lock.lock()
        setFailure = error
        lock.unlock()
    }

    func failClear(_ error: Error?) {
        lock.lock()
        clearFailure = error
        lock.unlock()
    }

    func setAlive(_ value: Bool) {
        lock.lock()
        alive = value
        lock.unlock()
    }

    func setLocation(latitude: Double, longitude: Double) async throws {
        let failure = lock.withLock {
            setCallCount += 1
            return setFailure
        }

        if let failure {
            throw failure
        }
    }

    func clearLocation() async throws {
        let failure = lock.withLock {
            clearCallCount += 1
            return clearFailure
        }

        if let failure {
            throw failure
        }
    }

    func disconnect() {
        lock.lock()
        disconnectCallCount += 1
        alive = false
        lock.unlock()
    }
}

final class LocationEngineStateTests: XCTestCase {
    @MainActor
    func testSuccessfulUpdateMarksSimulationActive() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        let place = SavedPlace(
            name: "Beijing",
            subtitle: "Test",
            latitude: 39.9087,
            longitude: 116.3975
        )

        await engine.startOrUpdateFixedLocation(place: place)

        XCTAssertTrue(engine.isSimulationActive)
        XCTAssertEqual(session.setCalls, 1)
        XCTAssertNil(engine.lastError)

        guard case .connectedFixed(let coordinate) = engine.sessionStatus else {
            return XCTFail("Expected a connected fixed-location status.")
        }
        XCTAssertEqual(coordinate.latitude, place.latitude, accuracy: 1e-9)
        XCTAssertEqual(coordinate.longitude, place.longitude, accuracy: 1e-9)
    }

    @MainActor
    func testInitialFailureLeavesSimulationInactive() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        session.failSet(TestSessionError(message: "set failed"))
        engine.session = session

        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Failure", subtitle: "", latitude: 1, longitude: 2)
        )

        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNotNil(engine.lastError)
        XCTAssertNotNil(engine.session)
        guard case .error = engine.sessionStatus else {
            return XCTFail("Expected an error status.")
        }
    }

    @MainActor
    func testFailedUpdateDoesNotClearActiveSimulation() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "First", subtitle: "", latitude: 1, longitude: 2)
        )

        session.failSet(TestSessionError(message: "update failed"))
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Second", subtitle: "", latitude: 3, longitude: 4)
        )

        XCTAssertTrue(engine.isSimulationActive)
        XCTAssertNotNil(engine.lastError)
        guard case .error = engine.sessionStatus else {
            return XCTFail("Expected an error status while the old location remains active.")
        }
    }

    @MainActor
    func testStopAndRestoreClearsActiveFlagAndSession() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Start", subtitle: "", latitude: 1, longitude: 2)
        )

        await engine.stopAndRestore()

        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNil(engine.session)
        XCTAssertNil(engine.activeSimulatedCoordinate)
        XCTAssertEqual(session.clearCalls, 1)
        XCTAssertEqual(session.disconnectCalls, 1)
        XCTAssertEqual(engine.sessionStatus, .disconnected)
    }

    @MainActor
    func testClearFailureKeepsSessionForRetry() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Start", subtitle: "", latitude: 1, longitude: 2)
        )
        session.failClear(TestSessionError(message: "clear failed"))

        await engine.stopAndRestore()

        XCTAssertTrue(engine.isSimulationActive)
        XCTAssertNotNil(engine.session)
        XCTAssertEqual(session.clearCalls, 1)
        XCTAssertEqual(session.disconnectCalls, 0)
        XCTAssertNotNil(engine.lastError)
        guard case .error(let message) = engine.sessionStatus else {
            return XCTFail("Expected an error status after a failed clear.")
        }
        XCTAssertTrue(message.contains("Failed to restore"))

        session.failClear(nil)
        await engine.stopAndRestore()

        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNil(engine.session)
        XCTAssertEqual(session.clearCalls, 2)
        XCTAssertEqual(session.disconnectCalls, 1)
    }

    @MainActor
    func testClearFailureOnDeadSessionDisconnects() async {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Start", subtitle: "", latitude: 1, longitude: 2)
        )
        session.setAlive(false)
        session.failClear(TestSessionError(message: "session is closed"))

        await engine.stopAndRestore()

        XCTAssertFalse(engine.isSimulationActive)
        XCTAssertNil(engine.session)
        XCTAssertEqual(session.disconnectCalls, 1)
        XCTAssertEqual(engine.sessionStatus, .disconnected)
        XCTAssertTrue(engine.lastError?.contains("session ended") ?? false)
    }
}
