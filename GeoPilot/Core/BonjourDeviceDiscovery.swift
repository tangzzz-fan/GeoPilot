import Darwin
import Foundation

/// Discovers `_remotepairing._tcp` services over the local network / built-in tunnel
/// and resolves them to concrete IP + port pairs for `GeoPilotSessionHandle.connect`.
final class BonjourDeviceDiscovery: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    private let browser = NetServiceBrowser()
    private var resolvingServices: [NetService] = []
    private(set) var devices: [DiscoveredDevice] = []

    var onUpdate: (([DiscoveredDevice]) -> Void)?
    var onError: ((String) -> Void)?

    override init() {
        super.init()
        browser.delegate = self
    }

    func start() {
        stop()
        devices = []
        browser.searchForServices(ofType: "_remotepairing._tcp.", inDomain: "local.")
    }

    func stop() {
        browser.stop()
        for service in resolvingServices {
            service.stop()
            service.delegate = nil
        }
        resolvingServices.removeAll()
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        resolvingServices.append(service)
        service.resolve(withTimeout: 8.0)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        devices.removeAll { $0.serviceName == service.name }
        onUpdate?(devices)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        onError?("Bonjour browse error: \(errorDict)")
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard sender.port > 0, let addresses = sender.addresses else { return }
        var resolvedIP: String?
        // Prefer IPv4 (e.g. the 10.7.0.x built-in tunnel), fall back to IPv6
        for addrData in addresses {
            if let ip = Self.extractIP(from: addrData, preferIPv4: true) {
                resolvedIP = ip
                break
            }
        }
        if resolvedIP == nil {
            for addrData in addresses {
                if let ip = Self.extractIP(from: addrData, preferIPv4: false) {
                    resolvedIP = ip
                    break
                }
            }
        }
        guard let host = resolvedIP else { return }
        let device = DiscoveredDevice(
            serviceName: sender.name,
            host: host,
            port: UInt16(sender.port)
        )
        if !devices.contains(device) {
            devices.append(device)
            onUpdate?(devices)
        }
    }

    private static func extractIP(from data: Data, preferIPv4: Bool) -> String? {
        data.withUnsafeBytes { rawBuf -> String? in
            guard let base = rawBuf.baseAddress else { return nil }
            let sa = base.assumingMemoryBound(to: sockaddr.self).pointee
            var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))

            if preferIPv4 && Int32(sa.sa_family) == AF_INET {
                let res = getnameinfo(
                    base.assumingMemoryBound(to: sockaddr.self),
                    socklen_t(data.count),
                    &hostBuffer,
                    socklen_t(hostBuffer.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                )
                return res == 0 ? String(cString: hostBuffer) : nil
            } else if !preferIPv4 && Int32(sa.sa_family) == AF_INET6 {
                let res = getnameinfo(
                    base.assumingMemoryBound(to: sockaddr.self),
                    socklen_t(data.count),
                    &hostBuffer,
                    socklen_t(hostBuffer.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                )
                guard res == 0 else { return nil }
                let str = String(cString: hostBuffer)
                // Strip scope id (%en0) if present for standard socket parsing
                return str.components(separatedBy: "%").first
            }
            return nil
        }
    }
}
