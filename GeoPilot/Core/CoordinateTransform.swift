import CoreLocation
import Foundation

/// GCJ-02 <-> WGS-84 coordinate conversion for Mainland China compatibility.
/// Apple Maps in Mainland China renders GCJ-02 coordinates, while CoreLocation
/// simulation expects WGS-84. We keep the displayed map pin untouched and convert
/// only the coordinate transmitted to DVT LocationSimulation when enabled.
enum CoordinateTransform {
    private static let a: Double = 6378245.0
    private static let ee: Double = 0.00669342162296594323

    static func isInMainlandChina(_ coord: CLLocationCoordinate2D) -> Bool {
        let lat = coord.latitude
        let lon = coord.longitude
        return lon >= 72.004 && lon <= 137.8347 && lat >= 0.8293 && lat <= 55.8271
    }

    static func prepareForSimulation(
        _ coord: CLLocationCoordinate2D,
        mode: CoordinateCorrectionMode,
        isManualCoordinate: Bool
    ) -> CLLocationCoordinate2D {
        switch mode {
        case .off:
            return coord
        case .automatic:
            if isManualCoordinate || !isInMainlandChina(coord) {
                return coord
            }
            return gcj02ToWGS84(coord)
        case .forceGCJ02ToWGS84:
            return gcj02ToWGS84(coord)
        }
    }

    static func gcj02ToWGS84(_ gcj: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        let delta = deltaOffset(lat: gcj.latitude, lon: gcj.longitude)
        return CLLocationCoordinate2D(
            latitude: gcj.latitude - delta.latitude,
            longitude: gcj.longitude - delta.longitude
        )
    }

    static func wgs84ToGCJ02(_ wgs: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        if !isInMainlandChina(wgs) { return wgs }
        let delta = deltaOffset(lat: wgs.latitude, lon: wgs.longitude)
        return CLLocationCoordinate2D(
            latitude: wgs.latitude + delta.latitude,
            longitude: wgs.longitude + delta.longitude
        )
    }

    private static func deltaOffset(lat: Double, lon: Double) -> (latitude: Double, longitude: Double) {
        var dLat = transformLat(x: lon - 105.0, y: lat - 35.0)
        var dLon = transformLon(x: lon - 105.0, y: lat - 35.0)
        let radLat = lat / 180.0 * .pi
        var magic = sin(radLat)
        magic = 1 - ee * magic * magic
        let sqrtMagic = sqrt(magic)
        dLat = (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * .pi)
        dLon = (dLon * 180.0) / (a / sqrtMagic * cos(radLat) * .pi)
        return (dLat, dLon)
    }

    private static func transformLat(x: Double, y: Double) -> Double {
        var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
        ret += (20.0 * sin(y * .pi) + 40.0 * sin(y / 3.0 * .pi)) * 2.0 / 3.0
        ret += (160.0 * sin(y / 12.0 * .pi) + 320.0 * sin(y * .pi / 30.0)) * 2.0 / 3.0
        return ret
    }

    private static func transformLon(x: Double, y: Double) -> Double {
        var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
        ret += (20.0 * sin(x * .pi) + 40.0 * sin(x / 3.0 * .pi)) * 2.0 / 3.0
        ret += (150.0 * sin(x / 12.0 * .pi) + 300.0 * sin(x / 30.0 * .pi)) * 2.0 / 3.0
        return ret
    }
}
