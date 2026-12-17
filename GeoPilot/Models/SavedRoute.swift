import CoreLocation
import Foundation

struct RoutePoint: Codable, Equatable, Hashable {
    var latitude: Double
    var longitude: Double

    init(_ coordinate: CLLocationCoordinate2D) {
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct SavedRoute: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var points: [RoutePoint]
    var mode: MovementMode
    var speedMPS: Double
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String,
        points: [RoutePoint],
        mode: MovementMode,
        speedMPS: Double,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.points = points
        self.mode = mode
        self.speedMPS = speedMPS
        self.createdAt = createdAt
    }

    init(
        id: UUID = UUID(),
        name: String,
        coordinates: [CLLocationCoordinate2D],
        mode: MovementMode,
        speedMPS: Double,
        createdAt: Date = Date()
    ) {
        self.init(
            id: id,
            name: name,
            points: coordinates.map(RoutePoint.init),
            mode: mode,
            speedMPS: speedMPS,
            createdAt: createdAt
        )
    }

    var coordinates: [CLLocationCoordinate2D] {
        points.map(\.coordinate)
    }

    var pointCount: Int {
        points.count
    }

    var totalDistanceMeters: Double {
        guard points.count > 1 else { return 0 }
        return zip(points, points.dropFirst()).reduce(0) { total, pair in
            let from = CLLocation(latitude: pair.0.latitude, longitude: pair.0.longitude)
            let to = CLLocation(latitude: pair.1.latitude, longitude: pair.1.longitude)
            return total + from.distance(from: to)
        }
    }
}

enum RouteLibraryError: LocalizedError, Equatable {
    case notEnoughPoints
    case tooManyPoints(maximum: Int)
    case routeActive
    case movementActive

    var errorDescription: String? {
        switch self {
        case .notEnoughPoints:
            return String(localized: "A saved route needs at least two points.")
        case .tooManyPoints(let maximum):
            return String(
                localized: "error.route.tooManyPoints",
                defaultValue: "This route has too many points to save (maximum \(maximum))."
            )
        case .routeActive:
            return String(localized: "Stop the active route before loading another saved route.")
        case .movementActive:
            return String(localized: "Close the joystick before loading a saved route.")
        }
    }
}
