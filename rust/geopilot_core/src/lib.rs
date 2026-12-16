use std::collections::BTreeMap;
use std::ffi::{CStr, CString, c_char, c_void};
use std::net::{IpAddr, SocketAddr};
use std::ptr;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, OnceLock};
use std::time::Duration;

use idevice::RsdService as _;
use idevice::dvt::location_simulation::LocationSimulationClient;
use idevice::dvt::remote_server::RemoteServerClient;
use idevice::remote_pairing::{
    PairableHost, PairableHostInfo, RemotePairingClient, RpPairingFile, RpPairingSocket,
    connect_tls_psk_tunnel_native,
};
use idevice::rsd::RsdHandshake;
use idevice::tcp::adapter::Adapter;
use idevice::tcp::handle::AdapterHandle;
use serde::Serialize;
use tokio::net::{TcpListener, TcpStream};
use tokio::runtime::Runtime;
use tokio::sync::{mpsc, oneshot};

static RUNTIME: OnceLock<Runtime> = OnceLock::new();

fn runtime() -> &'static Runtime {
    RUNTIME.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(2)
            .enable_all()
            .build()
            .expect("failed to build tokio runtime")
    })
}

fn cstr_to_string(ptr: *const c_char) -> Result<String, String> {
    if ptr.is_null() {
        return Err("null string pointer".to_string());
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_str()
        .map(|s| s.to_owned())
        .map_err(|e| format!("invalid UTF-8 string: {e}"))
}

fn string_to_cstr(s: String) -> *mut c_char {
    CString::new(s)
        .unwrap_or_else(|_| CString::new("invalid string with interior nul").unwrap())
        .into_raw()
}

fn write_err(err_out: *mut *mut c_char, msg: String) {
    if !err_out.is_null() {
        unsafe {
            *err_out = string_to_cstr(msg);
        }
    }
}

/// Frees a C string allocated by `geopilot_core`.
#[unsafe(no_mangle)]
pub extern "C" fn gp_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            let _ = CString::from_raw(ptr);
        }
    }
}

#[derive(Serialize)]
struct PairingIdentityPayload {
    pairing_xml: String,
    identifier: String,
    alt_irk_hex: String,
    txt_records: BTreeMap<String, String>,
}

/// Generates a new iOS 27+ PairableHost identity (`RpPairingFile` + `alt_irk` + Bonjour TXT records).
/// Returns a JSON string that the caller must free with `gp_free_string`.
#[unsafe(no_mangle)]
pub extern "C" fn gp_generate_pairing_identity(
    host_name: *const c_char,
    err_out: *mut *mut c_char,
) -> *mut c_char {
    let host_name = match cstr_to_string(host_name) {
        Ok(s) if !s.trim().is_empty() => s,
        Ok(_) => "GeoPilot".to_string(),
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };

    let pairing_file = RpPairingFile::generate(&host_name);
    let host_info = PairableHostInfo::generate(&host_name, "Mac17,7");
    let txt_records: BTreeMap<String, String> = host_info
        .mdns_txt_records(pairing_file.identifier())
        .into_iter()
        .collect();

    let pairing_xml = match String::from_utf8(pairing_file.to_bytes()) {
        Ok(xml) => xml,
        Err(e) => {
            write_err(err_out, format!("pairing XML is not UTF-8: {e}"));
            return ptr::null_mut();
        }
    };

    let payload = PairingIdentityPayload {
        pairing_xml,
        identifier: pairing_file.identifier().to_string(),
        alt_irk_hex: hex::encode(host_info.alt_irk),
        txt_records,
    };

    match serde_json::to_string(&payload) {
        Ok(json) => string_to_cstr(json),
        Err(e) => {
            write_err(err_out, format!("failed to serialize identity: {e}"));
            ptr::null_mut()
        }
    }
}

