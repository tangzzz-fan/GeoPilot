import Foundation

enum ConnectionHealthLevel: String, Equatable, Sendable {
    case ok
    case info
    case warning
    case error

    var title: String {
        switch self {
        case .ok: return String(localized: "Healthy")
        case .info: return String(localized: "Idle")
        case .warning: return String(localized: "Needs attention")
        case .error: return String(localized: "Error")
        }
    }

    var systemImage: String {
        switch self {
        case .ok: return "checkmark.circle.fill"
        case .info: return "info.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
}

struct ConnectionHealthItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let level: ConnectionHealthLevel
    let detail: String
}

struct ConnectionHealthReport: Equatable, Sendable {
    let generatedAt: Date
    let overall: ConnectionHealthLevel
    let items: [ConnectionHealthItem]

    init(generatedAt: Date, items: [ConnectionHealthItem]) {
        self.generatedAt = generatedAt
        self.items = items
        self.overall = Self.overallLevel(for: items)
    }

    static func overallLevel(for items: [ConnectionHealthItem]) -> ConnectionHealthLevel {
        if items.contains(where: { $0.level == .error }) {
            return .error
        }
        if items.contains(where: { $0.level == .warning }) {
            return .warning
        }
        if items.contains(where: { $0.level == .ok }) {
            return .ok
        }
        return .info
    }
}
