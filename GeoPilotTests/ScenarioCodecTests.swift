import CoreLocation
import XCTest
@testable import GeoPilot

final class ScenarioCodecTests: XCTestCase {
    func testDecodesScenarioWithAllStepTypes() throws {
        let json = """
        {
          "schemaVersion": 1,
          "name": "Ferry Building Walk",
          "steps": [
            {
              "type": "setLocation",
              "name": "Ferry Building",
              "latitude": 37.7955,
              "longitude": -122.3937
            },
            { "type": "wait", "seconds": 1.5 },
            {
              "type": "route",
              "name": "Embarcadero",
              "mode": "walking",
              "speedMPS": 1.4,
              "points": [
                { "latitude": 37.7955, "longitude": -122.3937 },
                { "latitude": 37.8000, "longitude": -122.4000 }
              ]
            },
            { "type": "stop" }
          ]
        }
        """

        let scenario = try ScenarioCodec.decode(Data(json.utf8))

        XCTAssertEqual(scenario.schemaVersion, LocationScenario.currentSchemaVersion)
        XCTAssertEqual(scenario.name, "Ferry Building Walk")
        XCTAssertEqual(scenario.steps.count, 4)
        XCTAssertEqual(
            scenario.steps[0],
            .setLocation(name: "Ferry Building", latitude: 37.7955, longitude: -122.3937)
        )
        XCTAssertEqual(scenario.steps[1], .wait(seconds: 1.5))
        XCTAssertEqual(
            scenario.steps[2],
            .route(
                name: "Embarcadero",
                mode: .walking,
                speedMPS: 1.4,
                points: [
                    RoutePoint(CLLocationCoordinate2D(latitude: 37.7955, longitude: -122.3937)),
                    RoutePoint(CLLocationCoordinate2D(latitude: 37.8000, longitude: -122.4000)),
                ]
            )
        )
        XCTAssertEqual(scenario.steps[3], .stopSimulation)
    }

    func testScenarioRoundTripAndOptionalFields() throws {
        let scenario = LocationScenario(
            name: "Minimal",
            steps: [
                .setLocation(name: nil, latitude: 1, longitude: 2),
                .route(
                    name: nil,
                    mode: .cycling,
                    speedMPS: nil,
                    points: [
                        RoutePoint(CLLocationCoordinate2D(latitude: 1, longitude: 2)),
                        RoutePoint(CLLocationCoordinate2D(latitude: 3, longitude: 4)),
                    ]
                ),
            ]
        )

        let data = try ScenarioCodec.encode(scenario)
        let decoded = try ScenarioCodec.decode(data)

        XCTAssertEqual(decoded, scenario)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let steps = try XCTUnwrap(object["steps"] as? [[String: Any]])
        XCTAssertEqual(steps[0]["type"] as? String, "setLocation")
        XCTAssertEqual(steps[1]["type"] as? String, "route")
        XCTAssertNil(steps[1]["speedMPS"])
    }

    func testRejectsUnsupportedSchemaVersion() {
        let json = #"{"schemaVersion":2,"name":"Future","steps":[{"type":"stop"}]}"#

        XCTAssertThrowsError(try ScenarioCodec.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .unsupportedSchemaVersion(2))
        }
    }

    func testRejectsInvalidFormatAndOversizedFiles() {
        XCTAssertThrowsError(try ScenarioCodec.decode(Data("not json".utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .invalidFormat)
        }

        let oversized = Data(repeating: 0, count: ScenarioCodec.maximumFileSize + 1)
        XCTAssertThrowsError(try ScenarioCodec.decode(oversized)) { error in
            XCTAssertEqual(error as? ScenarioError, .fileTooLarge)
        }
    }

    func testRejectsEmptyNameAndEmptySteps() {
        let blankName = #"{"schemaVersion":1,"name":"   ","steps":[{"type":"stop"}]}"#
        XCTAssertThrowsError(try ScenarioCodec.decode(Data(blankName.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .emptyName)
        }

        let noSteps = #"{"schemaVersion":1,"name":"Empty","steps":[]}"#
        XCTAssertThrowsError(try ScenarioCodec.decode(Data(noSteps.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .noSteps)
        }
    }

    func testRejectsInvalidCoordinate() {
        let json = """
        {"schemaVersion":1,"name":"Bad coordinate","steps":[
          {"type":"setLocation","latitude":91,"longitude":2}
        ]}
        """

        XCTAssertThrowsError(try ScenarioCodec.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .invalidCoordinate(step: 1))
        }
    }

    func testRejectsInvalidWait() {
        let json = #"{"schemaVersion":1,"name":"Bad wait","steps":[{"type":"wait","seconds":0}]}"#

        XCTAssertThrowsError(try ScenarioCodec.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .invalidWait(step: 1))
        }
    }

    func testRejectsInvalidRoute() {
        let json = """
        {"schemaVersion":1,"name":"Bad route","steps":[
          {"type":"route","mode":"walking","points":[{"latitude":1,"longitude":2}]}
        ]}
        """

        XCTAssertThrowsError(try ScenarioCodec.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .invalidRoute(step: 1))
        }
    }

    func testRejectsInvalidRouteSpeed() {
        let json = """
        {"schemaVersion":1,"name":"Bad speed","steps":[
          {"type":"route","mode":"walking","speedMPS":0.1,"points":[
            {"latitude":1,"longitude":2},{"latitude":3,"longitude":4}
          ]}
        ]}
        """

        XCTAssertThrowsError(try ScenarioCodec.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .invalidSpeed(step: 1))
        }
    }

    func testRejectsTooManySteps() {
        let rawSteps = Array(repeating: #"{"type":"wait","seconds":1}"#, count: 101).joined(separator: ",")
        let json = "{\"schemaVersion\":1,\"name\":\"Long\",\"steps\":[\(rawSteps)]}"

        XCTAssertThrowsError(try ScenarioCodec.decode(Data(json.utf8))) { error in
            XCTAssertEqual(error as? ScenarioError, .tooManySteps(maximum: 100))
        }
    }

    func testRejectsTooManyRoutePoints() {
        let points = (0...ScenarioCodec.maximumRoutePointCount).map { index in
            RoutePoint(CLLocationCoordinate2D(latitude: 1, longitude: Double(index % 10)))
        }
        let scenario = LocationScenario(
            name: "Too many points",
            steps: [
                .route(name: nil, mode: .walking, speedMPS: nil, points: points),
            ]
        )

        XCTAssertThrowsError(try ScenarioCodec.validate(scenario)) { error in
            XCTAssertEqual(error as? ScenarioError, .invalidRoute(step: 1))
        }
    }

    func testRepositoryExampleScenarioIsValid() throws {
        let repositoryRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = repositoryRoot
            .appendingPathComponent("docs/examples/ferry-building-walk.json")

        let scenario = try ScenarioCodec.decode(Data(contentsOf: url))

        XCTAssertEqual(scenario.name, "Ferry Building Walk")
        XCTAssertEqual(scenario.steps.count, 4)
    }
}
