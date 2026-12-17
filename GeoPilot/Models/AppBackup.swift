import Foundation

struct AppBackup: Codable, Equatable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var exportedAt: Date
    var appVersion: String
    var favorites: [SavedPlace]
    var history: [SavedPlace]
    var savedRoutes: [SavedRoute]
    var settings: AppBackupSettings
}

struct AppBackupSettings: Codable, Equatable {
    var unitSystem: UnitSystem
    var correctionMode: CoordinateCorrectionMode
    var followSimulatedLocation: Bool
    var appearance: AppAppearance
}

enum BackupError: LocalizedError, Equatable {
    case invalidFormat
    case fileTooLarge
    case unsupportedSchemaVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return String(localized: "The selected file is not a valid GeoPilot backup.")
        case .fileTooLarge:
            return String(localized: "The backup file is too large.")
        case .unsupportedSchemaVersion(let version):
            return String(
                localized: "error.backup.unsupportedSchema",
                defaultValue: "Backup schema version \(version) is not supported by this version of GeoPilot."
            )
        }
    }
}

enum AppBackupCodec {
    static let maximumFileSize = 20 * 1024 * 1024

    static func encode(_ backup: AppBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> AppBackup {
        guard data.count <= maximumFileSize else {
            throw BackupError.fileTooLarge
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let backup: AppBackup
        do {
            backup = try decoder.decode(AppBackup.self, from: data)
        } catch {
            throw BackupError.invalidFormat
        }

        guard backup.schemaVersion == AppBackup.currentSchemaVersion else {
            throw BackupError.unsupportedSchemaVersion(backup.schemaVersion)
        }
        return backup
    }

    static func writeTemporaryFile(_ backup: AppBackup) throws -> URL {
        let data = try encode(backup)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GeoPilot-Backup-\(formatter.string(from: Date())).json")
        try data.write(to: url, options: .atomic)
        return url
    }
}
