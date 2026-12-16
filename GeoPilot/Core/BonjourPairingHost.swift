import Foundation
import UserNotifications

/// Advertises `_remotepairing-pairable-host._tcp` via Bonjour so iOS 27+ Settings ->
/// Privacy & Security -> Developer Mode displays "Pair with GeoPilot" and connects
/// to our Rust `PairableHost` TCP listener.
final class BonjourPairingHost: NSObject, NetServiceDelegate {
    private var netService: NetService?
    private var listener: GeoPilotPairingListenerHandle?

    var onPublished: ((UInt16) -> Void)?
    var onPublishError: ((String) -> Void)?

    func start(
        identity: PairingIdentity,
        txtRecords: [String: String],
        onPin: @escaping (String) -> Void,
        onDone: @escaping (Result<(pairingXML: String, peerName: String), Error>) -> Void
    ) throws {
        stop()

        let handle = try GeoPilotPairingListenerHandle(
            hostName: identity.hostName,
            pairingXML: identity.pairingXML,
            altIrkHex: identity.altIrkHex,
            onPin: { pin in
                Self.postPinNotification(pin: pin)
                onPin(pin)
            },
            onDone: { [weak self] result in
                self?.stop()
                onDone(result)
            }
        )
        self.listener = handle

        let port = handle.port
        let service = NetService(
            domain: "local.",
            type: "_remotepairing-pairable-host._tcp.",
            name: identity.identifier,
            port: Int32(port)
        )
        var txtDict: [String: Data] = [:]
        for (k, v) in txtRecords {
            txtDict[k] = Data(v.utf8)
        }
        service.setTXTRecord(NetService.data(fromTXTRecord: txtDict))
        service.delegate = self
        service.publish()
        self.netService = service
    }

    func stop() {
        netService?.stop()
        netService?.delegate = nil
        netService = nil
        listener?.stop()
        listener = nil
    }

    func netServiceDidPublish(_ sender: NetService) {
        onPublished?(UInt16(sender.port))
    }

    func netService(_ sender: NetService, didNotPublish errorDict: [String: NSNumber]) {
        onPublishError?("Bonjour publish failed: \(errorDict)")
    }

    static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private static func postPinNotification(pin: String) {
        let content = UNMutableNotificationContent()
        content.title = "GeoPilot Pairing Code"
        content.body = "Enter this 6-digit code in Settings: \(pin)"
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "geopilot.pairing.pin",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
