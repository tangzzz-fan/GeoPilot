import CoreLocation
import XCTest
@testable import GeoPilot

final class BackupTests: XCTestCase {
    private let defaultsKeys = [
        "geopilot.favorites.v1",
        "geopilot.history.v1",
        "geopilot.routes.v1",
        "geopilot.unitSystem.v1",
        "geopilot.correctionMode.v1",
        "geopilot.followSimulatedLocation.v1",
        AppAppearance.defaultsKey,
    ]

    override func setUp() {
        super.setUp()
        defaultsKeys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }

    override func tearDown() {
        defaultsKeys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        super.tearDown()
    }

    func testBackupCodecRoundTrip() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let place = SavedPlace(
            name: "Ferry Building",
            subtitle: "Marketplace, San Francisco",
            latitude: 37.7955,
            longitude: -122.3937,
            isManualCoordinate: false,
            isFavorite: true,
            updatedAt: date
        )
        let route = SavedRoute(
            name: "Embarcadero",
            points: [
                RoutePoint(CLLocationCoordinate2D(latitude: 37.7955, longitude: -122.3937)),
                RoutePoint(CLLocationCoordinate2D(latitude: 37.8000, longitude: -122.4000)),
            ],
            mode: .cycling,
            speedMPS: 4.8,
            createdAt: date
        )
        let backup = AppBackup(
            schemaVersion: AppBackup.currentSchemaVersion,
            exportedAt: date,
            appVersion: "0.1.0 (1)",
            favorites: [place],
            history: [],
            savedRoutes: [route],
            settings: AppBackupSettings(
                unitSystem: .imperial,
                correctionMode: .forceGCJ02ToWGS84,
                followSimulatedLocation: false,
                appearance: .dark
            )
        )

        let encoded = try AppBackupCodec.encode(backup)
        let decoded = try AppBackupCodec.decode(encoded)

        XCTAssertEqual(decoded, backup)
        let json = String(decoding: encoded, as: UTF8.self)
        XCTAssertFalse(json.contains("pairingXML"))
        XCTAssertFalse(json.contains("altIrk"))
    }

    func testBackupCodecRejectsUnsupportedSchemaAndInvalidData() throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let future = AppBackup(
            schemaVersion: 99,
            exportedAt: date,
            appVersion: "9.0",
            favorites: [],
            history: [],
            savedRoutes: [],
            settings: AppBackupSettings(
                unitSystem: .metric,
                correctionMode: .automatic,
                followSimulatedLocation: true,
                appearance: .system
            )
        )
        let encoded = try AppBackupCodec.encode(future)
        XCTAssertThrowsError(try AppBackupCodec.decode(encoded)) { error in
            XCTAssertEqual(error as? BackupError, .unsupportedSchemaVersion(99))
        }
        XCTAssertThrowsError(try AppBackupCodec.decode(Data("not a backup".utf8))) { error in
            XCTAssertEqual(error as? BackupError, .invalidFormat)
        }
    }

    @MainActor
    func testEngineBackupAndRestoreRoundTrip() throws {
        let engine = LocationEngine(runRuntimeServices: false)
        let place = SavedPlace(
            name: "Ferry Building",
            subtitle: "Marketplace, San Francisco",
            latitude: 37.7955,
            longitude: -122.3937,
            isFavorite: true
        )
        engine.toggleFavorite(place)
        engine.history = [place]
        let route = try engine.saveRoute(
            points: [
                CLLocationCoordinate2D(latitude: 37.7955, longitude: -122.3937),
                CLLocationCoordinate2D(latitude: 37.8000, longitude: -122.4000),
            ],
            name: "Embarcadero",
            mode: .cycling,
            speedMPS: 4.8
        )
        engine.setUnitSystem(.imperial)
        engine.setCorrectionMode(.forceGCJ02ToWGS84)
        engine.setFollowSimulatedLocation(false)
        UserDefaults.standard.set(AppAppearance.dark.rawValue, forKey: AppAppearance.defaultsKey)

        let backup = engine.makeAppBackup()
        XCTAssertEqual(backup.favorites.count, 1)
        XCTAssertEqual(backup.history.count, 1)
        XCTAssertEqual(backup.savedRoutes.first?.id, route.id)
        XCTAssertEqual(backup.settings.appearance, .dark)

        let restored = LocationEngine(runRuntimeServices: false)
        try restored.restoreAppBackup(backup)

        XCTAssertEqual(restored.favorites.map(\.name), ["Ferry Building"])
        XCTAssertEqual(restored.history.map(\.name), ["Ferry Building"])
        XCTAssertEqual(restored.savedRoutes.map(\.id), [route.id])
        XCTAssertEqual(restored.unitSystem, .imperial)
        XCTAssertEqual(restored.correctionMode, .forceGCJ02ToWGS84)
        XCTAssertFalse(restored.followSimulatedLocation)
        XCTAssertEqual(UserDefaults.standard.string(forKey: AppAppearance.defaultsKey), AppAppearance.dark.rawValue)

        let reloaded = LocationEngine(runRuntimeServices: false)
        XCTAssertEqual(reloaded.favorites.map(\.name), ["Ferry Building"])
        XCTAssertEqual(reloaded.savedRoutes.map(\.id), [route.id])
        XCTAssertEqual(reloaded.unitSystem, .imperial)
        XCTAssertEqual(reloaded.correctionMode, .forceGCJ02ToWGS84)
        XCTAssertFalse(reloaded.followSimulatedLocation)
    }

    @MainActor
    func testRestoreRejectsUnsupportedSchema() {
        let engine = LocationEngine(runRuntimeServices: false)
        let backup = AppBackup(
            schemaVersion: 99,
            exportedAt: Date(),
            appVersion: "9.0",
            favorites: [],
            history: [],
            savedRoutes: [],
            settings: AppBackupSettings(
                unitSystem: .metric,
                correctionMode: .automatic,
                followSimulatedLocation: true,
                appearance: .system
            )
        )
        XCTAssertThrowsError(try engine.restoreAppBackup(backup)) { error in
            XCTAssertEqual(error as? BackupError, .unsupportedSchemaVersion(99))
        }
    }
}
