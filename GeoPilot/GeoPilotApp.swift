import SwiftUI

@main
struct GeoPilotApp: App {
    @State private var engine = LocationEngine()

    var body: some Scene {
        WindowGroup {
            MainMapView()
                .environment(engine)
        }
    }
}
