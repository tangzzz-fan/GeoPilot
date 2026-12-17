import Foundation
import GeoPilotCore

enum GeoPilotBridgeError: LocalizedError {
    case nativeError(String)
    case invalidJSON

    var errorDescription: String? {
        switch self {
        case .nativeError(let msg): return msg
        case .invalidJSON:
            return String(
                localized: "error.invalidJSON",
                defaultValue: "Failed to decode response from GeoPilotCore."
            )
        }
    }
}

struct GeneratedPairingIdentity: Decodable {
    let pairingXML: String
    let identifier: String
    let altIrkHex: String
    let txtRecords: [String: String]

    enum CodingKeys: String, CodingKey {
        case pairingXML = "pairing_xml"
        case identifier
        case altIrkHex = "alt_irk_hex"
        case txtRecords = "txt_records"
    }
}

final class GeoPilotPairingListenerHandle {
    private var raw: OpaquePointer?
    private let callbackBox: PairingCallbackBox

    final class PairingCallbackBox: @unchecked Sendable {
        let onPin: (String) -> Void
        let onDone: (Result<(pairingXML: String, peerName: String), Error>) -> Void
        private let lock = NSLock()
        private var invalidated = false

        init(
            onPin: @escaping (String) -> Void,
            onDone: @escaping (Result<(pairingXML: String, peerName: String), Error>) -> Void
        ) {
            self.onPin = onPin
            self.onDone = onDone
        }

        func invalidate() {
            lock.withLock { invalidated = true }
        }

        var isActive: Bool {
            lock.withLock { !invalidated }
        }
    }

    var port: UInt16 {
        guard let raw else { return 0 }
        return gp_pairing_listener_port(raw)
    }

    init(
        hostName: String,
        pairingXML: String,
        altIrkHex: String,
        onPin: @escaping (String) -> Void,
        onDone: @escaping (Result<(pairingXML: String, peerName: String), Error>) -> Void
    ) throws {
        let box = PairingCallbackBox(onPin: onPin, onDone: onDone)
        self.callbackBox = box

        let ctx = Unmanaged.passUnretained(box).toOpaque()
        var errPtr: UnsafeMutablePointer<CChar>?

        let pinCallback: GpPinCallback = { ctx, pinPtr in
            guard let ctx, let pinPtr else { return }
            let box = Unmanaged<PairingCallbackBox>.fromOpaque(ctx).takeUnretainedValue()
            let pin = String(cString: pinPtr)
            DispatchQueue.main.async {
                guard box.isActive else { return }
                box.onPin(pin)
            }
        }

        let doneCallback: GpPairingDoneCallback = { ctx, success, xmlPtr, namePtr, errPtr in
            guard let ctx else { return }
            let box = Unmanaged<PairingCallbackBox>.fromOpaque(ctx).takeUnretainedValue()
            if success {
                let xml = xmlPtr.map { String(cString: $0) } ?? ""
                let name = namePtr.map { String(cString: $0) } ?? "iPhone"
                DispatchQueue.main.async {
                    guard box.isActive else { return }
                    box.onDone(.success((xml, name)))
                }
            } else {
                let msg = errPtr.map { String(cString: $0) } ?? "Unknown pairing error"
                DispatchQueue.main.async {
                    guard box.isActive else { return }
                    box.onDone(.failure(GeoPilotBridgeError.nativeError(msg)))
                }
            }
        }

        let handle = hostName.withCString { hostC in
            pairingXML.withCString { xmlC in
                altIrkHex.withCString { irkC in
                    gp_start_pairable_listener(hostC, xmlC, irkC, pinCallback, doneCallback, ctx, &errPtr)
                }
            }
        }

        if let errPtr {
            let msg = String(cString: errPtr)
            gp_free_string(errPtr)
            throw GeoPilotBridgeError.nativeError(msg)
        }

        guard let handle else {
            throw GeoPilotBridgeError.nativeError(
                String(localized: "Failed to start pairable listener.")
            )
        }
        self.raw = handle
    }

    func stop() {
        // Invalidate queued main-queue callbacks first; the FFI stop below waits
        // until the Rust pairing task can no longer invoke into this context.
        callbackBox.invalidate()
        if let raw {
            gp_pairing_listener_stop(raw)
            self.raw = nil
        }
    }

    deinit {
        stop()
    }
}

final class GeoPilotSessionHandle: LocationSession, @unchecked Sendable {
    private var raw: OpaquePointer?
    private var inFlightCalls = 0
    private var deferredDisconnect: OpaquePointer?
    private let lock = NSLock()
    private let callLock = NSLock()

    private init(raw: OpaquePointer) {
        self.raw = raw
    }

    static func connect(
        host: String,
        port: UInt16,
        pairingXML: String,
        sendingHost: String = "GeoPilot"
    ) async throws -> GeoPilotSessionHandle {
        try await Task.detached(priority: .userInitiated) {
            var errPtr: UnsafeMutablePointer<CChar>?
            let raw = host.withCString { hostC in
                pairingXML.withCString { xmlC in
                    sendingHost.withCString { senderC in
                        gp_session_connect(hostC, port, xmlC, senderC, &errPtr)
                    }
                }
            }
            if let errPtr {
                let msg = String(cString: errPtr)
                gp_free_string(errPtr)
                throw GeoPilotBridgeError.nativeError(msg)
            }
            guard let raw else {
                throw GeoPilotBridgeError.nativeError("Connection failed without error details.")
            }
            return GeoPilotSessionHandle(raw: raw)
        }.value
    }

