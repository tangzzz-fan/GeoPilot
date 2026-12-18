import Foundation

struct LocationScenario: Codable, Equatable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var name: String
    var steps: [ScenarioStep]

    init(
        schemaVersion: Int = LocationScenario.currentSchemaVersion,
        name: String,
        steps: [ScenarioStep]
    ) {
        self.schemaVersion = schemaVersion
        self.name = name
        self.steps = steps
    }
}

enum ScenarioStep: Equatable, Codable {
    case setLocation(name: String?, latitude: Double, longitude: Double)
    case wait(seconds: Double)
    case route(name: String?, mode: MovementMode, speedMPS: Double?, points: [RoutePoint])
    case stopSimulation

    private enum StepType: String, Codable {
        case setLocation
        case wait
        case route
        case stop
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case name
        case latitude
        case longitude
        case seconds
        case mode
        case speedMPS
        case points
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(StepType.self, forKey: .type) {
        case .setLocation:
            self = .setLocation(
                name: try container.decodeIfPresent(String.self, forKey: .name),
                latitude: try container.decode(Double.self, forKey: .latitude),
                longitude: try container.decode(Double.self, forKey: .longitude)
            )
        case .wait:
            self = .wait(seconds: try container.decode(Double.self, forKey: .seconds))
        case .route:
            self = .route(
                name: try container.decodeIfPresent(String.self, forKey: .name),
                mode: try container.decode(MovementMode.self, forKey: .mode),
                speedMPS: try container.decodeIfPresent(Double.self, forKey: .speedMPS),
                points: try container.decode([RoutePoint].self, forKey: .points)
            )
        case .stop:
            self = .stopSimulation
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .setLocation(let name, let latitude, let longitude):
            try container.encode(StepType.setLocation, forKey: .type)
            try container.encodeIfPresent(name, forKey: .name)
            try container.encode(latitude, forKey: .latitude)
            try container.encode(longitude, forKey: .longitude)
        case .wait(let seconds):
            try container.encode(StepType.wait, forKey: .type)
            try container.encode(seconds, forKey: .seconds)
        case .route(let name, let mode, let speedMPS, let points):
            try container.encode(StepType.route, forKey: .type)
            try container.encodeIfPresent(name, forKey: .name)
            try container.encode(mode, forKey: .mode)
            try container.encodeIfPresent(speedMPS, forKey: .speedMPS)
            try container.encode(points, forKey: .points)
        case .stopSimulation:
            try container.encode(StepType.stop, forKey: .type)
        }
    }
}

enum ScenarioError: LocalizedError, Equatable {
    case invalidFormat
    case fileTooLarge
    case unsupportedSchemaVersion(Int)
    case emptyName
    case noSteps
    case tooManySteps(maximum: Int)
    case invalidCoordinate(step: Int)
    case invalidWait(step: Int)
    case invalidRoute(step: Int)
    case invalidSpeed(step: Int)

    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return String(localized: "The selected file is not a valid GeoPilot scenario.")
        case .fileTooLarge:
            return String(localized: "The scenario file is too large.")
        case .unsupportedSchemaVersion(let version):
            return String(
                localized: "error.scenario.unsupportedSchema",
                defaultValue: "Scenario schema version \(version) is not supported by this version of GeoPilot."
            )
        case .emptyName:
            return String(localized: "The scenario name can't be empty.")
        case .noSteps:
            return String(localized: "The scenario must contain at least one step.")
        case .tooManySteps(let maximum):
            return String(
                localized: "error.scenario.tooManySteps",
                defaultValue: "A scenario can contain at most \(maximum) steps."
            )
        case .invalidCoordinate(let step):
            return String(
                localized: "error.scenario.invalidCoordinate",
                defaultValue: "Step \(step) contains an invalid coordinate."
            )
        case .invalidWait(let step):
            return String(
                localized: "error.scenario.invalidWait",
                defaultValue: "Step \(step) has an invalid wait duration."
            )
        case .invalidRoute(let step):
            return String(
                localized: "error.scenario.invalidRoute",
                defaultValue: "Step \(step) has an invalid route."
            )
        case .invalidSpeed(let step):
            return String(
                localized: "error.scenario.invalidSpeed",
                defaultValue: "Step \(step) has an invalid route speed."
            )
        }
    }
}

enum ScenarioCodec {
    static let maximumFileSize = 2 * 1024 * 1024
    static let maximumStepCount = 100
    static let maximumRoutePointCount = 5_000
    static let minimumRouteSpeedMPS = 0.5
    static let maximumWaitSeconds = 3_600.0

    static func encode(_ scenario: LocationScenario) throws -> Data {
        try validate(scenario)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(scenario)
    }

    static func decode(_ data: Data) throws -> LocationScenario {
        guard data.count <= maximumFileSize else {
            throw ScenarioError.fileTooLarge
        }

        let scenario: LocationScenario
        do {
            scenario = try JSONDecoder().decode(LocationScenario.self, from: data)
        } catch {
            throw ScenarioError.invalidFormat
        }

        try validate(scenario)
        return scenario
    }

    static func validate(_ scenario: LocationScenario) throws {
        guard scenario.schemaVersion == LocationScenario.currentSchemaVersion else {
            throw ScenarioError.unsupportedSchemaVersion(scenario.schemaVersion)
        }
        guard !scenario.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ScenarioError.emptyName
        }
        guard !scenario.steps.isEmpty else {
            throw ScenarioError.noSteps
        }
        guard scenario.steps.count <= maximumStepCount else {
            throw ScenarioError.tooManySteps(maximum: maximumStepCount)
        }

        for (index, step) in scenario.steps.enumerated() {
            let stepNumber = index + 1
            switch step {
            case .setLocation(_, let latitude, let longitude):
                guard Self.isValidCoordinate(latitude: latitude, longitude: longitude) else {
                    throw ScenarioError.invalidCoordinate(step: stepNumber)
                }
            case .wait(let seconds):
                guard seconds.isFinite, seconds > 0, seconds <= maximumWaitSeconds else {
                    throw ScenarioError.invalidWait(step: stepNumber)
                }
            case .route(_, let mode, let speedMPS, let points):
                guard points.count >= 2, points.count <= maximumRoutePointCount else {
                    throw ScenarioError.invalidRoute(step: stepNumber)
                }
                guard points.allSatisfy({
                    Self.isValidCoordinate(latitude: $0.latitude, longitude: $0.longitude)
                }) else {
                    throw ScenarioError.invalidCoordinate(step: stepNumber)
                }
                if let speedMPS {
                    guard speedMPS.isFinite,
                          speedMPS >= minimumRouteSpeedMPS,
                          speedMPS <= mode.maxSpeedMPS else {
                        throw ScenarioError.invalidSpeed(step: stepNumber)
                    }
                }
            case .stopSimulation:
                break
            }
        }
    }

    private static func isValidCoordinate(latitude: Double, longitude: Double) -> Bool {
        latitude.isFinite
            && longitude.isFinite
            && (-90...90).contains(latitude)
            && (-180...180).contains(longitude)
    }
}
