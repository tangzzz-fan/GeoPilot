import CoreLocation
import XCTest
@testable import GeoPilot

final class ScenarioReportTests: XCTestCase {
    func testReportRoundTripsThroughCodec() throws {
        let startedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let finishedAt = Date(timeIntervalSince1970: 1_700_000_010)
        let stepFinishedAt = Date(timeIntervalSince1970: 1_700_000_005)
        let report = ScenarioRunReport(
            scenarioName: "Ferry Building",
            startedAt: startedAt,
            finishedAt: finishedAt,
            status: .failed,
            message: "Step 2 failed.",
            steps: [
                ScenarioStepResult(
                    index: 0,
                    step: .setLocation(name: "Ferry Building", latitude: 37.7955, longitude: -122.3937),
                    status: .completed,
                    startedAt: startedAt,
                    finishedAt: stepFinishedAt,
                    message: nil
                ),
                ScenarioStepResult(
                    index: 1,
                    step: .wait(seconds: 2),
                    status: .failed,
                    startedAt: stepFinishedAt,
                    finishedAt: finishedAt,
                    message: "Step 2 failed."
                ),
            ],
            finalSimulationActive: true,
            finalLatitude: 37.7955,
            finalLongitude: -122.3937
        )

        let data = try ScenarioReportCodec.encode(report)
        let decoded = try ScenarioReportCodec.decode(data)

        XCTAssertEqual(decoded, report)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["schemaVersion"] as? Int, ScenarioRunReport.currentSchemaVersion)
    }

    func testReportCodecWritesTemporaryFile() throws {
        let report = ScenarioRunReport(
            scenarioName: "Bad/Name",
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            finishedAt: Date(timeIntervalSince1970: 1_700_000_001),
            status: .completed,
            message: nil,
            steps: [],
            finalSimulationActive: false,
            finalLatitude: nil,
            finalLongitude: nil
        )

        let url = try ScenarioReportCodec.writeTemporaryFile(report)
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertEqual(url.pathExtension, "json")
        XCTAssertTrue(url.lastPathComponent.hasPrefix("GeoPilot-Scenario-"))
        XCTAssertEqual(
            try ScenarioReportCodec.decode(Data(contentsOf: url)),
            report
        )
    }
}
