import SwiftUI

struct PairingSetupView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var bindableEngine = engine
        NavigationStack {
            List {
                Section("1. On-Device Pairing (iOS 27+)") {
                    if let identity = engine.pairingIdentity, identity.isPaired {
                        HStack {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                            VStack(alignment: .leading) {
                                Text("Paired with \(identity.pairedDeviceName ?? "This iPhone")")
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
                        Text("Pair once using iOS 27 Developer Mode. Keep Local Network access allowed.")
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
                                        Text("Advertising GeoPilot (port \(engine.pairingListenerPort))...")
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
                }

                Section("2. Built-in Local Loopback Tunnel") {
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

                    Text("Creates a local 10.7.0.1/24 loopback interface inside GeoPilot without affecting your Wi-Fi or cellular internet.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("3. Discovered _remotepairing._tcp Services") {
                    if engine.discoveredDevices.isEmpty {
                        Text("No services discovered yet. Connect the built-in tunnel and tap Refresh.")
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
                }

                Section("Manual Endpoint Override (Optional)") {
                    TextField("Host IP (e.g. 10.7.0.1)", text: $bindableEngine.manualHost)
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                    TextField("Port (e.g. 49152)", text: $bindableEngine.manualPort)
                        .keyboardType(.numberPad)
                }

                Section("Connection Health") {
                    NavigationLink {
                        ConnectionHealthView()
                            .environment(engine)
                    } label: {
                        Label("Connection Health & Diagnostics", systemImage: "waveform.path.ecg")
                    }
                }

                Section("Diagnostics Log") {
                    if engine.diagnosticLog.isEmpty {
                        Text("No events recorded yet.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(engine.diagnosticLog.prefix(15), id: \.self) { line in
                            Text(line)
                                .font(.caption2.monospaced())
                        }
                    }
                }
            }
            .navigationTitle("Device & Pairing")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
