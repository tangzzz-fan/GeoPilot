import CoreLocation

@MainActor
protocol ScenarioDriving: AnyObject {
    var isSimulationActive: Bool { get }
    var activeSimulatedCoordinate: CLLocationCoordinate2D? { get }

    func prepareForScenario() async throws
    func setFixedLocation(name: String?, latitude: Double, longitude: Double) async throws
    func wait(seconds: Double) async throws
    func playRoute(
        name: String?,
        mode: MovementMode,
        speedMPS: Double?,
        points: [RoutePoint]
    ) async throws
    func stopSimulation() async throws
}
