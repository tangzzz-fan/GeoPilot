import Foundation
import NetworkExtension
import Observation

@MainActor
@Observable
final class LocalTunnelManager {
    var status: NEVPNStatus = .invalid
    var lastError: String?

    private var manager: NETunnelProviderManager?
    private var statusObserver: NSObjectProtocol?
    private var startTask: Task<Bool, Never>?

    var onConnected: (() -> Void)?

    var providerBundleIdentifier: String {
        let base = Bundle.main.bundleIdentifier ?? "dev.geopilot.app"
        return "\(base).tunnel"
    }

    var isConnected: Bool {
        status == .connected
    }

    var statusText: String {
        switch status {
        case .invalid: return String(localized: "Not Configured")
        case .disconnected: return String(localized: "Disconnected")
        case .connecting: return String(localized: "Connecting...")
        case .connected: return String(localized: "Connected (10.7.0.1)")
        case .reasserting: return String(localized: "Reconnecting...")
        case .disconnecting: return String(localized: "Disconnecting...")
        @unknown default: return String(localized: "Unknown")
        }
    }

    init() {
        statusObserver = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let connection = notification.object as? NEVPNConnection else { return }
            let connectionID = ObjectIdentifier(connection)
            let newStatus = connection.status
            Task { @MainActor [weak self] in
                guard let self else { return }
                // Ignore status changes from unrelated personal VPN configurations.
                guard let manager = self.manager,
                      ObjectIdentifier(manager.connection) == connectionID else { return }
                self.status = newStatus
                if newStatus == .connected {
                    self.onConnected?()
                }
            }
        }
        Task { await loadManager() }
    }

    func loadManager() async {
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            if let existing = managers.first(where: {
                ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == providerBundleIdentifier
            }) {
                self.manager = existing
                self.status = existing.connection.status
            } else {
                self.status = .disconnected
            }
        } catch {
            self.lastError = error.localizedDescription
        }
    }

    /// Ensures the built-in loopback tunnel is fully connected before returning.
    /// `NEVPNStatus` becomes `.connected` only after the user has approved the VPN
    /// configuration and the packet tunnel provider is running, so callers should
    /// not start Bonjour discovery or connect to the device until this returns true.
    @discardableResult
    func startTunnel(timeout: TimeInterval = 60) async -> Bool {
        if status == .connected {
            lastError = nil
            return true
        }

        if let startTask {
            return await startTask.value
        }

        let task = Task { [weak self] in
            guard let self else { return false }
            return await self.performStartTunnel(timeout: timeout)
        }
        startTask = task
        let result = await task.value
        startTask = nil
        return result
    }

    private func performStartTunnel(timeout: TimeInterval) async -> Bool {
        lastError = nil
        do {
            if manager == nil {
                await loadManager()
            }
            if status == .connected {
                return true
            }
            if let existing = manager,
               existing.connection.status == .connecting || existing.connection.status == .reasserting {
                return await waitForConnection(existing.connection, timeout: timeout)
            }

            let mgr: NETunnelProviderManager
            if let existing = manager {
                mgr = existing
            } else {
                let managers = try await NETunnelProviderManager.loadAllFromPreferences()
                if let found = managers.first(where: {
                    ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == providerBundleIdentifier
                }) {
                    mgr = found
                } else {
                    mgr = NETunnelProviderManager()
                }
            }

            let proto = NETunnelProviderProtocol()
            proto.providerBundleIdentifier = providerBundleIdentifier
            proto.serverAddress = "10.7.0.1"
            proto.includeAllNetworks = false

            mgr.protocolConfiguration = proto
            mgr.localizedDescription = "GeoPilot Local Tunnel"
            mgr.isEnabled = true

            try await mgr.saveToPreferences()
            try await mgr.loadFromPreferences()
            self.manager = mgr

            try mgr.connection.startVPNTunnel()
            self.status = mgr.connection.status
            return await waitForConnection(mgr.connection, timeout: timeout)
        } catch {
            self.lastError = error.localizedDescription
            return false
        }
    }

    private func waitForConnection(_ connection: NEVPNConnection, timeout: TimeInterval) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let current = connection.status
            if current != status {
                status = current
            }
            if current == .connected {
                lastError = nil
                return true
            }
            do {
                try await Task.sleep(for: .milliseconds(200))
            } catch {
                lastError = String(localized: "Stopped waiting for the local tunnel to connect.")
                return false
            }
        }
        self.status = connection.status
        lastError = String(
            localized: "tunnel.timeout",
            defaultValue: "Timed out waiting for the local tunnel to connect (status: \(statusText))."
        )
        return false
    }

    func stopTunnel() {
        manager?.connection.stopVPNTunnel()
        status = manager?.connection.status ?? .disconnected
    }
}
