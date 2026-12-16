import Foundation
import NetworkExtension

/// Clean-room local loopback Packet Tunnel Provider (10.7.0.1/24).
/// Creates a local utun interface for iOS developer services (`_remotepairing._tcp`)
/// without routing or interfering with normal Wi-Fi / cellular internet traffic.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    private let tunnelAddress = "10.7.0.1"
    private let tunnelSubnet = "10.7.0.0"
    private let tunnelMask = "255.255.255.0"
    private var isRunning = false

    override func startTunnel(
        options: [String: NSObject]?,
        completionHandler: @escaping (Error?) -> Void
    ) {
        let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: tunnelAddress)
        settings.mtu = 1500

        let ipv4 = NEIPv4Settings(addresses: [tunnelAddress], subnetMasks: [tunnelMask])
        ipv4.includedRoutes = [
            NEIPv4Route(destinationAddress: tunnelSubnet, subnetMask: tunnelMask)
        ]
        ipv4.excludedRoutes = [NEIPv4Route.default()]
        settings.ipv4Settings = ipv4

        setTunnelNetworkSettings(settings) { [weak self] error in
            if let error {
                completionHandler(error)
                return
            }
            guard let self else {
                completionHandler(nil)
                return
            }
            self.isRunning = true
            self.readLoop()
            completionHandler(nil)
        }
    }

    override func stopTunnel(
        with reason: NEProviderStopReason,
        completionHandler: @escaping () -> Void
    ) {
        isRunning = false
        completionHandler()
    }

    /// Reads packets entering `10.7.0.0/24` and reflects IPv4 unicast packets back
    /// with swapped src/dst addresses so iOS treats the loopback peer (e.g. 10.7.0.2)
    /// as a remote host on the utun interface. Swapping src & dst IPv4 bytes preserves
    /// both the IPv4 header checksum and TCP/UDP pseudo-header checksum.
    private func readLoop() {
        packetFlow.readPackets { [weak self] packets, protocols in
            guard let self, self.isRunning else { return }

            var outPackets: [Data] = []
            var outProtocols: [NSNumber] = []

            for (idx, packet) in packets.enumerated() {
                let proto = protocols[idx]
                // AF_INET == 2, IPv4 header is at least 20 bytes
                if proto.int32Value == AF_INET, packet.count >= 20, (packet[0] >> 4) == 4 {
                    // Only swap unicast packets inside 10.7.0.x (ignore broadcast .255 / multicast)
                    let dstLastOctet = packet[19]
                    if packet[16] == 10 && packet[17] == 7 && packet[18] == 0 && dstLastOctet != 0 && dstLastOctet != 255 {
                        var swapped = packet
                        for i in 0..<4 {
                            let s = swapped[12 + i]
                            swapped[12 + i] = swapped[16 + i]
                            swapped[16 + i] = s
                        }
                        outPackets.append(swapped)
                        outProtocols.append(proto)
                    }
                }
            }

            if !outPackets.isEmpty {
                self.packetFlow.writePackets(outPackets, withProtocols: outProtocols)
            }

            self.readLoop()
        }
    }
}
