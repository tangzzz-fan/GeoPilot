import SwiftUI

struct DeviceSetupView: View {
    @Environment(LocationEngine.self) private var engine

    var body: some View {
        @Bindable var bindableEngine = engine
        let pairingComplete = engine.pairingIdentity?.isPaired == true
        let tunnelComplete = engine.tunnelManager.isConnected
        let deviceComplete = engine.selectedDevice != nil
            || !engine.discoveredDevices.isEmpty
            || hasManualEndpoint

        List {
            Section {
                if let identity = engine.pairingIdentity, identity.isPaired {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Paired with \(identity.pairedDeviceName ?? String(localized: "This iPhone"))")
                                .font(.headline)
                            if let date = identity.pairedAt {
                                Text("Paired \(date.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Button("Remove Pairing", role: .destructive) {
                        engine.removePairing()
                    }
                } else {
                    Text("Pair GeoPilot with this iPhone to enable location simulation. Turn on Developer Mode first: Settings → Privacy & Security → Developer Mode.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if engine.isPairingInProgress {
                        VStack(alignment: .leading, spacing: 10) {
                            if let pin = engine.pairingPinCode {
                                Text("6-Digit Pairing Code")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Text(pin)
                                    .font(.system(size: 36, weight: .bold, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 8)
                                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            } else {
                                HStack {
                                    ProgressView()
                                    Text("Advertising GeoPilot (port \(engine.pairingListenerPort))…")
                                        .font(.subheadline)
                                }
                            }

                            if let msg = engine.pairingStatusMessage {
                                Text(msg)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                Button("Open Settings") {
                                    engine.openSystemSettings()
                                }
                                .buttonStyle(.borderedProminent)

                                Button("Cancel", role: .destructive) {
                                    engine.stopPairing()
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        Button {
                            engine.startPairing()
                        } label: {
                            Label("Pair This iPhone", systemImage: "link.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)

                        if let msg = engine.pairingStatusMessage {
                            Text(msg)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                stepHeader(number: 1, title: "Pair this iPhone", isComplete: pairingComplete)
            } footer: {
                Text("Pair once using Developer Mode. Keep Local Network access allowed.")
            }

            Section {
                HStack {
                    Circle()
                        .fill(engine.tunnelManager.isConnected ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(engine.tunnelManager.statusText)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    if engine.tunnelManager.isConnected {
                        Button("Disconnect", role: .destructive) {
                            engine.tunnelManager.stopTunnel()
                        }
                        .buttonStyle(.bordered)
                    } else {
                        Button("Connect") {
                            Task { await engine.tunnelManager.startTunnel() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }

                if let err = engine.tunnelManager.lastError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                stepHeader(number: 2, title: "Connect built-in tunnel", isComplete: tunnelComplete)
            } footer: {
                Text("The built-in tunnel connects GeoPilot to this iPhone over a local loopback network (10.7.0.0/24). No remote service is involved.")
            }

            Section {
                if engine.discoveredDevices.isEmpty {
                    Text("No services discovered yet. Connect the built-in tunnel, make sure this iPhone is unlocked, and tap Refresh.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(engine.discoveredDevices) { device in
                        Button {
                            engine.selectedDevice = device
                        } label: {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(device.serviceName)
                                        .font(.subheadline.weight(.medium))
                                    Text("\(device.host):\(device.port)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if engine.selectedDevice == device {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    engine.refreshDiscovery()
                } label: {
                    Label("Refresh Discovery", systemImage: "arrow.clockwise")
                }

                DisclosureGroup("Advanced · manual endpoint") {
                    TextField("Host IP (e.g. 10.7.0.1)", text: $bindableEngine.manualHost)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                    TextField("Port (e.g. 49152)", text: $bindableEngine.manualPort)
                        .keyboardType(.numberPad)
                }
            } header: {
                stepHeader(number: 3, title: "Find your device", isComplete: deviceComplete)
            } footer: {
                Text("GeoPilot discovers your iPhone automatically. Use the manual endpoint only when automatic discovery is unavailable.")
            }
        }
        .listStyle(.insetGrouped)
    }

    private var hasManualEndpoint: Bool {
        let host = engine.manualHost.trimmingCharacters(in: .whitespacesAndNewlines)
        let port = UInt16(engine.manualPort.trimmingCharacters(in: .whitespacesAndNewlines))
        return !host.isEmpty && port != nil
    }

    private func stepHeader(number: Int, title: LocalizedStringKey, isComplete: Bool) -> some View {
        HStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(isComplete ? Color.green : Color.accentColor)
                if isComplete {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                } else {
                    Text("\(number)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 22, height: 22)

            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
        }
        .textCase(nil)
    }
}
