import XCTest
@testable import GeoPilot

final class IntentBridgeTests: XCTestCase {
    private let pendingIntentKey = "geopilot.pendingIntent.v1"

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: pendingIntentKey)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: pendingIntentKey)
        super.tearDown()
    }

    func testPendingIntentIsConsumedOnce() {
        GeoPilotIntentStore.enqueue(.openDevice)

        XCTAssertEqual(GeoPilotIntentStore.consume(), .openDevice)
        XCTAssertNil(GeoPilotIntentStore.consume())
    }

    func testURLSchemeParsesSupportedRoutes() throws {
        XCTAssertEqual(
            GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "geopilot://device"))),
            .openDevice
        )
        XCTAssertEqual(
            GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "geopilot://routes"))),
            .openSavedRoutes
        )
        XCTAssertEqual(
            GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "geopilot://stop"))),
            .stopSimulation
        )
        XCTAssertEqual(
            GeoPilotURLScheme.parse(
                try XCTUnwrap(
                    URL(string: "geopilot://location?lat=37.7955&lon=-122.3937&name=Ferry%20Building")
                )
            ),
            .setLocation(latitude: 37.7955, longitude: -122.3937, name: "Ferry Building")
        )
    }

    func testURLSchemeRejectsInvalidInput() throws {
        XCTAssertNil(GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "geopilot://location?lat=91&lon=0"))))
        XCTAssertNil(GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "geopilot://location?lat=37&lon=-181"))))
        XCTAssertNil(GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "geopilot://location?lat=37"))))
        XCTAssertNil(GeoPilotURLScheme.parse(try XCTUnwrap(URL(string: "https://geopilot.app/device"))))
    }
}