    /// Marks a native call as in-flight. The returned pointer stays valid until
    /// `releaseNative()` is called, even if `disconnect()` runs concurrently.
    private func acquireNative() throws -> OpaquePointer {
        lock.lock()
        defer { lock.unlock() }
        guard let raw else {
            throw GeoPilotBridgeError.nativeError("Session is disconnected.")
        }
        inFlightCalls += 1
        return raw
    }

    /// Ends an in-flight native call and frees a deferred disconnect once no FFI
    /// call can still be using the session pointer.
    private func releaseNative() {
        lock.lock()
        inFlightCalls -= 1
        var pending: OpaquePointer?
        if inFlightCalls == 0, let deferred = deferredDisconnect {
            deferredDisconnect = nil
            pending = deferred
        }
        lock.unlock()

        if let pending {
            gp_session_disconnect(pending)
        }
    }

    private func withNative<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        // One FFI call at a time: the Rust session already serializes commands through
        // its channel, and this prevents concurrent Runtime::block_on callers as well.
        callLock.lock()
        defer { callLock.unlock() }
        let ptr = try acquireNative()
        defer { releaseNative() }
        return try body(ptr)
    }

    var isAlive: Bool {
        (try? withNative { gp_session_is_alive($0) }) ?? false
    }

    func setLocation(latitude: Double, longitude: Double) async throws {
        try await Task.detached(priority: .userInitiated) { [self] in
            try self.withNative { ptr in
                var errPtr: UnsafeMutablePointer<CChar>?
                let ok = gp_session_set_location(ptr, latitude, longitude, &errPtr)
                if let errPtr {
                    let msg = String(cString: errPtr)
                    gp_free_string(errPtr)
                    throw GeoPilotBridgeError.nativeError(msg)
                }
                if !ok {
                    throw GeoPilotBridgeError.nativeError(
                        String(localized: "Failed to set simulated location.")
                    )
                }
            }
        }.value
    }

    func clearLocation() async throws {
        try await Task.detached(priority: .userInitiated) { [self] in
            try self.withNative { ptr in
                var errPtr: UnsafeMutablePointer<CChar>?
                let ok = gp_session_clear_location(ptr, &errPtr)
                if let errPtr {
                    let msg = String(cString: errPtr)
                    gp_free_string(errPtr)
                    throw GeoPilotBridgeError.nativeError(msg)
                }
                if !ok {
                    throw GeoPilotBridgeError.nativeError(
                        String(localized: "Failed to clear simulated location.")
                    )
                }
            }
        }.value
    }

    /// Detaches the session immediately. The native pointer is freed only after every
    /// in-flight FFI call has returned, so a concurrent disconnect cannot race with
    /// `gp_session_set_location` / `gp_session_clear_location`.
    func disconnect() {
        lock.lock()
        var immediate: OpaquePointer?
        if let ptr = raw {
            raw = nil
            if inFlightCalls == 0 {
                immediate = ptr
            } else {
                deferredDisconnect = ptr
            }
        }
        lock.unlock()

        if let immediate {
            gp_session_disconnect(immediate)
        }
    }

    deinit {
        disconnect()
    }
}

enum GeoPilotBridge {
    static func generatePairingIdentity(hostName: String = "GeoPilot") throws -> GeneratedPairingIdentity {
        var errPtr: UnsafeMutablePointer<CChar>?
        let jsonPtr = hostName.withCString { hostC in
            gp_generate_pairing_identity(hostC, &errPtr)
        }
        if let errPtr {
            let msg = String(cString: errPtr)
            gp_free_string(errPtr)
            throw GeoPilotBridgeError.nativeError(msg)
        }
        guard let jsonPtr else {
            throw GeoPilotBridgeError.nativeError(
                String(localized: "Failed to generate pairing identity.")
            )
        }
        defer { gp_free_string(jsonPtr) }
        let jsonString = String(cString: jsonPtr)
        guard let data = jsonString.data(using: .utf8) else {
            throw GeoPilotBridgeError.invalidJSON
        }
        return try JSONDecoder().decode(GeneratedPairingIdentity.self, from: data)
    }

    static func pairingTxtRecords(
        hostName: String,
        identifier: String,
        altIrkHex: String
    ) throws -> [String: String] {
        var errPtr: UnsafeMutablePointer<CChar>?
        let jsonPtr = hostName.withCString { hostC in
            identifier.withCString { idC in
                altIrkHex.withCString { irkC in
                    gp_pairing_txt_records(hostC, idC, irkC, &errPtr)
                }
            }
        }
        if let errPtr {
            let msg = String(cString: errPtr)
            gp_free_string(errPtr)
            throw GeoPilotBridgeError.nativeError(msg)
        }
        guard let jsonPtr else {
            throw GeoPilotBridgeError.nativeError(
                String(localized: "Failed to generate TXT records.")
            )
        }
        defer { gp_free_string(jsonPtr) }
        let jsonString = String(cString: jsonPtr)
        guard let data = jsonString.data(using: .utf8) else {
            throw GeoPilotBridgeError.invalidJSON
        }
        return try JSONDecoder().decode([String: String].self, from: data)
    }
}