/// Computes Bonjour TXT records JSON for an existing pairing identity.
#[unsafe(no_mangle)]
pub extern "C" fn gp_pairing_txt_records(
    host_name: *const c_char,
    identifier: *const c_char,
    alt_irk_hex: *const c_char,
    err_out: *mut *mut c_char,
) -> *mut c_char {
    let host_name = match cstr_to_string(host_name) {
        Ok(s) if !s.trim().is_empty() => s,
        _ => "GeoPilot".to_string(),
    };
    let identifier = match cstr_to_string(identifier) {
        Ok(s) => s,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };
    let alt_irk_hex = match cstr_to_string(alt_irk_hex) {
        Ok(s) => s,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };
    let alt_irk = match parse_alt_irk(&alt_irk_hex) {
        Ok(k) => k,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };

    let host_info = PairableHostInfo {
        name: host_name,
        model: "Mac17,7".to_string(),
        alt_irk,
        ..Default::default()
    };
    let txt_records: BTreeMap<String, String> = host_info
        .mdns_txt_records(&identifier)
        .into_iter()
        .collect();

    match serde_json::to_string(&txt_records) {
        Ok(json) => string_to_cstr(json),
        Err(e) => {
            write_err(err_out, format!("failed to serialize TXT records: {e}"));
            ptr::null_mut()
        }
    }
}

fn parse_alt_irk(hex_str: &str) -> Result<[u8; 16], String> {
    let bytes = hex::decode(hex_str.trim()).map_err(|e| format!("invalid alt_irk hex: {e}"))?;
    let arr: [u8; 16] = bytes
        .try_into()
        .map_err(|_| "alt_irk must be exactly 16 bytes".to_string())?;
    Ok(arr)
}

pub type GpPinCallback = extern "C" fn(ctx: *mut c_void, pin: *const c_char);
pub type GpPairingDoneCallback = extern "C" fn(
    ctx: *mut c_void,
    success: bool,
    updated_pairing_xml: *const c_char,
    peer_name: *const c_char,
    error_message: *const c_char,
);

#[derive(Clone, Copy)]
struct SendCtx(*mut c_void);
impl SendCtx {
    fn as_ptr(self) -> *mut c_void {
        self.0
    }
}
unsafe impl Send for SendCtx {}
unsafe impl Sync for SendCtx {}

/// Signals the `gp_pairing_listener_stop` caller when the pairing task has fully exited.
/// A guard is used so every exit path (cancel, accept error, pairing success or failure)
/// still wakes the waiting caller before the task stops using the Swift callback context.
struct PairingTaskGuard(Option<std::sync::mpsc::Sender<()>>);
impl Drop for PairingTaskGuard {
    fn drop(&mut self) {
        if let Some(done_tx) = self.0.take() {
            let _ = done_tx.send(());
        }
    }
}

pub struct GpPairingListener {
    port: u16,
    cancel_tx: Option<oneshot::Sender<()>>,
    done_rx: Option<std::sync::mpsc::Receiver<()>>,
}

