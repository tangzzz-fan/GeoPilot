import Foundation

enum GeoPilotIntentRequest: Codable, Equatable {
    case openDevice
    case openSavedRoutes
    case setLocation(latitude: Double, longitude: Double, name: String?)
    case stopSimulation
}

enum GeoPilotIntentStore {
    static let notification = Notification.Name("dev.geopilot.pendingIntent")

    private static let defaultsKey = "geopilot.pendingIntent.v1"

    static func enqueue(_ request: GeoPilotIntentRequest) {
        guard let data = try? JSONEncoder().encode(request) else { return }
        UserDefaults.standard.set(data, forKey: defaultsKey)
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: notification, object: nil)
        }
    }

    static func consume() -> GeoPilotIntentRequest? {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey) else { return nil }
        UserDefaults.standard.removeObject(forKey: defaultsKey)
        return try? JSONDecoder().decode(GeoPilotIntentRequest.self, from: data)
    }
}

enum GeoPilotURLScheme {
    static func parse(_ url: URL) -> GeoPilotIntentRequest? {
        guard url.scheme?.lowercased() == "geopilot" else { return nil }

        switch url.host?.lowercased() {
        case "device":
            return .openDevice
        case "routes":
            return .openSavedRoutes
        case "stop":
            return .stopSimulation
        case "location":
            guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  let latitudeValue = components.value(named: "lat"),
                  let longitudeValue = components.value(named: "lon"),
                  let latitude = Double(latitudeValue),
                  let longitude = Double(longitudeValue),
                  (-90...90).contains(latitude),
                  (-180...180).contains(longitude) else {
                return nil
            }

            var name: String?
            if let rawName = components.value(named: "name") {
                let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
                name = trimmed.isEmpty ? nil : trimmed
            }
            return .setLocation(latitude: latitude, longitude: longitude, name: name)
        default:
            return nil
        }
    }
}

private extension URLComponents {
    func value(named name: String) -> String? {
        queryItems?.first(where: { $0.name == name })?.value
    }
}
