import SwiftUI

@main
struct GeoPilotApp: App {
    @State private var engine = LocationEngine()
    @AppStorage("geopilot.appearance.v1") private var appearanceRaw = AppAppearance.system.rawValue

    var body: some Scene {
        WindowGroup {
            MainMapView()
                .environment(engine)
                .preferredColorScheme(AppAppearance(rawValue: appearanceRaw)?.colorScheme)
        }
    }
}