/// Starts a TCP listener for iOS 27+ device-initiated Remote Pairing (`_remotepairing-pairable-host._tcp`).
/// After starting, call `gp_pairing_listener_port` and advertise the Bonjour service on that port.
#[unsafe(no_mangle)]
pub extern "C" fn gp_start_pairable_listener(
    host_name: *const c_char,
    pairing_xml: *const c_char,
    alt_irk_hex: *const c_char,
    pin_cb: GpPinCallback,
    done_cb: GpPairingDoneCallback,
    ctx: *mut c_void,
    err_out: *mut *mut c_char,
) -> *mut GpPairingListener {
    let host_name = match cstr_to_string(host_name) {
        Ok(s) if !s.trim().is_empty() => s,
        _ => "GeoPilot".to_string(),
    };
    let pairing_xml = match cstr_to_string(pairing_xml) {
        Ok(s) => s,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };
    let mut pairing_file = match RpPairingFile::from_bytes(pairing_xml.as_bytes()) {
        Ok(pf) => pf,
        Err(e) => {
            write_err(err_out, format!("invalid pairing XML: {e}"));
            return ptr::null_mut();
        }
    };
    let alt_irk_hex = match cstr_to_string(alt_irk_hex) {
        Ok(s) => s,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };
    let alt_irk = match parse_alt_irk(&alt_irk_hex) {
        Ok(k) => k,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };

    let host_info = PairableHostInfo {
        name: host_name,
        model: "Mac17,7".to_string(),
        alt_irk,
        ..Default::default()
    };

    let rt = runtime();
    let listener = match rt.block_on(async {
        match TcpListener::bind("[::]:0").await {
            Ok(l) => Ok(l),
            Err(_) => TcpListener::bind("0.0.0.0:0").await,
        }
    }) {
        Ok(l) => l,
        Err(e) => {
            write_err(err_out, format!("failed to bind pairing TCP listener: {e}"));
            return ptr::null_mut();
        }
    };

    let port = match listener.local_addr() {
        Ok(addr) => addr.port(),
        Err(e) => {
            write_err(err_out, format!("failed to read listener port: {e}"));
            return ptr::null_mut();
        }
    };

    let (cancel_tx, mut cancel_rx) = oneshot::channel::<()>();
    let (done_tx, done_rx) = std::sync::mpsc::channel::<()>();
    let send_ctx = SendCtx(ctx);

    rt.spawn(async move {
        let _done_guard = PairingTaskGuard(Some(done_tx));

        let accept_res = tokio::select! {
            _ = &mut cancel_rx => {
                return;
            }
            res = listener.accept() => res,
        };

        let (stream, _peer_addr) = match accept_res {
            Ok(pair) => pair,
            Err(e) => {
                let err_c = CString::new(format!("accept failed: {e}")).unwrap();
                done_cb(send_ctx.as_ptr(), false, ptr::null(), ptr::null(), err_c.as_ptr());
                return;
            }
        };

        let socket = RpPairingSocket::new_device(stream);
        let mut pairable = PairableHost::new(socket, host_info);

        let pair_res = tokio::select! {
            _ = &mut cancel_rx => {
                return;
            }
            res = pairable.accept(&mut pairing_file, move |pin| async move {
                if let Ok(pin_c) = CString::new(pin) {
                    pin_cb(send_ctx.as_ptr(), pin_c.as_ptr());
                }
            }) => res,
        };

        match pair_res {
            Ok(peer_device) => {
                let updated_xml = String::from_utf8(pairing_file.to_bytes()).unwrap_or_default();
                let peer_name = peer_device.name.clone();
                let xml_c = CString::new(updated_xml).unwrap_or_default();
                let name_c = CString::new(peer_name).unwrap_or_default();
                done_cb(send_ctx.as_ptr(), true, xml_c.as_ptr(), name_c.as_ptr(), ptr::null());
            }
            Err(e) => {
                let err_c = CString::new(format!("pairing failed: {e}")).unwrap_or_default();
                done_cb(send_ctx.as_ptr(), false, ptr::null(), ptr::null(), err_c.as_ptr());
            }
        }
    });

    Box::into_raw(Box::new(GpPairingListener {
        port,
        cancel_tx: Some(cancel_tx),
        done_rx: Some(done_rx),
    }))
}

#[unsafe(no_mangle)]
pub extern "C" fn gp_pairing_listener_port(listener: *const GpPairingListener) -> u16 {
    if listener.is_null() {
        return 0;
    }
    unsafe { (*listener).port }
}

#[unsafe(no_mangle)]
pub extern "C" fn gp_pairing_listener_stop(listener: *mut GpPairingListener) {
    if !listener.is_null() {
        let mut boxed = unsafe { Box::from_raw(listener) };
        if let Some(tx) = boxed.cancel_tx.take() {
            let _ = tx.send(());
        }
        // Wait for the spawned task to finish. The task may still be inside a pin/done
        // callback; returning earlier would let Swift release the callback context while
        // Rust could still call into it.
        if let Some(done_rx) = boxed.done_rx.take() {
            let _ = done_rx.recv();
        }
    }
}

enum SessionCommand {
    SetLocation {
        latitude: f64,
        longitude: f64,
        reply: oneshot::Sender<Result<(), String>>,
    },
    ClearLocation {
        reply: oneshot::Sender<Result<(), String>>,
    },
    Disconnect,
}

pub struct GpSession {
    cmd_tx: mpsc::Sender<SessionCommand>,
    alive: Arc<AtomicBool>,
}

