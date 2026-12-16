/// Abstraction over the native DVT location session so simulation state management
/// can be exercised in unit tests without a paired physical device.
protocol LocationSession: Sendable {
    var isAlive: Bool { get }
    func setLocation(latitude: Double, longitude: Double) async throws
    func clearLocation() async throws
    func disconnect()
}
