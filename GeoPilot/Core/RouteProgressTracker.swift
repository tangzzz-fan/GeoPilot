import CoreLocation
import Foundation

/// Advances a coordinate along a polyline. Kept free of UI and FFI dependencies so
/// route pacing and edge cases can be covered by unit tests.
struct RouteProgressTracker {
    let points: [CLLocationCoordinate2D]
    private let segmentLengths: [Double]
    let totalDistance: Double

    private(set) var segmentIndex = 0
    private(set) var segmentOffsetMeters = 0.0
    private(set) var traveledMeters = 0.0

    init(points: [CLLocationCoordinate2D]) {
        self.points = points
        var lengths: [Double] = []
        if points.count >= 2 {
            for index in 0..<(points.count - 1) {
                lengths.append(Self.distance(from: points[index], to: points[index + 1]))
            }
        }
        self.segmentLengths = lengths
        self.totalDistance = lengths.reduce(0, +)
    }

    var isFinished: Bool {
        points.count < 2 || segmentIndex >= points.count - 1
    }

    var progress: Double {
        guard totalDistance > 0 else { return points.isEmpty ? 0 : 1 }
        return min(1, max(0, traveledMeters / totalDistance))
    }

    var remainingDistance: Double {
        max(0, totalDistance - traveledMeters)
    }

    var currentCoordinate: CLLocationCoordinate2D? {
        guard let first = points.first else { return nil }
        guard points.count >= 2 else { return first }
        if segmentIndex >= points.count - 1 { return points.last }

        let start = points[segmentIndex]
        let end = points[segmentIndex + 1]
        let length = segmentLengths[segmentIndex]
        guard length >= 0.01 else { return end }

        let fraction = min(1, max(0, segmentOffsetMeters / length))
        return CLLocationCoordinate2D(
            latitude: start.latitude + (end.latitude - start.latitude) * fraction,
            longitude: start.longitude + (end.longitude - start.longitude) * fraction
        )
    }

    /// Moves forward along the route. Distances past the end are clamped.
    mutating func advance(by distanceMeters: Double) {
        guard points.count >= 2, distanceMeters > 0 else { return }

        var remaining = distanceMeters
        while remaining > 0 && segmentIndex < points.count - 1 {
            let length = segmentLengths[segmentIndex]
            if length < 0.01 {
                segmentIndex += 1
                segmentOffsetMeters = 0
                continue
            }

            let available = length - segmentOffsetMeters
            if remaining >= available {
                remaining -= available
                traveledMeters += available
                segmentIndex += 1
                segmentOffsetMeters = 0
            } else {
                segmentOffsetMeters += remaining
                traveledMeters += remaining
                remaining = 0
            }
        }
    }

    private static func distance(
        from start: CLLocationCoordinate2D,
        to end: CLLocationCoordinate2D
    ) -> Double {
        CLLocation(latitude: start.latitude, longitude: start.longitude)
            .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
    }
}