async fn establish_session(
    host: String,
    port: u16,
    mut pairing_file: RpPairingFile,
    sending_host: String,
) -> Result<(mpsc::Sender<SessionCommand>, Arc<AtomicBool>), String> {
    let connect_timeout = Duration::from_secs(12);

    let target_addr: SocketAddr = format!("{host}:{port}")
        .parse()
        .or_else(|_| {
            // Support IPv6 literal without brackets
            format!("[{host}]:{port}").parse()
        })
        .map_err(|e| format!("invalid target address '{host}:{port}': {e}"))?;

    let rp_tcp = tokio::time::timeout(connect_timeout, TcpStream::connect(target_addr))
        .await
        .map_err(|_| format!("timed out connecting to {target_addr}"))?
        .map_err(|e| format!("failed to connect to {target_addr}: {e}"))?;

    let mut rp_client = RemotePairingClient::new(RpPairingSocket::new(rp_tcp), &sending_host);

    tokio::time::timeout(connect_timeout, rp_client.attempt_pair_verify())
        .await
        .map_err(|_| "timed out during attempt_pair_verify".to_string())?
        .map_err(|e| format!("attempt_pair_verify failed: {e} ({e:?})"))?;

    tokio::time::timeout(connect_timeout, rp_client.validate_pairing(&mut pairing_file))
        .await
        .map_err(|_| "timed out during validate_pairing".to_string())?
        .map_err(|e| format!("validate_pairing failed (re-pair if needed): {e} ({e:?})"))?;

    let tunnel_port = tokio::time::timeout(connect_timeout, rp_client.create_tcp_listener())
        .await
        .map_err(|_| "timed out creating tunnel listener".to_string())?
        .map_err(|e| format!("create_tcp_listener failed: {e} ({e:?})"))?;

    let tunnel_addr = SocketAddr::new(target_addr.ip(), tunnel_port);
    let tunnel_tcp = tokio::time::timeout(connect_timeout, TcpStream::connect(tunnel_addr))
        .await
        .map_err(|_| format!("timed out connecting to tunnel port {tunnel_port}"))?
        .map_err(|e| format!("failed to connect to tunnel port {tunnel_port}: {e}"))?;

    let cd_tunnel = tokio::time::timeout(
        connect_timeout,
        connect_tls_psk_tunnel_native(tunnel_tcp, rp_client.encryption_key()),
    )
    .await
    .map_err(|_| "timed out during TLS-PSK / CDTunnel handshake".to_string())?
    .map_err(|e| format!("CDTunnel handshake failed: {e}"))?;

    let info = cd_tunnel.info.clone();
    let host_ip: IpAddr = info
        .client_address
        .parse()
        .map_err(|e| format!("invalid tunnel client IP '{}': {e}", info.client_address))?;
    let peer_ip: IpAddr = info
        .server_address
        .parse()
        .map_err(|e| format!("invalid tunnel server IP '{}': {e}", info.server_address))?;

    let mut adapter = Adapter::new(Box::new(cd_tunnel.into_inner()), host_ip, peer_ip);
    if info.mtu > 60 {
        adapter.set_mss((info.mtu as usize).saturating_sub(60));
    }
    let mut handle = AdapterHandle::new(adapter);

    let rsd_stream = tokio::time::timeout(connect_timeout, handle.connect(info.server_rsd_port))
        .await
        .map_err(|_| "timed out connecting to RSD port".to_string())?
        .map_err(|e| format!("RSD TCP connect failed: {e}"))?;

    let mut rsd_handshake = tokio::time::timeout(connect_timeout, RsdHandshake::new(rsd_stream))
        .await
        .map_err(|_| "timed out during RSD handshake".to_string())?
        .map_err(|e| format!("RSD handshake failed: {e}"))?;

    let mut remote_server = tokio::time::timeout(
        connect_timeout,
        RemoteServerClient::connect_rsd(&mut handle, &mut rsd_handshake),
    )
    .await
    .map_err(|_| "timed out connecting to DVT dtservicehub".to_string())?
    .map_err(|e| format!("DVT dtservicehub connect failed: {e}"))?;

    // Consume initial DVT server capabilities message
    let _ = tokio::time::timeout(Duration::from_secs(5), remote_server.read_message(0)).await;

    let (ready_tx, ready_rx) = oneshot::channel::<Result<(), String>>();
    let (cmd_tx, mut cmd_rx) = mpsc::channel::<SessionCommand>(64);
    let alive = Arc::new(AtomicBool::new(true));
    let alive_clone = Arc::clone(&alive);

    tokio::spawn(async move {
        // Keep `rp_client` and `handle` alive for the entire lifetime of the session
        let _keep_rp = rp_client;
        let _keep_handle = handle;

        let mut loc_client = match LocationSimulationClient::new(&mut remote_server).await {
            Ok(c) => {
                let _ = ready_tx.send(Ok(()));
                c
            }
            Err(e) => {
                alive_clone.store(false, Ordering::SeqCst);
                let _ = ready_tx.send(Err(format!("LocationSimulation channel failed: {e}")));
                return;
            }
        };

        while let Some(cmd) = cmd_rx.recv().await {
            match cmd {
                SessionCommand::SetLocation {
                    latitude,
                    longitude,
                    reply,
                } => {
                    let res = loc_client
                        .set(latitude, longitude)
                        .await
                        .map_err(|e| format!("set location failed: {e}"));
                    if res.is_err() {
                        alive_clone.store(false, Ordering::SeqCst);
                    }
                    let _ = reply.send(res);
                }
                SessionCommand::ClearLocation { reply } => {
                    let res = loc_client
                        .clear()
                        .await
                        .map_err(|e| format!("clear location failed: {e}"));
                    let _ = reply.send(res);
                }
                SessionCommand::Disconnect => {
                    break;
                }
            }
        }

        alive_clone.store(false, Ordering::SeqCst);
    });

    ready_rx
        .await
        .map_err(|_| "session task exited unexpectedly".to_string())??;

    Ok((cmd_tx, alive))
}

