import CoreLocation
import XCTest
@testable import GeoPilot

final class RouteProgressTrackerTests: XCTestCase {
    private let start = CLLocationCoordinate2D(latitude: 0, longitude: 0)
    private let middle = CLLocationCoordinate2D(latitude: 0, longitude: 0.001)
    private let end = CLLocationCoordinate2D(latitude: 0, longitude: 0.002)

    func testInitialState() throws {
        let tracker = RouteProgressTracker(points: [start, end])
        XCTAssertFalse(tracker.isFinished)
        XCTAssertEqual(tracker.progress, 0, accuracy: 1e-12)
        XCTAssertEqual(tracker.remainingDistance, tracker.totalDistance, accuracy: 1e-12)

        let coordinate = try XCTUnwrap(tracker.currentCoordinate)
        XCTAssertEqual(coordinate.latitude, start.latitude, accuracy: 1e-12)
        XCTAssertEqual(coordinate.longitude, start.longitude, accuracy: 1e-12)
    }

    func testAdvanceWithinSegment() throws {
        var tracker = RouteProgressTracker(points: [start, end])
        let total = tracker.totalDistance

        tracker.advance(by: total / 4)

        XCTAssertEqual(tracker.progress, 0.25, accuracy: 1e-9)
        XCTAssertEqual(tracker.remainingDistance, total * 0.75, accuracy: 1e-6)
        XCTAssertEqual(tracker.segmentIndex, 0)

        let coordinate = try XCTUnwrap(tracker.currentCoordinate)
        XCTAssertEqual(coordinate.longitude, 0.0005, accuracy: 1e-6)
    }

    func testAdvanceAcrossSegments() throws {
        var tracker = RouteProgressTracker(points: [start, middle, end])
        let total = tracker.totalDistance

        tracker.advance(by: total / 2)

        XCTAssertEqual(tracker.progress, 0.5, accuracy: 1e-6)
        XCTAssertEqual(tracker.currentCoordinate?.longitude ?? -1, 0.001, accuracy: 1e-5)
    }

    func testAdvanceBeyondEndClamps() throws {
        var tracker = RouteProgressTracker(points: [start, middle, end])
        let total = tracker.totalDistance

        tracker.advance(by: total * 2 + 10)

        XCTAssertTrue(tracker.isFinished)
        XCTAssertEqual(tracker.progress, 1, accuracy: 1e-12)
        XCTAssertEqual(tracker.remainingDistance, 0, accuracy: 1e-12)
        XCTAssertEqual(tracker.segmentIndex, 2)

        let coordinate = try XCTUnwrap(tracker.currentCoordinate)
        XCTAssertEqual(coordinate.latitude, end.latitude, accuracy: 1e-12)
        XCTAssertEqual(coordinate.longitude, end.longitude, accuracy: 1e-12)
    }

    func testZeroAndNegativeAdvanceDoNothing() throws {
        var tracker = RouteProgressTracker(points: [start, end])

        tracker.advance(by: 0)
        tracker.advance(by: -50)

        XCTAssertEqual(tracker.progress, 0, accuracy: 1e-12)
        XCTAssertEqual(tracker.traveledMeters, 0, accuracy: 1e-12)
        let coordinate = try XCTUnwrap(tracker.currentCoordinate)
        XCTAssertEqual(coordinate.longitude, start.longitude, accuracy: 1e-12)
    }

    func testDuplicatePointsAreSkipped() throws {
        let reference = RouteProgressTracker(points: [start, end])
        var tracker = RouteProgressTracker(points: [start, start, end])

        XCTAssertEqual(tracker.totalDistance, reference.totalDistance, accuracy: 1e-6)
        tracker.advance(by: reference.totalDistance / 2)

        XCTAssertEqual(tracker.segmentIndex, 1)
        let coordinate = try XCTUnwrap(tracker.currentCoordinate)
        XCTAssertEqual(coordinate.longitude, 0.001, accuracy: 1e-6)
    }

    func testEmptyAndSinglePointRoutes() {
        let empty = RouteProgressTracker(points: [])
        XCTAssertTrue(empty.isFinished)
        XCTAssertNil(empty.currentCoordinate)
        XCTAssertEqual(empty.progress, 0, accuracy: 1e-12)
        XCTAssertEqual(empty.remainingDistance, 0, accuracy: 1e-12)

        var single = RouteProgressTracker(points: [start])
        XCTAssertTrue(single.isFinished)
        XCTAssertEqual(single.currentCoordinate?.latitude ?? -1, start.latitude, accuracy: 1e-12)
        XCTAssertEqual(single.progress, 1, accuracy: 1e-12)
        single.advance(by: 100)
        XCTAssertEqual(single.traveledMeters, 0, accuracy: 1e-12)
    }
}
