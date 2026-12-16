/* GeoPilot live prototype controller. Drives the real flows end-to-end inside one
   persistent handset. Events delegate from the stable wrapper so re-renders never
   lose handlers. Timers are tracked and cleared on state jumps. */
window.GP = window.GP || {};

GP.screenFor = function (lat, lon) {
  return { x: (lon + 122.4130) / 0.0000765, y: (37.8120 - lat) / 0.0000352 };
};

GP.interactive = (function () {
  var D = GP.data, C = D.copy;
  var S = GP.defaultState();
  var wrap = null, content = null;
  var timers = [], routeTimer = null, joyTimer = null;
  var dragging = false, joyDir = { x: 0, y: 0 };

  function now() {
    var d = new Date();
    return ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2);
  }
  function later(fn, ms) { var id = setTimeout(fn, ms); timers.push(id); return id; }
  function clearTimers() { timers.forEach(clearTimeout); timers = []; stopRoute(); stopJoy(); }
  function toast(msg) { S.toast = msg; render(); later(function () { if (S.toast === msg) { S.toast = null; render(); } }, 2000); }
  function computeHealth() {
    if (S.error) return "error";
    if (S.bg === "unavailable" || GP.readiness(S) === "setup-needed") return "attention";
    return "ok";
  }
  function slug(s) { return s.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, ""); }

  function render() {
    wrap.innerHTML = GP.makePhone(S);
    content = wrap.querySelector("[data-phone-content]");
    afterRender();
  }
  function afterRender() {
    if (S.sheet === "search") {
      var inp = content.querySelector("#gp-search-input");
      if (inp) { inp.focus(); inp.setSelectionRange(inp.value.length, inp.value.length); }
    } else if (S.alert) {
      var c = content.querySelector(".ios-alert [data-action='stop-cancel']"); if (c) c.focus();
    } else if (S.sheet) {
      var cl = content.querySelector(".sheet-close"); if (cl) cl.focus();
    }
    if (S.activity === "route-active") startRoute();
  }

  /* route simulation tick (demo time compressed; telemetry stays at real values) */
  function startRoute() {
    stopRoute();
    routeTimer = setInterval(function () {
      if (!S.route || S.activity !== "route-active") { stopRoute(); return; }
      S.route.progress = Math.min(1, S.route.progress + 0.0055);
      if (S.route.progress >= 1) {
        stopRoute(); S.activity = "route-complete"; render(); toast("Arrived at " + (S.route.reversed ? S.route.from : S.route.to));
        return;
      }
      updateRouteDOM();
    }, 200);
  }
  function stopRoute() { if (routeTimer) { clearInterval(routeTimer); routeTimer = null; } }
  function updateRouteDOM() {
    if (!content || !S.route) return;
    var pct = Math.round(S.route.progress * 100);
    var fill = content.querySelector(".progress-fill"); if (fill) fill.style.width = pct + "%";
    var rem = content.querySelector(".remain"); if (rem) rem.textContent = GP.fmtDist(S, S.route.distKm * (1 - S.route.progress)) + " remaining";
    var meta = content.querySelector(".route-meta .deck-sub"); if (meta) meta.textContent = pct + "%";
    var pos = GP.simMarkerPos(S);
    var sim = content.querySelector(".sim-loc"); if (sim) sim.setAttribute("transform", "translate(" + pos.x.toFixed(1) + " " + pos.y.toFixed(1) + ")");
    var world = content.querySelector(".map-world");
    if (world && S.settings.follow) {
      var px = Math.max(-40, Math.min(40, -(pos.x - 196) * 0.35)), py = Math.max(-50, Math.min(50, -(pos.y - 426) * 0.35));
      world.setAttribute("transform", "translate(" + px.toFixed(1) + " " + py.toFixed(1) + ")");
    }
  }

  /* joystick */
  function stopJoy() { if (joyTimer) { clearInterval(joyTimer); joyTimer = null; } }
  function startJoyDrag(e) {
    var knob = content.querySelector("[data-joy-knob]"), pad = content.querySelector("[data-joy-pad]");
    if (!knob || !pad) return;
    dragging = true; knob.classList.add("dragging");
    var rect = pad.getBoundingClientRect(), cx = rect.left + rect.width / 2, cy = rect.top + rect.height / 2, max = rect.width / 2 - 29;
    function move(ev) {
      var dx = ev.clientX - cx, dy = ev.clientY - cy, len = Math.hypot(dx, dy) || 1;
      var cl = Math.min(len, max); dx = dx / len * cl; dy = dy / len * cl;
      knob.style.transform = "translate(calc(-50% + " + dx.toFixed(1) + "px), calc(-50% + " + dy.toFixed(1) + "px))";
      joyDir = { x: dx / max, y: dy / max };
      var deg = (Math.atan2(dx, -dy) * 180 / Math.PI + 360) % 360;
      S.joyHeading = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Math.round(deg / 45) % 8] + " · " + Math.round(deg) + "°";
      var h = content.querySelector(".joy-heading"); if (h) h.textContent = S.joyHeading;
      knob.setAttribute("aria-valuetext", S.joyHeading);
    }
    function up() {
      dragging = false; joyDir = { x: 0, y: 0 }; stopJoy();
      knob.classList.remove("dragging"); knob.style.transform = "translate(-50%, -50%)";
      S.joyHeading = "—"; var h = content.querySelector(".joy-heading"); if (h) h.textContent = "—";
      window.removeEventListener("pointermove", move); window.removeEventListener("pointerup", up);
    }
    window.addEventListener("pointermove", move); window.addEventListener("pointerup", up);
    move(e);
    stopJoy();
    joyTimer = setInterval(function () {
      if (!dragging) return;
      var pxs = S.joystick.speedKmh * 3;
      S.simOffset.x += joyDir.x * pxs * 0.1; S.simOffset.y += joyDir.y * pxs * 0.1;
      var pos = GP.simMarkerPos(S), co = GP.coordAt(pos.x, pos.y);
      var sim = content.querySelector(".sim-loc"); if (sim) sim.setAttribute("transform", "translate(" + pos.x.toFixed(1) + " " + pos.y.toFixed(1) + ")");
      var jc = content.querySelector(".joy-coords"); if (jc) jc.textContent = GP.fmtCoord(co.lat, co.lon);
      var world = content.querySelector(".map-world");
      if (world && S.settings.follow) {
        var px = Math.max(-40, Math.min(40, -(pos.x - 196) * 0.35)), py = Math.max(-50, Math.min(50, -(pos.y - 426) * 0.35));
        world.setAttribute("transform", "translate(" + px.toFixed(1) + " " + py.toFixed(1) + ")");
      }
    }, 100);
  }

  function resolveRestore() {
    if (S.restoreWillFail) {
      S.activity = "restore-failed";
      S.error = { msg: C.restoreFailed, label: "Retry", action: "retry-restore", danger: true };
    } else {
      S.activity = "idle"; S.route = null; S.error = null; S.simOffset = { x: 0, y: 0 };
      toast("Real location restored");
    }
    render();
  }

  function dispatch(action, payload) {
    payload = payload || {};
    switch (action) {
      case "open-sheet": S.sheet = payload.sheet; render(); break;
      case "close-sheet": S.sheet = null; S.share = null; render(); break;
      case "device-tab": S.deviceTab = payload.tab; render(); break;
      case "open-health": S.sheet = "device"; S.deviceTab = "health"; render(); break;
      case "open-gpx":
        if (S.activity === "route-active" || S.activity === "route-paused") { S.error = { msg: C.importWhileRunning, label: "Stop route", action: "stop-request" }; render(); }
        else { S.sheet = "gpx-import"; render(); }
        break;
      case "search-open": S.sheet = "search"; S.search.query = ""; render(); break;
      case "recenter": S.simOffset = { x: 0, y: 0 }; toast("Map recentered"); render(); break;
      case "dismiss-error": S.error = null; render(); break;
      case "error-action": if (S.error && S.error.action) dispatch(S.error.action, {}); break;
      case "toggle-fav": {
        if (!S.place) break;
        var i = S.saved.favorites.indexOf(S.place.id);
        if (i >= 0) { S.saved.favorites.splice(i, 1); toast("Removed from favorites"); }
        else { S.saved.favorites.push(S.place.id); toast("Added to favorites"); }
        render(); break;
      }
      case "clear-place": S.place = null; S.routeMenu = false; render(); break;
      case "start-location":
        if (GP.readiness(S) !== "ready") { S.error = { msg: "Setup needed before you can simulate.", label: "Open Device", action: "open-sheet-device" }; render(); }
        else { S.activity = "fixed"; S.route = null; S.fixedAt = now(); toast("Simulating location"); render(); }
        break;
      case "open-sheet-device": S.sheet = "device"; S.deviceTab = "setup"; S.error = null; render(); break;
      case "toggle-route-menu": S.routeMenu = !S.routeMenu; render(); break;
      case "pick-route-mode": {
        var m = payload.mode, md = D.route.modes[m];
        S.route = { name: D.route.name, mode: m, distKm: D.route.distKm, speedKmh: md.speedKmh, progress: 0, reversed: false, imported: false, points: 128, from: D.route.from, to: D.route.to };
        S.activity = "route-preview"; S.routeMenu = false; render(); break;
      }
      case "update-location": S.fixedAt = now(); S.error = null; toast("Location updated"); render(); break;
      case "stop-request": S.alert = "stop-confirm"; render(); break;
      case "stop-cancel": S.alert = null; render(); break;
      case "stop-confirm": S.alert = null; S.activity = "restoring"; stopRoute(); render(); later(resolveRestore, 2400); break;
      case "retry-restore": S.restoreWillFail = false; S.error = null; S.activity = "restoring"; render(); later(resolveRestore, 2400); break;
      case "speed-dec": if (S.route) { S.route.speedKmh = Math.max(2, S.route.speedKmh - 1); render(); } break;
      case "speed-inc": if (S.route) { S.route.speedKmh = Math.min(40, S.route.speedKmh + 1); render(); } break;
      case "start-route": S.activity = "route-active"; render(); break;
      case "close-route": S.activity = "idle"; S.route = null; stopRoute(); render(); break;
      case "reverse-route": if (S.route) { S.route.reversed = !S.route.reversed; toast("Route reversed"); render(); } break;
      case "export-gpx": if (S.route) { S.share = { kind: "gpx", name: slug(S.route.name) + ".gpx", size: "18 KB" }; S.sheet = "share"; render(); } break;
      case "pause-route": S.activity = "route-paused"; stopRoute(); render(); break;
      case "resume-route": S.activity = "route-active"; render(); break;
      case "hold-position": {
        var endId = S.route && S.route.reversed ? "ferry" : "pier39";
        S.place = GP.placeById(endId); S.activity = "fixed"; S.route = null; S.fixedAt = now(); stopRoute(); toast("Holding position"); render(); break;
      }
      case "open-joystick": S.activity = "joystick"; S.route = null; S.simOffset = { x: 0, y: 0 }; S.joyHeading = "—"; stopRoute(); render(); break;
      case "close-joystick": S.activity = "idle"; S.simOffset = { x: 0, y: 0 }; stopJoy(); toast("Joystick closed"); render(); break;
      case "joy-mode": S.joystick.mode = payload.mode; S.joystick.speedKmh = D.route.modes[payload.mode].speedKmh; render(); break;
      case "joy-speed-dec": S.joystick.speedKmh = Math.max(2, S.joystick.speedKmh - 1); render(); break;
      case "joy-speed-inc": S.joystick.speedKmh = Math.min(40, S.joystick.speedKmh + 1); render(); break;
      case "pair": S.setup.pairing = "pairing"; render(); break;
      case "pair-open-settings":
        toast("Opening Settings…");
        later(function () { S.setup.pairing = "paired"; S.setup.device = "found"; toast("Paired · " + D.device.name); render(); }, 1600);
        break;
      case "pair-cancel": S.setup.pairing = "none"; toast("Pairing canceled"); render(); break;
      case "remove-pairing": S.setup = { pairing: "none", tunnel: "off", device: "none", advancedOpen: false }; toast("Pairing removed"); render(); break;
      case "tunnel-connect":
        S.setup.tunnel = "authorizing"; render();
        later(function () { S.setup.tunnel = "connecting"; render(); later(function () { S.setup.tunnel = "on"; toast("Tunnel connected"); render(); }, 1000); }, 1200);
        break;
      case "tunnel-disconnect": S.setup.tunnel = "off"; S.setup.device = "none"; toast("Tunnel disconnected"); render(); break;
      case "refresh-discovery":
        if (S.setup.tunnel !== "on") toast("Connect the tunnel first");
        else { S.setup.device = "found"; toast("1 device found"); render(); }
        break;
      case "toggle-advanced": S.setup.advancedOpen = !S.setup.advancedOpen; render(); break;
      case "run-health":
        S.health.checking = true; render();
        later(function () { S.health.checking = false; S.health.checkedAt = now(); S.health.overall = computeHealth(); toast("Health check complete"); render(); }, 900);
        break;
      case "export-diagnostics": S.share = { kind: "diagnostics", name: "geopilot-diagnostics-2026-12-16.txt", size: "24 KB" }; S.sheet = "share"; render(); break;
      case "saved-edit": S.savedEdit = !S.savedEdit; render(); break;
      case "saved-delete": {
        var id = payload.id;
        S.saved.favorites = S.saved.favorites.filter(function (x) { return x !== id; });
        S.saved.recent = S.saved.recent.filter(function (x) { return x.id !== id; });
        toast("Removed"); render(); break;
      }
      case "saved-pick": S.place = GP.placeById(payload.id); S.sheet = null; if (!isSimAct()) S.activity = "idle"; render(); break;
      case "set-units": S.settings.units = payload.units; render(); break;
      case "set-follow": S.settings.follow = !S.settings.follow; render(); break;
      case "set-china": S.settings.china = payload.china; render(); break;
      case "gpx-pick": {
        var f = D.gpxFiles.filter(function (x) { return x.name === payload.name; })[0];
        S.sheet = null;
        if (S.activity === "route-active" || S.activity === "route-paused") { S.error = { msg: C.importWhileRunning, label: "Stop route", action: "stop-request" }; }
        else if (!f.valid) { S.error = { msg: f.error, label: null, action: null }; }
        else {
          S.route = { name: f.routeName, mode: "walk", distKm: f.distKm, speedKmh: 5, progress: 0, reversed: false, imported: true, points: f.points, from: D.route.from, to: D.route.to };
          S.activity = "route-preview"; toast("Imported · " + f.points + " points");
        }
        render(); break;
      }
      case "share-target": S.sheet = null; toast("Shared via " + payload.target); render(); break;
      case "share-save": S.sheet = null; toast("Saved to Files"); render(); break;
      case "share-copy":
        var text = buildReport();
        if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(text).catch(function () {});
        S.sheet = null; toast("Report copied"); render(); break;
      case "onb-continue": S.onboarding = false; S.sheet = "device"; S.deviceTab = "setup"; render(); break;
      case "onb-skip": S.onboarding = false; render(); break;
      case "search-pick": S.place = GP.placeById(payload.id); S.sheet = null; if (!isSimAct()) S.activity = "idle"; render(); break;
      case "search-pick-coord": {
        var sc = GP.screenFor(payload.lat, payload.lon);
        S.place = { id: "pin", name: "Dropped Pin", address: GP.fmtCoord(payload.lat, payload.lon), lat: payload.lat, lon: payload.lon, x: sc.x, y: sc.y };
        S.sheet = null; if (!isSimAct()) S.activity = "idle"; render(); break;
      }
    }
  }
  function isSimAct() { return ["fixed", "route-active", "route-paused", "route-complete", "joystick"].indexOf(S.activity) >= 0; }

  function buildReport() {
    var lines = ["GeoPilot Diagnostics", "Version " + D.about.version + " · " + D.device.model + " · " + D.device.os, "Generated " + now(), "", "Health: " + S.health.overall];
    D.healthItems.forEach(function (it) { lines.push("  " + it.title + ": " + healthDetail(it.id)); });
    lines.push("", "Logs (newest first):");
    D.logs.forEach(function (l) { lines.push("  " + l[0] + " " + l[1] + " " + l[2] + " " + l[3]); });
    lines.push("", "No pairing records or keys are included.");
    return lines.join("\n");
  }
  function healthDetail(id) {
    var s = S.setup;
    if (id === "pairing") return s.pairing === "paired" ? "Paired" : "Not paired";
    if (id === "location") return S.bg === "available" ? "Authorized" : "Denied";
    if (id === "tunnel") return s.tunnel === "on" ? "Connected" : "Disconnected";
    if (id === "discover") return s.device === "found" ? "1 service" : "None";
    if (id === "dvt") return (s.tunnel === "on" && s.device === "found") ? "Connected" : "Not connected";
    if (id === "sim") return isSimAct() ? "Active" : "Idle";
    if (id === "bg") return S.bg === "available" ? "Available" : "Unavailable";
    return S.error ? S.error.msg : "None";
  }

  /* ── preset states for the inspector ── */
  function preset(name) {
    var st = GP.defaultState();
    var ferry = GP.placeById("ferry");
    function route(mode, prog, act, imported) {
      st.route = { name: imported ? "Embarcadero Walk" : D.route.name, mode: mode || "walk", distKm: D.route.distKm, speedKmh: D.route.modes[mode || "walk"].speedKmh, progress: prog || 0, reversed: false, imported: !!imported, points: 128, from: D.route.from, to: D.route.to };
      st.activity = act;
    }
    switch (name) {
      case "onboarding": st.onboarding = true; st.setup = { pairing: "none", tunnel: "off", device: "none", advancedOpen: false }; break;
      case "ready": break;
      case "setup-needed": st.setup = { pairing: "none", tunnel: "off", device: "none", advancedOpen: false }; break;
      case "attention": st.bg = "unavailable"; break;
      case "place": st.place = ferry; break;
      case "fixed": st.place = ferry; st.activity = "fixed"; break;
      case "fixed-error": st.place = ferry; st.activity = "fixed"; st.error = { msg: C.updateFailed, label: "Retry", action: "update-location" }; break;
      case "route-preview": st.place = ferry; route("walk", 0, "route-preview"); break;
      case "route-active": st.place = ferry; route("walk", 0.42, "route-active"); break;
      case "route-paused": st.place = ferry; route("walk", 0.42, "route-paused"); break;
      case "route-complete": st.place = ferry; route("walk", 1, "route-complete"); break;
      case "joystick": st.place = ferry; st.activity = "joystick"; st.simOffset = { x: 26, y: -18 }; st.joyHeading = "NE · 42°"; break;
      case "device-setup": st.sheet = "device"; st.deviceTab = "setup"; st.setup = { pairing: "none", tunnel: "off", device: "none", advancedOpen: false }; break;
      case "device-pin": st.sheet = "device"; st.deviceTab = "setup"; st.setup = { pairing: "pairing", tunnel: "off", device: "none", advancedOpen: false }; break;
      case "device-tunnel": st.sheet = "device"; st.deviceTab = "setup"; st.setup = { pairing: "paired", tunnel: "authorizing", device: "none", advancedOpen: false }; break;
      case "device-found": st.sheet = "device"; st.deviceTab = "setup"; break;
      case "device-health": st.sheet = "device"; st.deviceTab = "health"; break;
      case "device-health-attention": st.sheet = "device"; st.deviceTab = "health"; st.bg = "unavailable"; st.health.overall = "attention"; break;
      case "device-diagnostics": st.sheet = "device"; st.deviceTab = "diagnostics"; break;
      case "share-diagnostics": st.sheet = "share"; st.share = { kind: "diagnostics", name: "geopilot-diagnostics-2026-12-16.txt", size: "24 KB" }; break;
      case "share-gpx": st.place = ferry; route("walk", 0, "route-preview"); st.sheet = "share"; st.share = { kind: "gpx", name: "embarcadero-walk.gpx", size: "18 KB" }; break;
      case "gpx-import": st.sheet = "gpx-import"; break;
      case "gpx-success": st.place = ferry; route("walk", 0, "route-preview", true); break;
      case "gpx-error": st.error = { msg: D.gpxFiles[1].error, label: null, action: null }; break;
      case "gpx-running": st.place = ferry; route("walk", 0.4, "route-active"); st.error = { msg: C.importWhileRunning, label: "Stop route", action: "stop-request" }; break;
      case "saved": st.sheet = "saved"; break;
      case "settings": st.sheet = "settings"; break;
      case "stop-confirm": st.place = ferry; st.activity = "fixed"; st.alert = "stop-confirm"; break;
      case "restoring": st.activity = "restoring"; break;
      case "restore-failed": st.activity = "restore-failed"; st.restoreWillFail = true; st.error = { msg: C.restoreFailed, label: "Retry", action: "retry-restore", danger: true }; break;
      case "error-banner": st.place = ferry; st.activity = "fixed"; st.error = { msg: C.updateFailed, label: "Open Device", action: "open-sheet-device" }; break;
    }
    return st;
  }

  function mount(el) {
    wrap = el;
    wrap.addEventListener("click", function (e) {
      var t = e.target.closest("[data-action]");
      if (t) {
        var payload = null;
        if (t.dataset.payload) { try { payload = JSON.parse(t.dataset.payload); } catch (err) { payload = null; } }
        dispatch(t.dataset.action, payload);
        return;
      }
      var map = e.target.closest("[data-map-layer]");
      if (map && !S.sheet && !S.alert && !S.onboarding) {
        var svg = map.querySelector(".map-svg"), rect = svg.getBoundingClientRect();
        var world = svg.querySelector(".map-world"), tr = world.getAttribute("transform") || "translate(0 0)";
        var m = /translate\(([-\d.]+) ([-\d.]+)\)/.exec(tr), panx = m ? +m[1] : 0, pany = m ? +m[2] : 0;
        var x = (e.clientX - rect.left) / rect.width * 393 - panx, y = (e.clientY - rect.top) / rect.height * 852 - pany;
        var co = GP.coordAt(x, y);
        S.place = { id: "pin", name: "Dropped Pin", address: GP.fmtCoord(co.lat, co.lon), lat: co.lat, lon: co.lon, x: x, y: y };
        if (!isSimAct()) S.activity = "idle";
        render();
      }
    });
    wrap.addEventListener("input", function (e) {
      if (e.target.id === "gp-search-input") { S.search.query = e.target.value; render(); }
    });
    wrap.addEventListener("pointerdown", function (e) {
      if (e.target.closest("[data-joy-knob]")) { e.preventDefault(); startJoyDrag(e); }
    });
    render();
  }

  GP.preset = preset;

  return {
    mount: mount,
    jump: function (name) { clearTimers(); var rt = S.reduceTransparency, ic = S.increaseContrast; S = preset(name); S.theme = GP.interactiveTheme || "light"; S.reduceTransparency = rt; S.increaseContrast = ic; render(); },
    setTheme: function (t) { GP.interactiveTheme = t; S.theme = t; render(); },
    setReduceTransparency: function (v) { S.reduceTransparency = v; render(); },
    setIncreaseContrast: function (v) { S.increaseContrast = v; render(); },
    reset: function () { clearTimers(); var rt = S.reduceTransparency, ic = S.increaseContrast; S = GP.defaultState(); S.theme = GP.interactiveTheme || "light"; S.reduceTransparency = rt; S.increaseContrast = ic; render(); },
    state: function () { return S; }
  };
})();