/// Connects to the device's `_remotepairing._tcp` service, opens a TLS-PSK CDTunnel,
/// negotiates RSD + DVT `LocationSimulation`, and returns a persistent session handle.
#[unsafe(no_mangle)]
pub extern "C" fn gp_session_connect(
    host: *const c_char,
    port: u16,
    pairing_xml: *const c_char,
    sending_host: *const c_char,
    err_out: *mut *mut c_char,
) -> *mut GpSession {
    let host = match cstr_to_string(host) {
        Ok(s) => s,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };
    let pairing_xml = match cstr_to_string(pairing_xml) {
        Ok(s) => s,
        Err(e) => {
            write_err(err_out, e);
            return ptr::null_mut();
        }
    };
    let sending_host = match cstr_to_string(sending_host) {
        Ok(s) if !s.trim().is_empty() => s,
        _ => "GeoPilot".to_string(),
    };
    let pairing_file = match RpPairingFile::from_bytes(pairing_xml.as_bytes()) {
        Ok(pf) => pf,
        Err(e) => {
            write_err(err_out, format!("invalid pairing XML: {e}"));
            return ptr::null_mut();
        }
    };

    match runtime().block_on(establish_session(host, port, pairing_file, sending_host)) {
        Ok((cmd_tx, alive)) => Box::into_raw(Box::new(GpSession { cmd_tx, alive })),
        Err(e) => {
            write_err(err_out, e);
            ptr::null_mut()
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn gp_session_set_location(
    session: *const GpSession,
    latitude: f64,
    longitude: f64,
    err_out: *mut *mut c_char,
) -> bool {
    if session.is_null() {
        write_err(err_out, "session is null".to_string());
        return false;
    }
    let session = unsafe { &*session };
    let (tx, rx) = oneshot::channel();
    let res = runtime().block_on(async {
        session
            .cmd_tx
            .send(SessionCommand::SetLocation {
                latitude,
                longitude,
                reply: tx,
            })
            .await
            .map_err(|_| "session is closed".to_string())?;
        tokio::time::timeout(Duration::from_secs(5), rx)
            .await
            .map_err(|_| "set location timed out".to_string())?
            .map_err(|_| "session dropped reply".to_string())?
    });

    match res {
        Ok(()) => true,
        Err(e) => {
            write_err(err_out, e);
            false
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn gp_session_clear_location(
    session: *const GpSession,
    err_out: *mut *mut c_char,
) -> bool {
    if session.is_null() {
        write_err(err_out, "session is null".to_string());
        return false;
    }
    let session = unsafe { &*session };
    let (tx, rx) = oneshot::channel();
    let res = runtime().block_on(async {
        session
            .cmd_tx
            .send(SessionCommand::ClearLocation { reply: tx })
            .await
            .map_err(|_| "session is closed".to_string())?;
        tokio::time::timeout(Duration::from_secs(5), rx)
            .await
            .map_err(|_| "clear location timed out".to_string())?
            .map_err(|_| "session dropped reply".to_string())?
    });

    match res {
        Ok(()) => true,
        Err(e) => {
            write_err(err_out, e);
            false
        }
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn gp_session_is_alive(session: *const GpSession) -> bool {
    if session.is_null() {
        return false;
    }
    unsafe { (*session).alive.load(Ordering::SeqCst) }
}

#[unsafe(no_mangle)]
pub extern "C" fn gp_session_disconnect(session: *mut GpSession) {
    if !session.is_null() {
        let boxed = unsafe { Box::from_raw(session) };
        let _ = boxed.cmd_tx.try_send(SessionCommand::Disconnect);
    }
}
