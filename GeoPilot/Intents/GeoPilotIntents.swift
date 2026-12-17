import AppIntents
import Foundation

enum GeoPilotIntentError: LocalizedError, Sendable {
    case invalidCoordinates

    var errorDescription: String? {
        String(localized: "Latitude must be between -90 and 90, and longitude between -180 and 180.")
    }
}

struct OpenGeoPilotDeviceIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Device Setup"
    static let description = IntentDescription("Open GeoPilot to its Device setup screen.")
    static let supportedModes: IntentModes = .foreground

    func perform() async throws -> some IntentResult {
        GeoPilotIntentStore.enqueue(.openDevice)
        return .result()
    }
}

struct OpenGeoPilotSavedRoutesIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Saved Routes"
    static let description = IntentDescription("Open GeoPilot's saved route library.")
    static let supportedModes: IntentModes = .foreground

    func perform() async throws -> some IntentResult {
        GeoPilotIntentStore.enqueue(.openSavedRoutes)
        return .result()
    }
}

struct SetGeoPilotLocationIntent: AppIntent {
    static let title: LocalizedStringResource = "Set GeoPilot Location"
    static let description = IntentDescription("Open GeoPilot with a fixed location selected.")
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "Latitude", description: "Decimal degrees from -90 to 90.")
    var latitude: Double

    @Parameter(title: "Longitude", description: "Decimal degrees from -180 to 180.")
    var longitude: Double

    @Parameter(title: "Name", description: "Optional label for the location.")
    var name: String?

    func perform() async throws -> some IntentResult {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else {
            throw GeoPilotIntentError.invalidCoordinates
        }
        GeoPilotIntentStore.enqueue(
            .setLocation(latitude: latitude, longitude: longitude, name: name)
        )
        return .result()
    }
}

struct StopGeoPilotSimulationIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop GeoPilot Simulation"
    static let description = IntentDescription("Open GeoPilot and ask to restore the real location.")
    static let supportedModes: IntentModes = .foreground

    func perform() async throws -> some IntentResult {
        GeoPilotIntentStore.enqueue(.stopSimulation)
        return .result()
    }
}

struct GeoPilotAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenGeoPilotDeviceIntent(),
            phrases: ["Open device setup in \(.applicationName)"],
            shortTitle: "Open Device",
            systemImageName: "iphone"
        )
        AppShortcut(
            intent: OpenGeoPilotSavedRoutesIntent(),
            phrases: ["Open saved routes in \(.applicationName)"],
            shortTitle: "Saved Routes",
            systemImageName: "point.topleft.down.curvedto.point.bottomright.up"
        )
    }
}
