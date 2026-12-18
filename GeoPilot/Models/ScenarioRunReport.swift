import Foundation

enum ScenarioRunStatus: String, Codable, Equatable {
    case completed
    case failed
    case cancelled
}

enum ScenarioStepStatus: String, Codable, Equatable {
    case completed
    case failed
    case cancelled
    case skipped
}

struct ScenarioStepResult: Codable, Equatable {
    var index: Int
    var step: ScenarioStep
    var status: ScenarioStepStatus
    var startedAt: Date?
    var finishedAt: Date?
    var message: String?

    init(
        index: Int,
        step: ScenarioStep,
        status: ScenarioStepStatus = .skipped,
        startedAt: Date? = nil,
        finishedAt: Date? = nil,
        message: String? = nil
    ) {
        self.index = index
        self.step = step
        self.status = status
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.message = message
    }
}

struct ScenarioRunReport: Codable, Equatable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var scenarioName: String
    var startedAt: Date
    var finishedAt: Date
    var status: ScenarioRunStatus
    var message: String?
    var steps: [ScenarioStepResult]
    var finalSimulationActive: Bool
    var finalLatitude: Double?
    var finalLongitude: Double?

    init(
        schemaVersion: Int = ScenarioRunReport.currentSchemaVersion,
        scenarioName: String,
        startedAt: Date,
        finishedAt: Date,
        status: ScenarioRunStatus,
        message: String? = nil,
        steps: [ScenarioStepResult],
        finalSimulationActive: Bool,
        finalLatitude: Double?,
        finalLongitude: Double?
    ) {
        self.schemaVersion = schemaVersion
        self.scenarioName = scenarioName
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.status = status
        self.message = message
        self.steps = steps
        self.finalSimulationActive = finalSimulationActive
        self.finalLatitude = finalLatitude
        self.finalLongitude = finalLongitude
    }
}

enum ScenarioReportCodec {
    static func encode(_ report: ScenarioRunReport) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(makeDateFormatter().string(from: date))
        }
        return try encoder.encode(report)
    }

    static func decode(_ data: Data) throws -> ScenarioRunReport {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            guard let date = makeDateFormatter().date(from: value) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "Invalid ISO 8601 date: \(value)"
                )
            }
            return date
        }
        return try decoder.decode(ScenarioRunReport.self, from: data)
    }

    static func writeTemporaryFile(_ report: ScenarioRunReport) throws -> URL {
        let data = try encode(report)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let safeName = sanitizedFileName(report.scenarioName)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "GeoPilot-Scenario-\(safeName)-\(formatter.string(from: report.finishedAt)).json"
            )
        try data.write(to: url, options: .atomic)
        return url
    }

    private static func makeDateFormatter() -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }

    private static func sanitizedFileName(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let result = String(value.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Scenario" : String(trimmed.prefix(40))
    }
}
