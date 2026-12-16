import CoreLocation
import XCTest
@testable import GeoPilot

final class GPXRouteTests: XCTestCase {
    private let trackXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">
      <trk>
        <name>Morning Run</name>
        <trkseg>
          <trkpt lat="39.9000000" lon="116.4000000"><ele>40</ele></trkpt>
          <trkpt lat="39.9010000" lon="116.4010000"></trkpt>
        </trkseg>
        <trkseg>
          <trkpt lat="39.9020000" lon="116.4020000"></trkpt>
        </trkseg>
      </trk>
    </gpx>
    """

    func testParseTrackWithMultipleSegments() throws {
        let route = try GPXRouteCodec.parse(data: Data(trackXML.utf8))

        XCTAssertEqual(route.name, "Morning Run")
        XCTAssertEqual(route.points.count, 3)
        XCTAssertEqual(route.points[0].latitude, 39.9, accuracy: 1e-9)
        XCTAssertEqual(route.points[0].longitude, 116.4, accuracy: 1e-9)
        XCTAssertEqual(route.points[2].latitude, 39.902, accuracy: 1e-9)
    }

    func testParsePrefersRouteOverTrack() throws {
        let xml = """
        <gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1">
          <trk><name>Track</name><trkseg><trkpt lat="1" lon="1"/><trkpt lat="2" lon="2"/></trkseg></trk>
          <rte><name>Route</name><rtept lat="3" lon="3"/><rtept lat="4" lon="4"/></rte>
        </gpx>
        """
        let route = try GPXRouteCodec.parse(data: Data(xml.utf8))

        XCTAssertEqual(route.name, "Route")
        XCTAssertEqual(route.points.count, 2)
        XCTAssertEqual(route.points[0].latitude, 3, accuracy: 1e-9)
        XCTAssertEqual(route.points[1].longitude, 4, accuracy: 1e-9)
    }

    func testParseFallsBackToWaypoints() throws {
        let xml = """
        <gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1">
          <wpt lat="10" lon="20"><name>One</name></wpt>
          <wpt lat="11" lon="21"><name>Two</name></wpt>
        </gpx>
        """
        let route = try GPXRouteCodec.parse(data: Data(xml.utf8))

        XCTAssertNil(route.name)
        XCTAssertEqual(route.points.count, 2)
    }

    func testParseRejectsInvalidXML() {
        XCTAssertThrowsError(try GPXRouteCodec.parse(data: Data("<gpx><trk>".utf8))) { error in
            guard case GPXRouteError.invalidXML = error else {
                return XCTFail("Expected an invalid XML error, got \(error)")
            }
        }
    }

    func testParseRejectsEmptyAndShortRoutes() {
        XCTAssertThrowsError(try GPXRouteCodec.parse(data: Data("<gpx></gpx>".utf8))) { error in
            guard case GPXRouteError.noRoutePoints = error else {
                return XCTFail("Expected a missing-points error, got \(error)")
            }
        }

        let xml = """
        <gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1">
          <trk><trkseg><trkpt lat="1" lon="1"/></trkseg></trk>
        </gpx>
        """
        XCTAssertThrowsError(try GPXRouteCodec.parse(data: Data(xml.utf8))) { error in
            guard case GPXRouteError.notEnoughPoints = error else {
                return XCTFail("Expected a short-route error, got \(error)")
            }
        }
    }

    func testEncodeEscapesNameAndRoundTrips() throws {
        let points = [
            CLLocationCoordinate2D(latitude: 39.9, longitude: 116.4),
            CLLocationCoordinate2D(latitude: 39.901, longitude: 116.401),
        ]
        let route = GPXRoute(name: "A & B <test>", points: points)
        let xml = GPXRouteCodec.encode(route: route)

        XCTAssertTrue(xml.contains("A &amp; B &lt;test&gt;"))
        let parsed = try GPXRouteCodec.parse(data: Data(xml.utf8))
        XCTAssertEqual(parsed.name, "A & B <test>")
        XCTAssertEqual(parsed.points.count, 2)
        XCTAssertEqual(parsed.points[0].latitude, 39.9, accuracy: 1e-7)
        XCTAssertEqual(parsed.points[1].longitude, 116.401, accuracy: 1e-7)
    }

    func testWriteTemporaryFile() throws {
        let points = [
            CLLocationCoordinate2D(latitude: 39.9, longitude: 116.4),
            CLLocationCoordinate2D(latitude: 39.901, longitude: 116.401),
        ]
        let url = try GPXRouteCodec.writeTemporaryFile(name: "Test Route/1", points: points)
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertEqual(url.pathExtension, "gpx")
        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(text.contains("<trkpt"))
        let parsed = try GPXRouteCodec.parse(data: Data(text.utf8))
        XCTAssertEqual(parsed.points.count, 2)
    }

    @MainActor
    func testImportSetsPreviewRoute() throws {
        let engine = LocationEngine(runRuntimeServices: false)
        let route = try engine.importGPXRoute(data: Data(trackXML.utf8), fallbackName: "file-name")

        XCTAssertEqual(route.name, "Morning Run")
        XCTAssertEqual(engine.previewedRouteName, "Morning Run")
        XCTAssertEqual(engine.previewedRouteCoordinates.count, 3)
        XCTAssertGreaterThan(engine.routeTotalDistanceMeters, 0)
        XCTAssertEqual(engine.routeRemainingDistanceMeters, engine.routeTotalDistanceMeters, accuracy: 1e-9)
        XCTAssertEqual(engine.routeProgress, 0, accuracy: 1e-12)
        XCTAssertNil(engine.lastError)
    }

    @MainActor
    func testImportUsesFallbackNameWhenGPXHasNoName() throws {
        let xml = """
        <gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1">
          <trk><trkseg><trkpt lat="1" lon="1"/><trkpt lat="2" lon="2"/></trkseg></trk>
        </gpx>
        """
        let engine = LocationEngine(runRuntimeServices: false)

        try engine.importGPXRoute(data: Data(xml.utf8), fallbackName: "my-route")

        XCTAssertEqual(engine.previewedRouteName, "my-route")
    }

    @MainActor
    func testImportRejectsWhileRouteIsActive() {
        let engine = LocationEngine(runRuntimeServices: false)
        engine.isRouteActive = true

        XCTAssertThrowsError(try engine.importGPXRoute(data: Data(trackXML.utf8))) { error in
            guard case GPXRouteError.routeActive = error else {
                return XCTFail("Expected an active-route error, got \(error)")
            }
        }
        XCTAssertTrue(engine.previewedRouteCoordinates.isEmpty)
    }
}
