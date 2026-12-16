import Foundation
import XCTest
@testable import GeoPilot

final class ConnectionHealthTests: XCTestCase {
    func testOverallLevelPrioritizesErrors() {
        let ok = ConnectionHealthItem(id: "ok", title: "OK", level: .ok, detail: "")
        let info = ConnectionHealthItem(id: "info", title: "Info", level: .info, detail: "")
        let warning = ConnectionHealthItem(id: "warning", title: "Warning", level: .warning, detail: "")
        let error = ConnectionHealthItem(id: "error", title: "Error", level: .error, detail: "")

        XCTAssertEqual(ConnectionHealthReport.overallLevel(for: [error, warning, ok]), .error)
        XCTAssertEqual(ConnectionHealthReport.overallLevel(for: [warning, ok]), .warning)
        XCTAssertEqual(ConnectionHealthReport.overallLevel(for: [ok, info]), .ok)
        XCTAssertEqual(ConnectionHealthReport.overallLevel(for: [info]), .info)
    }

    func testDiagnosticsExporterWritesTemporaryFile() throws {
        let url = try DiagnosticsExporter.writeTemporaryFile(text: "diagnostic text")
        defer { try? FileManager.default.removeItem(at: url) }

        XCTAssertEqual(url.pathExtension, "txt")
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "diagnostic text")
    }

    @MainActor
    func testHealthReportFlagsActiveSimulationWithoutLiveSession() async throws {
        let engine = LocationEngine(runRuntimeServices: false)
        let session = FakeLocationSession()
        engine.session = session
        await engine.startOrUpdateFixedLocation(
            place: SavedPlace(name: "Start", subtitle: "", latitude: 1, longitude: 2)
        )
        session.setAlive(false)

        let report = engine.makeConnectionHealthReport()

        XCTAssertEqual(report.overall, .error)
        let sessionItem = try XCTUnwrap(report.items.first { $0.id == "session" })
        XCTAssertEqual(sessionItem.level, .error)
    }

    @MainActor
    func testDiagnosticsReportExcludesPairingSecrets() {
        let engine = LocationEngine(runRuntimeServices: false)
        engine.pairingIdentity = PairingIdentity(
            hostName: "GeoPilot",
            identifier: "test-identifier",
            altIrkHex: "SECRET_IRK_HEX",
            pairingXML: "<pairing>SECRET_PAIRING_XML</pairing>",
            pairedDeviceName: "Test iPhone",
            pairedAt: Date()
        )
        engine.log("diagnostic line")

        let report = engine.makeConnectionHealthReport()
        let pairingItem = report.items.first { $0.id == "pairing" }
        XCTAssertEqual(pairingItem?.level, .ok)

        let text = engine.makeDiagnosticsReportText()
        XCTAssertTrue(text.contains("GeoPilot Diagnostics Report"))
        XCTAssertTrue(text.contains("diagnostic line"))
        XCTAssertTrue(text.contains("Test iPhone"))
        XCTAssertFalse(text.contains("SECRET_IRK_HEX"))
        XCTAssertFalse(text.contains("SECRET_PAIRING_XML"))
        XCTAssertTrue(text.contains("Pairing keys, pairing XML"))
    }
}
