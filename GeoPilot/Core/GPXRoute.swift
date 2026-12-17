import CoreLocation
import Foundation
import UniformTypeIdentifiers

struct GPXRoute {
    var name: String?
    var points: [CLLocationCoordinate2D]
}

enum GPXRouteError: LocalizedError {
    case fileTooLarge
    case invalidXML(String)
    case noRoutePoints
    case notEnoughPoints
    case routeActive

    var errorDescription: String? {
        switch self {
        case .fileTooLarge:
            return String(localized: "The GPX file is too large.")
        case .invalidXML(let message):
            return String(
                localized: "error.gpx.invalidXML",
                defaultValue: "The GPX file is not valid XML: \(message)"
            )
        case .noRoutePoints:
            return String(localized: "No route, track, or waypoint coordinates were found in the GPX file.")
        case .notEnoughPoints:
            return String(localized: "The GPX route needs at least two points.")
        case .routeActive:
            return String(localized: "Stop the active route before importing another GPX file.")
        }
    }
}

extension UTType {
    static let gpx = UTType(importedAs: "com.topografix.gpx")
}

enum GPXRouteCodec {
    static let maximumFileSize = 20 * 1024 * 1024

    static func parse(data: Data) throws -> GPXRoute {
        guard data.count <= maximumFileSize else {
            throw GPXRouteError.fileTooLarge
        }

        let delegate = GPXParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false

        guard parser.parse() else {
            throw GPXRouteError.invalidXML(parser.parserError?.localizedDescription ?? "Unknown XML error")
        }
        guard let route = delegate.resolvedRoute() else {
            throw GPXRouteError.noRoutePoints
        }
        guard route.points.count >= 2 else {
            throw GPXRouteError.notEnoughPoints
        }
        return route
    }

    static func encode(route: GPXRoute) -> String {
        let name = route.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let displayName = name.isEmpty ? "GeoPilot Route" : name
        let escapedName = escapeXML(displayName)

        var lines: [String] = [
            #"<?xml version="1.0" encoding="UTF-8"?>"#,
            #"<gpx version="1.1" creator="GeoPilot" xmlns="http://www.topografix.com/GPX/1/1">"#,
            "  <metadata>",
            "    <name>\(escapedName)</name>",
            "  </metadata>",
            "  <trk>",
            "    <name>\(escapedName)</name>",
            "    <trkseg>",
        ]

        for point in route.points {
            lines.append(String(
                format: "      <trkpt lat=\"%.7f\" lon=\"%.7f\"></trkpt>",
                point.latitude,
                point.longitude
            ))
        }

        lines.append(contentsOf: [
            "    </trkseg>",
            "  </trk>",
            "</gpx>",
        ])
        return lines.joined(separator: "\n") + "\n"
    }

    static func writeTemporaryFile(name: String?, points: [CLLocationCoordinate2D]) throws -> URL {
        guard points.count >= 2 else {
            throw GPXRouteError.notEnoughPoints
        }

        let route = GPXRoute(name: name, points: points)
        let xml = encode(route: route)
        let fileName = "\(safeFileName(name ?? "GeoPilot Route"))-\(timestamp()).gpx"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try xml.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func escapeXML(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func safeFileName(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let result = String(value.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "GeoPilot Route" : String(trimmed.prefix(60))
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }
}

private final class GPXParserDelegate: NSObject, XMLParserDelegate {
    private enum ContainerKind {
        case route
        case track
    }

    private struct Candidate {
        let kind: ContainerKind
        let name: String?
        let points: [CLLocationCoordinate2D]
    }

    private var candidates: [Candidate] = []
    private var waypoints: [CLLocationCoordinate2D] = []
    private var depth = 0
    private var currentKind: ContainerKind?
    private var containerDepth = 0
    private var currentName = ""
    private var currentPoints: [CLLocationCoordinate2D] = []
    private var isReadingName = false
    private var nameBuffer = ""

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        depth += 1
        let element = localName(elementName)

        if currentKind == nil {
            if element == "rte" {
                currentKind = .route
                containerDepth = depth
                currentName = ""
                currentPoints = []
            } else if element == "trk" {
                currentKind = .track
                containerDepth = depth
                currentName = ""
                currentPoints = []
            } else if element == "wpt", let coordinate = coordinate(from: attributeDict) {
                waypoints.append(coordinate)
            }
            return
        }

        if element == "name", !isReadingName {
            isReadingName = true
            nameBuffer = ""
        } else if (currentKind == .route && element == "rtept")
                    || (currentKind == .track && element == "trkpt"),
                  let coordinate = coordinate(from: attributeDict) {
            currentPoints.append(coordinate)
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isReadingName {
            nameBuffer += string
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let element = localName(elementName)

        if isReadingName, element == "name" {
            isReadingName = false
            let trimmed = nameBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                currentName = trimmed
            }
        }

        if let kind = currentKind,
           depth == containerDepth,
           element == (kind == .route ? "rte" : "trk") {
            let trimmed = currentName.trimmingCharacters(in: .whitespacesAndNewlines)
            candidates.append(Candidate(
                kind: kind,
                name: trimmed.isEmpty ? nil : trimmed,
                points: currentPoints
            ))
            currentKind = nil
            currentName = ""
            currentPoints = []
            isReadingName = false
        }

        depth -= 1
    }

    func resolvedRoute() -> GPXRoute? {
        if let route = candidates.first(where: { $0.kind == .route && $0.points.count >= 2 }) {
            return GPXRoute(name: route.name, points: route.points)
        }
        if let track = candidates.first(where: { $0.kind == .track && $0.points.count >= 2 }) {
            return GPXRoute(name: track.name, points: track.points)
        }
        if waypoints.count >= 2 {
            return GPXRoute(name: nil, points: waypoints)
        }
        if let candidate = candidates.first(where: { !$0.points.isEmpty }) {
            return GPXRoute(name: candidate.name, points: candidate.points)
        }
        return nil
    }

    private func localName(_ elementName: String) -> String {
        elementName.split(separator: ":").last.map(String.init) ?? elementName
    }

    private func coordinate(from attributes: [String: String]) -> CLLocationCoordinate2D? {
        guard let latitudeText = attributes["lat"],
              let longitudeText = attributes["lon"],
              let latitude = Double(latitudeText),
              let longitude = Double(longitudeText),
              (-90...90).contains(latitude),
              (-180...180).contains(longitude) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
