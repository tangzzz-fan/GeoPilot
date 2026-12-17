import CoreLocation
import Foundation
import MapKit

enum MovementMode: String, CaseIterable, Identifiable, Codable {
    case walking
    case cycling
    case driving

    var id: String { rawValue }

    var title: String {
        switch self {
        case .walking: return String(localized: "Walking")
        case .cycling: return String(localized: "Cycling")
        case .driving: return String(localized: "Driving")
        }
    }

    var systemImage: String {
        switch self {
        case .walking: return "figure.walk"
        case .cycling: return "bicycle"
        case .driving: return "car.fill"
        }
    }

    /// Default cruising speed in m/s
    var defaultSpeedMPS: Double {
        switch self {
        case .walking: return 1.45   // ~5.2 km/h
        case .cycling: return 4.8    // ~17.3 km/h
        case .driving: return 13.9   // ~50 km/h
        }
    }

    var maxSpeedMPS: Double {
        switch self {
        case .walking: return 3.5    // ~12.6 km/h
        case .cycling: return 10.0   // ~36 km/h
        case .driving: return 33.3   // ~120 km/h
        }
    }

    var mkTransportType: MKDirectionsTransportType {
        switch self {
        case .walking: return .walking
        case .cycling: return .walking // Fallback when cycling directions unavailable
        case .driving: return .automobile
        }
    }
}

enum CoordinateCorrectionMode: String, CaseIterable, Identifiable, Codable {
    case automatic
    case off
    case forceGCJ02ToWGS84

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return String(localized: "Automatic (Mainland China)")
        case .off: return String(localized: "Off (Raw Coordinates)")
        case .forceGCJ02ToWGS84: return String(localized: "Force GCJ-02 -> WGS-84")
        }
    }
}

enum UnitSystem: String, CaseIterable, Identifiable, Codable {
    case metric
    case imperial

    var id: String { rawValue }

    var title: String {
        switch self {
        case .metric: return String(localized: "Kilometres (km/h)")
        case .imperial: return String(localized: "Miles (mph)")
        }
    }

    func formatSpeed(mps: Double) -> String {
        switch self {
        case .metric:
            return String(format: "%.1f km/h", mps * 3.6)
        case .imperial:
            return String(format: "%.1f mph", mps * 2.23694)
        }
    }

    func formatDistance(meters: Double) -> String {
        switch self {
        case .metric:
            if meters < 1000 {
                return "\(Int(meters.rounded())) m"
            }
            return String(format: "%.2f km", meters / 1000.0)
        case .imperial:
            let miles = meters / 1609.344
            if miles < 0.25 {
                let yards = meters * 1.09361
                return "\(Int(yards.rounded())) yd"
            }
            return String(format: "%.2f mi", miles)
        }
    }
}

struct SavedPlace: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var subtitle: String
    var latitude: Double
    var longitude: Double
    var isManualCoordinate: Bool = false
    var isFavorite: Bool = false
    var updatedAt: Date = Date()

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct PairingIdentity: Codable, Equatable {
    var hostName: String
    var identifier: String
    var altIrkHex: String
    var pairingXML: String
    var pairedDeviceName: String?
    var pairedAt: Date?

    var isPaired: Bool {
        pairedAt != nil
    }
}

struct DiscoveredDevice: Identifiable, Equatable, Hashable {
    var id: String { "\(serviceName)@\(host):\(port)" }
    var serviceName: String
    var host: String
    var port: UInt16
}

enum SessionStatus: Equatable {
    case disconnected
    case connecting(String)
    case connectedFixed(CLLocationCoordinate2D)
    case connectedJoystick(CLLocationCoordinate2D)
    case connectedRoute(CLLocationCoordinate2D, MovementMode, isPaused: Bool)
    case restoring
    case error(String)

    var shortLabel: String {
        switch self {
        case .disconnected: return String(localized: "Not Connected")
        case .connecting(let msg): return msg
        case .connectedFixed: return String(localized: "Fixed Location Active")
        case .connectedJoystick: return String(localized: "Joystick Active")
        case .connectedRoute(_, let mode, let paused):
            if paused {
                return String(
                    localized: "session.route.paused",
                    defaultValue: "\(mode.title) Paused"
                )
            }
            return String(
                localized: "session.route.active",
                defaultValue: "\(mode.title) Active"
            )
        case .restoring: return String(localized: "Restoring Real Location...")
        case .error(let msg):
            return String(localized: "session.error", defaultValue: "Error: \(msg)")
        }
    }

    static func == (lhs: SessionStatus, rhs: SessionStatus) -> Bool {
        lhs.shortLabel == rhs.shortLabel
    }
}
