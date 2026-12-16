import CoreLocation
import XCTest
@testable import GeoPilot

final class CoordinateTransformTests: XCTestCase {
    private let beijing = CLLocationCoordinate2D(latitude: 39.9087, longitude: 116.3975)
    private let shanghai = CLLocationCoordinate2D(latitude: 31.2304, longitude: 121.4737)
    private let newYork = CLLocationCoordinate2D(latitude: 40.7128, longitude: -74.0060)

    func testMainlandChinaDetection() {
        XCTAssertTrue(CoordinateTransform.isInMainlandChina(beijing))
        XCTAssertTrue(CoordinateTransform.isInMainlandChina(shanghai))
        XCTAssertFalse(CoordinateTransform.isInMainlandChina(newYork))
    }

    func testGCJ02RoundTripWithinExpectedTolerance() {
        for coordinate in [beijing, shanghai] {
            let gcj = CoordinateTransform.wgs84ToGCJ02(coordinate)
            let offset = abs(gcj.latitude - coordinate.latitude)
                + abs(gcj.longitude - coordinate.longitude)
            XCTAssertGreaterThan(offset, 0.001)

            let restored = CoordinateTransform.gcj02ToWGS84(gcj)
            XCTAssertEqual(restored.latitude, coordinate.latitude, accuracy: 5e-5)
            XCTAssertEqual(restored.longitude, coordinate.longitude, accuracy: 5e-5)
        }
    }

    func testConversionLeavesCoordinatesOutsideMainlandChinaUnchanged() {
        let converted = CoordinateTransform.wgs84ToGCJ02(newYork)
        XCTAssertEqual(converted.latitude, newYork.latitude, accuracy: 1e-12)
        XCTAssertEqual(converted.longitude, newYork.longitude, accuracy: 1e-12)
    }

    func testPrepareForSimulationRespectsModeAndManualFlag() {
        let expectedWGS = CoordinateTransform.gcj02ToWGS84(beijing)

        let automaticMapSelection = CoordinateTransform.prepareForSimulation(
            beijing,
            mode: .automatic,
            isManualCoordinate: false
        )
        XCTAssertEqual(automaticMapSelection.latitude, expectedWGS.latitude, accuracy: 1e-12)
        XCTAssertEqual(automaticMapSelection.longitude, expectedWGS.longitude, accuracy: 1e-12)

        let automaticManual = CoordinateTransform.prepareForSimulation(
            beijing,
            mode: .automatic,
            isManualCoordinate: true
        )
        XCTAssertEqual(automaticManual.latitude, beijing.latitude, accuracy: 1e-12)
        XCTAssertEqual(automaticManual.longitude, beijing.longitude, accuracy: 1e-12)

        let off = CoordinateTransform.prepareForSimulation(
            beijing,
            mode: .off,
            isManualCoordinate: false
        )
        XCTAssertEqual(off.latitude, beijing.latitude, accuracy: 1e-12)
        XCTAssertEqual(off.longitude, beijing.longitude, accuracy: 1e-12)

        let forceManual = CoordinateTransform.prepareForSimulation(
            beijing,
            mode: .forceGCJ02ToWGS84,
            isManualCoordinate: true
        )
        XCTAssertEqual(forceManual.latitude, expectedWGS.latitude, accuracy: 1e-12)
        XCTAssertEqual(forceManual.longitude, expectedWGS.longitude, accuracy: 1e-12)

        let automaticOutside = CoordinateTransform.prepareForSimulation(
            newYork,
            mode: .automatic,
            isManualCoordinate: false
        )
        XCTAssertEqual(automaticOutside.latitude, newYork.latitude, accuracy: 1e-12)
        XCTAssertEqual(automaticOutside.longitude, newYork.longitude, accuracy: 1e-12)
    }
}
