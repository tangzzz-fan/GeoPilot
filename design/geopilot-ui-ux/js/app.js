/* GeoPilot app renderer + state machine. One renderApp(state) builds the screen
   for both the live interactive handset and every static gallery frame, so content
   and craft stay identical. All copy is the real English wording from the docs. */
window.GP = window.GP || {};

(function () {
  var D = GP.data, C = D.copy;

  /* ── icons: one coherent stroke family (SF Symbols-like) ── */
  var P = {
    search: '<circle cx="11" cy="11" r="7"/><path d="M16.5 16.5 21 21"/>',
    xmark: '<path d="M6 6l12 12M18 6 6 18"/>',
    chevR: '<path d="M9 6l6 6-6 6"/>',
    chevD: '<path d="M6 9l6 6 6-6"/>',
    star: '<path d="M12 3.2l2.6 5.5 6 .8-4.4 4.2 1.1 6-5.3-3-5.3 3 1.1-6L3.4 9.5l6-.8z"/>',
    locate: '<circle cx="12" cy="12" r="7"/><circle cx="12" cy="12" r="2.4"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/>',
    ellipsis: '<circle cx="5" cy="12" r="1.7"/><circle cx="12" cy="12" r="1.7"/><circle cx="19" cy="12" r="1.7"/>',
    iphone: '<rect x="7" y="2" width="10" height="20" rx="2.4"/><path d="M11 18.4h2"/>',
    tunnel: '<path d="M10 8H7a4 4 0 0 0 0 8h3M14 8h3a4 4 0 0 1 0 8h-3M9 12h6"/>',
    antenna: '<path d="M12 12v9"/><path d="M5 9a9 9 0 0 1 14 0M8 12a5 5 0 0 1 8 0"/><circle cx="12" cy="12" r="1.4"/>',
    check: '<circle cx="12" cy="12" r="9"/><path d="M8 12.2l2.8 2.8L16 9.4"/>',
    checkFill: '<circle cx="12" cy="12" r="10" fill="currentColor" stroke="none"/><path d="M7.5 12.3l3 3L16.5 9" stroke="#fff" stroke-width="2"/>',
    warn: '<path d="M12 3.4 21 19H3z"/><path d="M12 9.5v4.6"/><circle cx="12" cy="16.8" r=".6" fill="currentColor"/>',
    warnFill: '<path d="M12 3 21.5 19.5H2.5z" fill="currentColor" stroke="none"/><path d="M12 9v5" stroke="#fff" stroke-width="2"/><circle cx="12" cy="16.6" r="1" fill="#fff" stroke="none"/>',
    xoct: '<path d="M8 3h8l5 5v8l-5 5H8l-5-5V8z"/><path d="M9.5 9.5l5 5M14.5 9.5l-5 5"/>',
    play: '<path d="M8 5.5l11 6.5-11 6.5z" fill="currentColor" stroke="none"/>',
    pause: '<path d="M7 5h3.2v14H7zM13.8 5H17v14h-3.2z" fill="currentColor" stroke="none"/>',
    reverse: '<path d="M9 14 4 9l5-5"/><path d="M4 9h11a5 5 0 0 1 0 10h-4"/>',
    stop: '<rect x="6" y="6" width="12" height="12" rx="2.4" fill="currentColor" stroke="none"/>',
    share: '<path d="M12 3v12M8 7l4-4 4 4"/><path d="M5 12v7h14v-7"/>',
    doc: '<path d="M7 3h7l4 4v14H7z"/><path d="M14 3v4h4M9.5 12h5M9.5 15.5h5"/>',
    folder: '<path d="M3 7h6l2 2h10v10H3z"/>',
    gear: '<circle cx="12" cy="12" r="3.2"/><path d="M12 2.5v2.6M12 18.9v2.6M2.5 12h2.6M18.9 12h2.6M5 5l1.8 1.8M17.2 17.2 19 19M19 5l-1.8 1.8M6.8 17.2 5 19"/>',
    bookmark: '<path d="M6 3h12v18l-6-4-6 4z"/>',
    joystick: '<path d="M12 3v6"/><circle cx="12" cy="11" r="3"/><path d="M5 20h14M8.5 20l1.8-5.4M15.5 20l-1.8-5.4"/>',
    walk: '<circle cx="13.5" cy="4" r="1.8"/><path d="M13 7.5l-2.2 4.8 3 2.7 1 6M10.8 12.3 8 14.5M13.2 9.8l3 1.8"/>',
    cycle: '<circle cx="6" cy="17" r="3.4"/><circle cx="18" cy="17" r="3.4"/><path d="M6 17l4-8h5l3 8M10 9h4.5"/>',
    drive: '<path d="M5 11l1.6-4.2h10.8L19 11"/><rect x="3" y="11" width="18" height="6" rx="2"/><circle cx="7.5" cy="17" r="1.4"/><circle cx="16.5" cy="17" r="1.4"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5"/><circle cx="12" cy="8" r=".6" fill="currentColor"/>',
    refresh: '<path d="M20 12a8 8 0 1 1-2.3-5.6"/><path d="M20 4v4h-4"/>',
    shield: '<path d="M12 3l7 3v6c0 4-3 7-7 9-4-2-7-5-7-9V6z"/><circle cx="12" cy="11" r="1.6"/><path d="M12 12.6V15"/>',
    minus: '<path d="M6 12h12"/>',
    plus: '<path d="M12 6v12M6 12h12"/>',
    trash: '<path d="M5 7h14M9 7V5h6v2M7 7l1 13h8l1-13"/>',
    flag: '<path d="M5 3v18"/><path d="M5 4h14l-2.2 4L19 12H5"/>',
    pin: '<path d="M12 21s7-6.3 7-11a7 7 0 1 0-14 0c0 4.7 7 11 7 11z"/><circle cx="12" cy="10" r="2.5"/>',
    arrowR: '<path d="M5 12h14M13 6l6 6-6 6"/>',
    airdrop: '<path d="M8.5 13.5a5 5 0 0 1 7 0M5.5 10.5a9 9 0 0 1 13 0"/><path d="M12 15l3.5 6h-7z" fill="currentColor" stroke="none"/>',
    message: '<path d="M4 5h16v11H9l-5 4z"/>',
    mail: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3.5 7l8.5 6 8.5-6"/>',
    note: '<path d="M6 3h12v18H6z"/><path d="M9 8h6M9 12h6M9 16h3"/>',
    copy: '<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V5h10"/>',
    map: '<path d="M9 4 3 6v14l6-2 6 2 6-2V4l-6 2z"/><path d="M9 4v14M15 6v14"/>',
    radius: '<circle cx="12" cy="12" r="2" fill="currentColor" stroke="none"/><path d="M7.5 7.5a6.4 6.4 0 0 0 0 9M16.5 7.5a6.4 6.4 0 0 1 0 9M4.6 4.6a10.5 10.5 0 0 0 0 14.8M19.4 4.6a10.5 10.5 0 0 1 0 14.8"/>'
  };
  GP.icon = function (name, extra) {
    var filled = /Fill$/.test(name);
    return '<svg class="od-icon ' + (extra || "") + '" viewBox="0 0 24 24" fill="' + (filled ? "currentColor" : "none") +
      '" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">' +
      (P[name] || "") + "</svg>";
  };
  var I = GP.icon;

  GP.esc = function (s) {
    return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c];
    });
  };

  /* ── formatting ── */
  function imperial(st) { return st.settings.units === "imperial"; }
  GP.fmtDist = function (st, km) { return imperial(st) ? (km * 0.621371).toFixed(1) + " mi" : km.toFixed(1) + " km"; };
  GP.fmtSpeed = function (st, kmh) { return imperial(st) ? (kmh * 0.621371).toFixed(1) + " mph" : kmh.toFixed(1) + " km/h"; };
  GP.fmtCoord = function (lat, lon) { return lat.toFixed(4) + ", " + lon.toFixed(4); };
  function etaMin(distKm, speed) { return Math.max(1, Math.round(distKm / speed * 60)); }
  function modeIcon(m) { return m === "cycle" ? "cycle" : m === "drive" ? "drive" : "walk"; }
  function modeLabel(m) { return D.route.modes[m].label; }

  /* ── state ── */
  GP.defaultState = function () {
    return {
      theme: "light", activity: "idle", place: null, route: null,
      setup: { pairing: "paired", tunnel: "on", device: "found", advancedOpen: false },
      deviceTab: "setup", sheet: null, share: null, alert: null, error: null, toast: null,
      onboarding: false, health: { overall: "ok", checkedAt: "12:06", checking: false },
      saved: { favorites: D.saved.favorites.slice(), recent: D.saved.recent.slice() },
      settings: { units: "metric", follow: true, china: "auto" },
      joystick: { mode: "walk", speedKmh: 5 }, simOffset: { x: 0, y: 0 },
      search: { query: "" }, bg: "available", fixedAt: "12:05", restoreWillFail: false,
      savedEdit: false, routeMenu: false, joyHeading: "—",
      reduceTransparency: false, increaseContrast: false
    };
  };
  GP.readiness = function (st) {
    return (st.setup.pairing === "paired" && st.setup.tunnel === "on" && st.setup.device === "found") ? "ready" : "setup-needed";
  };
  function isSim(st) { return ["fixed", "route-active", "route-paused", "route-complete", "joystick"].indexOf(st.activity) >= 0; }
  function modeName(st) {
    if (st.activity === "fixed") return "Fixed";
    if (st.activity === "joystick") return "Joystick";
    if (st.route) return modeLabel(st.route.mode);
    return "";
  }
  GP.pill = function (st) {
    if (st.activity === "restoring") return { dot: "dot-restoring", spin: true, label: "Restoring real location…" };
    if (st.activity === "restore-failed") return { dot: "dot-attention", icon: "warn", label: "Restore failed · tap to retry" };
    if (st.activity === "route-paused") return { dot: "dot-sim", icon: "pause", label: "Route paused · simulating" };
    if (isSim(st)) return { dot: "dot-sim", icon: "radius", label: "Simulating · " + modeName(st) };
    if (GP.readiness(st) === "setup-needed") return { dot: "dot-setup", icon: "warn", label: "Setup needed" };
    if (st.bg === "unavailable" || st.error) return { dot: "dot-attention", icon: "warn", label: "Needs attention" };
    return { dot: "dot-ready", icon: "check", label: "Ready" };
  };

  /* ── small components ── */
  function btn(action, label, cls, icon, payload) {
    return '<button type="button" class="btn ' + (cls || "") + '" data-action="' + action + '"' +
      (payload ? " data-payload='" + GP.esc(JSON.stringify(payload)) + "'" : "") + ">" +
      (icon ? I(icon) : "") + "<span>" + label + "</span></button>";
  }
  function toggle(on, action, label) {
    return '<button type="button" class="toggle ' + (on ? "on" : "") + '" role="switch" aria-checked="' + on + '" aria-label="' + GP.esc(label) + '" data-action="' + action + '"></button>';
  }
  function stepper(value, dec, inc, disabledDec, disabledInc) {
    return '<div class="stepper">' +
      '<button type="button" data-action="' + dec + '" aria-label="Decrease speed"' + (disabledDec ? " disabled" : "") + ">" + I("minus") + "</button>" +
      '<span class="step-val">' + value + "</span>" +
      '<button type="button" data-action="' + inc + '" aria-label="Increase speed"' + (disabledInc ? " disabled" : "") + ">" + I("plus") + "</button></div>";
  }
  function row(icon, tint, title, sub, action, trailing, payload) {
    return '<button type="button" class="row" data-action="' + action + '"' + (payload ? " data-payload='" + GP.esc(JSON.stringify(payload)) + "'" : "") + ">" +
      (icon ? '<span class="row-icon" style="background:' + tint + '">' + I(icon) + "</span>" : "") +
      '<span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">' + title + "</span>" +
      (sub ? '<span class="row-sub">' + sub + "</span>" : "") + "</span>" + (trailing || I("chevR", "chev")) + "</button>";
  }

  /* ── top stack ── */
  function renderTop(st) {
    var p = GP.pill(st);
    var pillIcon = p.spin ? '<span class="pill-spin"></span>' : (p.icon ? I(p.icon) : "");
    return '<div class="top-stack">' +
      '<div class="top-glass glass-group material">' +
      '<div class="search-row">' +
      '<button type="button" class="search-field" data-action="search-open" aria-label="Search place or latitude, longitude">' +
      I("search") + '<span style="flex:1;text-align:left;font-size:16px;color:var(--text-tertiary)">Search place or lat, lon</span></button>' +
      '<button type="button" class="tools-btn" data-action="open-sheet" data-payload=\'{"sheet":"tools"}\' aria-label="More tools">' + I("ellipsis") + "</button>" +
      "</div>" +
      '<div class="glass-sep"></div>' +
      '<button type="button" class="readiness-pill" data-action="open-sheet" data-payload=\'{"sheet":"device"}\' aria-label="' + GP.esc(p.label) + '. Open Device.">' +
      '<span class="dot ' + p.dot + '"></span>' + pillIcon + '<span class="pill-label">' + p.label + "</span>" + I("chevR", "chev") + "</button>" +
      "</div>" +
      (st.error ? renderErrorBanner(st) : "") +
      "</div>" +
      '<div class="map-quick"><button type="button" class="locate-btn material glass--clear" data-action="recenter" aria-label="Recenter map">' + I("locate") + "</button></div>";
  }
  function renderErrorBanner(st) {
    var e = st.error;
    return '<div class="error-banner ' + (e.danger ? "is-danger" : "") + '" role="alert">' + I(e.danger ? "xoct" : "warn") +
      '<span class="eb-main"><span class="eb-msg">' + GP.esc(e.msg) + "</span>" +
      (e.action ? '<button type="button" class="eb-action" data-action="error-action">' + GP.esc(e.label || "Retry") + "</button>" : "") +
      "</span>" +
      '<button type="button" class="eb-close" data-action="dismiss-error" aria-label="Dismiss error">' + I("xmark") + "</button></div>";
  }

  /* ── context deck ── */
  function renderDeck(st) {
    if (st.onboarding) return "";
    var a = st.activity, inner = "";
    if (a === "idle") inner = st.place ? deckPlace(st) : (GP.readiness(st) === "setup-needed" ? deckSetup(st) : (st.bg === "unavailable" ? deckAttention(st) : deckReady(st)));
    else if (a === "fixed") inner = deckFixed(st);
    else if (a === "route-preview") inner = deckRoutePreview(st);
    else if (a === "route-active" || a === "route-paused" || a === "route-complete") inner = deckRouteRun(st);
    else if (a === "joystick") inner = deckJoystick(st);
    else if (a === "restoring") inner = deckRestoring(st);
    else if (a === "restore-failed") inner = deckRestoreFailed(st);
    return '<div class="deck"><div class="deck-card material">' + inner + "</div></div>";
  }
  function deckReady(st) {
    return '<div class="deck-head">' + I("check", "h-ok") + '<span class="deck-title">Ready to simulate</span></div>' +
      '<p class="deck-sub" style="margin:0">' + C.readyHint + "</p>" +
      '<div class="deck-actions">' + btn("open-joystick", "Joystick", "btn-secondary btn-sm", "joystick") +
      btn("open-sheet", "Saved Places", "btn-secondary btn-sm", "bookmark", { sheet: "saved" }) + "</div>";
  }
  function deckSetup(st) {
    return '<div class="deck-head">' + I("warn", "h-warn") + '<span class="deck-title">Setup needed</span></div>' +
      '<p class="deck-sub" style="margin:0">' + C.setupHint + "</p>" +
      '<div class="deck-actions">' + btn("open-sheet", "Open Device", "btn-primary", "iphone", { sheet: "device" }) + "</div>";
  }
  function deckAttention(st) {
    return '<div class="deck-head">' + I("warn", "h-warn") + '<span class="deck-title">Needs attention</span></div>' +
      '<p class="deck-sub" style="margin:0">' + C.bgUnavailable + "</p>" +
      '<div class="deck-actions">' + btn("open-sheet", "Open Settings", "btn-tinted btn-sm", "gear", { sheet: "settings" }) +
      btn("open-health", "View Health", "btn-secondary btn-sm", "check") + "</div>";
  }
  function deckPlace(st) {
    var p = st.place, fav = st.saved.favorites.indexOf(p.id) >= 0;
    var startLabel = "Start Location";
    var chips = st.routeMenu ? '<div class="mode-chips" style="margin-top:12px">' +
      ["walk", "cycle", "drive"].map(function (m) {
        return '<button type="button" class="mode-chip" data-action="pick-route-mode" data-payload=\'{"mode":"' + m + '"}\'>' + I(modeIcon(m)) + "<span>" + modeLabel(m) + "</span></button>";
      }).join("") + "</div>" : "";
    return '<div class="deck-head" style="margin-bottom:6px">' +
      '<span class="od-fill od-stack" style="--od-gap:2px"><span class="place-name">' + GP.esc(p.name) + "</span>" +
      '<span class="place-addr">' + GP.esc(p.address) + "</span>" +
      '<span class="place-coords">' + GP.fmtCoord(p.lat, p.lon) + "</span></span>" +
      '<button type="button" class="fav-btn ' + (fav ? "on" : "") + '" data-action="toggle-fav" aria-label="' + (fav ? "Remove from favorites" : "Add to favorites") + '" aria-pressed="' + fav + '">' + I("star") + "</button>" +
      '<button type="button" class="deck-close" data-action="clear-place" aria-label="Close place">' + I("xmark") + "</button></div>" +
      chips +
      '<div class="deck-actions">' + btn("start-location", startLabel, "btn-primary", "pin") +
      btn("toggle-route-menu", "Route", "btn-secondary", "map") + "</div>";
  }
  function deckFixed(st) {
    var p = st.place || { lat: 37.7955, lon: -122.3937, name: "Simulated location" };
    return '<div class="deck-head"><span class="state-dot live"></span>' +
      '<span class="deck-title">Simulating · Fixed</span>' +
      '<span class="deck-sub od-nowrap">Updated ' + st.fixedAt + "</span></div>" +
      '<div class="stat-line"><span class="telemetry telemetry-big">' + GP.fmtCoord(p.lat, p.lon) + "</span></div>" +
      '<p class="deck-sub" style="margin:4px 0 0">' + GP.esc(p.name) + "</p>" +
      '<div class="deck-actions">' + btn("update-location", "Update Location", "btn-tinted", "refresh") + "</div>" +
      '<div class="deck-row2">' + btn("stop-request", "Stop &amp; Restore Real Location", "btn-destructive", "stop") + "</div>";
  }
  function deckRoutePreview(st) {
    var r = st.route, m = D.route.modes[r.mode];
    return '<div class="deck-head">' + I(modeIcon(r.mode), "h-idle") +
      '<span class="od-fill od-stack" style="--od-gap:1px"><span class="deck-title">' + GP.esc(r.name) + "</span>" +
      '<span class="deck-sub">' + modeLabel(r.mode) + " · " + GP.fmtDist(st, r.distKm) + " · ~" + etaMin(r.distKm, r.speedKmh) + " min</span></span>" +
      '<button type="button" class="deck-close" data-action="close-route" aria-label="Close route preview">' + I("xmark") + "</button></div>" +
      (r.imported ? '<p class="deck-sub" style="margin:0 0 8px;color:var(--route)">' + I("info") + " " + C.importedNotSaved + " · " + r.points + " points</p>" : "") +
      '<div class="od-row" style="justify-content:space-between;margin:4px 0 2px"><span class="deck-sub">Speed</span>' +
      stepper(GP.fmtSpeed(st, r.speedKmh), "speed-dec", "speed-inc", r.speedKmh <= 2, r.speedKmh >= 40) + "</div>" +
      '<div class="deck-actions">' + btn("start-route", "Start " + modeLabel(r.mode), "btn-primary", "play") + "</div>" +
      '<div class="deck-row2">' + btn("reverse-route", "Reverse", "btn-secondary btn-sm", "reverse") +
      btn("export-gpx", "Export GPX", "btn-secondary btn-sm", "share") + "</div>";
  }
  function deckRouteRun(st) {
    var r = st.route, done = st.activity === "route-complete", paused = st.activity === "route-paused";
    var remain = r.distKm * (1 - r.progress);
    var head = done
      ? '<div class="deck-head">' + I("checkFill", "h-ok") + '<span class="deck-title">Arrived at ' + GP.esc(r.reversed ? r.from : r.to) + "</span></div>"
      : '<div class="deck-head"><span class="state-dot live"></span><span class="deck-title">' + (paused ? "Route paused" : "Simulating · " + modeLabel(r.mode)) + "</span>" +
        '<span class="deck-sub od-nowrap">' + (paused ? "Still simulating" : GP.fmtSpeed(st, r.speedKmh)) + "</span></div>";
    var progress = '<div class="progress"><div class="progress-fill" style="width:' + Math.round(r.progress * 100) + '%"></div></div>' +
      '<div class="route-meta"><span class="telemetry remain">' + GP.fmtDist(st, remain) + ' remaining</span>' +
      '<span class="deck-sub od-nowrap">' + Math.round(r.progress * 100) + "%</span></div>";
    var controls = done
      ? '<div class="deck-actions">' + btn("hold-position", "Hold Position", "btn-tinted", "pin") + "</div>" +
        '<div class="deck-row2">' + btn("stop-request", "Stop &amp; Restore Real Location", "btn-destructive", "stop") + "</div>"
      : '<div class="deck-actions">' + btn(paused ? "resume-route" : "pause-route", paused ? "Resume" : "Pause", "btn-primary", paused ? "play" : "pause") +
        btn("reverse-route", "Reverse", "btn-secondary", "reverse") + "</div>" +
        '<div class="deck-row2">' + btn("stop-request", "Stop &amp; Restore Real Location", "btn-destructive", "stop") + "</div>";
    return head + progress + controls;
  }
  function deckJoystick(st) {
    var j = st.joystick;
    var base = st.place || { lat: 37.7955, lon: -122.3937 };
    var pos = GP.simMarkerPos(st), co = GP.coordAt(pos.x, pos.y);
    return '<div class="deck-head"><span class="state-dot live"></span><span class="deck-title">Simulating · Joystick</span>' +
      '<button type="button" class="deck-close" data-action="close-joystick" aria-label="Close joystick">' + I("xmark") + "</button></div>" +
      '<div class="mode-chips">' + ["walk", "cycle", "drive"].map(function (m) {
        return '<button type="button" class="mode-chip ' + (j.mode === m ? "active" : "") + '" data-action="joy-mode" data-payload=\'{"mode":"' + m + '"}\'>' + I(modeIcon(m)) + "<span>" + modeLabel(m) + "</span></button>";
      }).join("") + "</div>" +
      '<div class="od-row" style="justify-content:space-between;margin-top:10px"><span class="deck-sub">Speed</span>' +
      stepper(GP.fmtSpeed(st, j.speedKmh), "joy-speed-dec", "joy-speed-inc", j.speedKmh <= 2, j.speedKmh >= 40) + "</div>" +
      '<div class="joy-pad" data-joy-pad><div class="joy-knob" data-joy-knob role="slider" aria-label="Joystick direction" aria-valuetext="Centered">' + I("joystick") + "</div></div>" +
      '<div class="joy-readout"><span class="deck-sub">Heading <span class="telemetry joy-heading">' + st.joyHeading + "</span></span>" +
      '<span class="telemetry joy-coords">' + GP.fmtCoord(co.lat, co.lon) + "</span></div>" +
      '<div class="deck-row2" style="margin-top:10px">' + btn("stop-request", "Stop &amp; Restore Real Location", "btn-destructive", "stop") + "</div>";
  }
  function deckRestoring(st) {
    return '<div class="deck-head"><span class="spinner"></span><span class="deck-title">Restoring real location…</span></div>' +
      '<p class="deck-sub" style="margin:0">This takes a few seconds. Keep GeoPilot open.</p>';
  }
  function deckRestoreFailed(st) {
    return '<div class="deck-head">' + I("xoct", "h-bad") + '<span class="deck-title">Restore failed</span></div>' +
      '<p class="deck-sub" style="margin:0 0 4px">' + C.restoreFailed + "</p>" +
      '<div class="deck-actions">' + btn("retry-restore", "Retry", "btn-primary", "refresh") + "</div>" +
      '<div class="deck-row2">' + btn("stop-request", "Stop &amp; Restore Real Location", "btn-destructive-text", "stop") + "</div>";
  }

  /* ── sheets ── */
  function sheetHead(title, extra) {
    return '<div class="sheet-grabber"></div><div class="sheet-head"><span class="sheet-title">' + title + "</span>" +
      (extra || "") + '<button type="button" class="sheet-close" data-action="close-sheet" aria-label="Close">' + I("xmark") + "</button></div>";
  }
  function renderSheet(st) {
    if (!st.sheet) return "";
    var body = "", tall = false, headExtra = "";
    if (st.sheet === "device") { tall = true; body = deviceBody(st); headExtra = ""; }
    else if (st.sheet === "saved") body = savedBody(st);
    else if (st.sheet === "settings") body = settingsBody(st);
    else if (st.sheet === "tools") body = toolsBody(st);
    else if (st.sheet === "gpx-import") body = gpxBody(st);
    else if (st.sheet === "share") body = shareBody(st);
    var tabs = st.sheet === "device" ? '<div class="device-tabs"><div class="segmented" role="tablist">' +
      ["setup", "health", "diagnostics"].map(function (t) {
        var lbl = t === "setup" ? "Setup" : t === "health" ? "Health" : "Diagnostics";
        return '<button type="button" class="seg ' + (st.deviceTab === t ? "active" : "") + '" role="tab" aria-selected="' + (st.deviceTab === t) + '" data-action="device-tab" data-payload=\'{"tab":"' + t + '"}\'>' + lbl + "</button>";
      }).join("") + "</div></div>" : "";
    var title = { device: "Device", saved: "Saved Places", settings: "Settings", tools: "Tools", "gpx-import": "Import GPX Route", share: "Share" }[st.sheet];
    var editBtn = st.sheet === "saved" ? '<button type="button" class="link-btn" data-action="saved-edit" style="margin-right:auto;margin-left:8px">' + (st.savedEdit ? "Done" : "Edit") + "</button>" : "";
    return '<button type="button" class="sheet-scrim" data-action="close-sheet" aria-label="Close sheet" tabindex="-1"></button>' +
      '<section class="sheet ' + (tall ? "tall" : "") + '" role="dialog" aria-modal="true" aria-label="' + title + '">' +
      sheetHead(title, editBtn) + tabs + '<div class="sheet-body">' + body + "</div></section>";
  }

  function deviceBody(st) {
    if (st.deviceTab === "health") return healthBody(st);
    if (st.deviceTab === "diagnostics") return diagBody(st);
    return setupBody(st);
  }
  function stepWrap(n, title, state, badge, body) {
    var cls = state === "done" ? "done" : state === "active" ? "active" : "";
    var num = state === "done" ? I("check") : n;
    return '<div class="step ' + cls + '"><div class="step-head"><span class="step-num">' + num + "</span>" +
      '<span class="step-title">' + title + "</span>" + (badge || "") + "</div>" + body + "</div>";
  }
  function setupBody(st) {
    var s = st.setup, out = "";
    // Step 1 pairing
    var pState = s.pairing === "paired" ? "done" : (s.pairing === "pairing" ? "active" : (GP.readiness(st) === "setup-needed" ? "active" : ""));
    var pBadge = s.pairing === "paired" ? '<span class="step-badge badge-ok">Paired</span>' : (s.pairing === "pairing" ? '<span class="step-badge badge-warn">Pairing…</span>' : "");
    var pBody;
    if (s.pairing === "none") pBody = '<p class="step-body">Pair GeoPilot with this iPhone to enable location simulation. Turn on Developer Mode first: Settings → Privacy &amp; Security → Developer Mode.</p>' + btn("pair", "Pair This iPhone", "btn-primary", "iphone");
    else if (s.pairing === "pairing") pBody = '<div class="pin-display">' + D.pairing.pin.slice(0, 3) + " " + D.pairing.pin.slice(3) + '</div><p class="pin-note">Enter this PIN on this iPhone when prompted.</p>' +
      '<p class="step-meta">Listening on port ' + D.pairing.port + " · waiting for pairing…</p>" +
      '<div class="btn-row">' + btn("pair-open-settings", "Open Settings", "btn-primary", "gear") + btn("pair-cancel", "Cancel", "btn-secondary") + "</div>";
    else pBody = '<p class="step-body">' + D.device.name + " · " + D.pairing.pairedAt + "</p>" + btn("remove-pairing", "Remove Pairing", "btn-destructive-text btn-sm", "trash");
    out += stepWrap(1, "Pair this iPhone", pState, pBadge, pBody);
    // Step 2 tunnel
    var tState = s.tunnel === "on" ? "done" : (s.pairing === "paired" ? "active" : "");
    var tBadge = s.tunnel === "on" ? '<span class="step-badge badge-ok">Connected</span>' : (s.tunnel === "error" ? '<span class="step-badge badge-warn">Error</span>' : (s.tunnel === "authorizing" || s.tunnel === "connecting" ? '<span class="step-badge badge-warn">Connecting…</span>' : ""));
    var tBody;
    if (s.tunnel === "off") tBody = '<p class="step-body">The built-in tunnel connects GeoPilot to this iPhone over a local loopback network (' + D.tunnel.subnet + "). No remote service is involved.</p>" + btn("tunnel-connect", "Connect", "btn-primary", "tunnel");
    else if (s.tunnel === "authorizing") tBody = '<div class="od-row" style="gap:10px"><span class="spinner"></span><p class="step-body" style="margin:0">Waiting for VPN authorization… Allow “GeoPilot” to add a VPN configuration in the system prompt.</p></div>';
    else if (s.tunnel === "connecting") tBody = '<div class="od-row" style="gap:10px"><span class="spinner"></span><p class="step-body" style="margin:0">Connecting…</p></div>';
    else if (s.tunnel === "error") tBody = '<p class="step-body">Tunnel connection failed. Check that this iPhone is unlocked, then retry.</p>' + btn("tunnel-connect", "Retry", "btn-primary", "refresh");
    else tBody = '<p class="step-body">Connected · <span class="telemetry">' + D.tunnel.endpoint + "</span></p>" + btn("tunnel-disconnect", "Disconnect", "btn-secondary btn-sm");
    out += stepWrap(2, "Connect built-in tunnel", tState, tBadge, tBody);
    // Step 3 device
    var dState = s.device === "found" ? "done" : (s.tunnel === "on" ? "active" : "");
    var dBadge = s.device === "found" ? '<span class="step-badge badge-ok">1 found</span>' : "";
    var dBody = s.device === "found"
      ? '<div class="group" style="margin:8px 0 0"><div class="row" style="cursor:default"><span class="row-icon" style="background:var(--signal)">' + I("iphone") + '</span><span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">' + D.device.name + '</span><span class="row-sub">' + D.device.model + " · _remotepairing._tcp</span></span>" + I("checkFill", "h-ok") + "</div></div>" + btn("refresh-discovery", "Refresh Device Discovery", "btn-secondary btn-sm", "refresh")
      : '<p class="step-body">' + C.noServices + "</p>" + btn("refresh-discovery", "Refresh Device Discovery", "btn-primary", "antenna");
    out += stepWrap(3, "Find device", dState, dBadge, dBody);
    // advanced
    out += '<button type="button" class="adv-toggle ' + (s.advancedOpen ? "open" : "") + '" data-action="toggle-advanced" aria-expanded="' + s.advancedOpen + '">' + I("chevR") + " Advanced · manual endpoint</button>";
    if (s.advancedOpen) {
      out += '<div class="adv-fields"><div class="field"><label for="adv-host">Host</label><input id="adv-host" value="' + D.tunnel.endpoint + '" readonly></div>' +
        '<div class="field"><label for="adv-port">Port</label><input id="adv-port" value="' + D.pairing.port + '" readonly></div></div>' +
        '<p class="group-note" style="margin:8px 4px 0">Manual endpoint is for debugging. Discovery normally fills this automatically.</p>';
    }
    return out;
  }
  function healthBody(st) {
    var overall = st.health.overall, checking = st.health.checking;
    var oIcon = overall === "ok" ? "checkFill" : overall === "error" ? "xoct" : "warnFill";
    var oTitle = overall === "ok" ? "All checks passed" : overall === "error" ? "Connection error" : "Needs attention";
    var rows = D.healthItems.map(function (it) {
      var status = healthStatus(st, it.id);
      var icon = status.level === "ok" ? "check" : status.level === "bad" ? "xoct" : status.level === "warn" ? "warn" : "info";
      return '<div class="health-row">' + I(icon, "h-icon h-" + status.level) +
        '<span class="h-main od-stack" style="--od-gap:1px"><span class="h-title">' + it.title + '</span><span class="h-detail">' + status.detail + "</span></span></div>";
    }).join("");
    return '<div class="health-overall ' + overall + '">' + (checking ? '<span class="spinner"></span>' : I(oIcon)) +
      '<span class="od-stack" style="--od-gap:1px"><span class="ho-title">' + (checking ? "Checking…" : oTitle) + '</span><span class="ho-sub">Checked at ' + st.health.checkedAt + "</span></span></div>" +
      '<div class="group">' + rows + "</div>" +
      btn("run-health", "Run Health Check", "btn-primary", "refresh") +
      '<div class="btn-row" style="margin-top:8px">' + btn("refresh-discovery", "Refresh Discovery", "btn-secondary btn-sm", "antenna") +
      btn("export-diagnostics", "Export Diagnostics", "btn-secondary btn-sm", "share") + "</div>";
  }
  function healthStatus(st, id) {
    var s = st.setup;
    switch (id) {
      case "pairing": return s.pairing === "paired" ? { level: "ok", detail: "Paired · " + D.device.name } : { level: "bad", detail: "Not paired" };
      case "location": return st.bg === "available" ? { level: "ok", detail: "Authorized · Always" } : { level: "bad", detail: "Denied" };
      case "tunnel": return s.tunnel === "on" ? { level: "ok", detail: "Connected · " + D.tunnel.endpoint } : { level: "bad", detail: "Disconnected" };
      case "discover": return s.device === "found" ? { level: "ok", detail: "1 service found" } : { level: "bad", detail: "No services found" };
      case "dvt": return (s.tunnel === "on" && s.device === "found") ? { level: "ok", detail: "Connected" } : { level: "bad", detail: "Not connected" };
      case "sim": return isSim(st) ? { level: "ok", detail: "Active · " + modeName(st) } : { level: "idle", detail: "Idle" };
      case "bg": return st.bg === "available" ? { level: "ok", detail: "Available" } : { level: "warn", detail: "Unavailable · location permission denied" };
      case "lasterr": return st.error ? { level: "bad", detail: st.error.msg } : { level: "ok", detail: "None" };
    }
    return { level: "idle", detail: "" };
  }
  function diagBody(st) {
    var logs = D.logs.map(function (l) {
      return '<div class="log-line"><span class="log-time">' + l[0] + '</span><span class="log-level ' + l[1] + '">' + l[1] + '</span><span class="log-src">' + l[2] + '</span><span class="log-msg">' + GP.esc(l[3]) + "</span></div>";
    }).join("");
    return '<div class="privacy-note">' + I("shield") + "<p>" + D.diagnosticsPrivacy + "</p></div>" +
      '<div class="section-label">Recent logs · newest first</div><div class="log-list">' + logs + "</div>" +
      btn("export-diagnostics", "Export Diagnostics", "btn-primary", "share") +
      '<p class="divider-note">Opens the system share panel. Nothing is sent automatically.</p>';
  }
  function savedBody(st) {
    var favs = st.saved.favorites.map(function (id) { return GP.placeById(id); }).filter(Boolean);
    var rec = st.saved.recent.map(function (r) { var p = GP.placeById(r.id); return p ? { p: p, at: r.at } : null; }).filter(Boolean);
    function srow(p, sub, fav) {
      var del = st.savedEdit ? '<button type="button" class="deck-close" style="background:var(--danger-tint);color:var(--danger)" data-action="saved-delete" data-payload=\'{"id":"' + p.id + '"}\' aria-label="Delete ' + GP.esc(p.name) + '">' + I("trash") + "</button>" : (fav ? I("star", "h-warn") : I("chevR", "chev"));
      return '<button type="button" class="row" data-action="saved-pick" data-payload=\'{"id":"' + p.id + '"}\'>' +
        '<span class="row-icon" style="background:var(--action-tint);color:var(--action)">' + I("pin") + '</span>' +
        '<span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">' + GP.esc(p.name) + '</span><span class="row-sub">' + sub + "</span></span>" + del + "</button>";
    }
    var favHtml = favs.length ? '<div class="group">' + favs.map(function (p) { return srow(p, GP.fmtCoord(p.lat, p.lon), true); }).join("") + "</div>"
      : '<div class="empty">' + I("bookmark") + "<p>" + C.noFavorites + "</p>" + btn("search-open", "Search a place", "btn-tinted btn-sm", "search") + "</div>";
    var recHtml = rec.length ? '<div class="group">' + rec.map(function (r) { return srow(r.p, r.at, false); }).join("") + "</div>" : '<div class="empty"><p>No recent history yet.</p></div>';
    return '<div class="group-title">Favorites</div>' + favHtml + '<div class="group-title">Recent History</div>' + recHtml;
  }
  function settingsBody(st) {
    var s = st.settings;
    var units = '<div class="row" style="cursor:default"><span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">Distance &amp; Speed</span></span>' +
      '<div class="segmented" style="width:150px"><button type="button" class="seg ' + (s.units === "metric" ? "active" : "") + '" data-action="set-units" data-payload=\'{"units":"metric"}\'>Metric</button>' +
      '<button type="button" class="seg ' + (s.units === "imperial" ? "active" : "") + '" data-action="set-units" data-payload=\'{"units":"imperial"}\'>Imperial</button></div></div>';
    var follow = '<div class="row" style="cursor:default"><span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">Follow Simulated Location</span><span class="row-sub">Keep the map centered on the simulated position</span></span>' + toggle(s.follow, "set-follow", "Follow simulated location") + "</div>";
    var chinaOpts = [["auto", "Automatic"], ["off", "Off"], ["force", "Force GCJ-02 → WGS-84"]].map(function (o) {
      return '<button type="button" class="row" data-action="set-china" data-payload=\'{"china":"' + o[0] + '"}\'><span class="row-main"><span class="row-title">' + o[1] + "</span></span>" + (s.china === o[0] ? I("check", "h-ok") : "") + "</button>";
    }).join("");
    return '<div class="group-title">Units &amp; Map</div><div class="group">' + units + follow + "</div>" +
      '<div class="group-title">Location Compatibility</div><div class="group">' + chinaOpts + "</div>" +
      '<p class="group-note">Mainland China correction · ' + D.chinaNote + "</p>" +
      '<div class="group-title">About GeoPilot</div><div class="group">' +
      '<div class="row" style="cursor:default"><span class="row-main"><span class="row-title">Version</span></span><span class="row-value telemetry">' + D.about.version + "</span></div>" +
      '<div class="row" style="cursor:default"><span class="row-main"><span class="row-title">Protocol Core</span></span><span class="row-value">' + D.about.core + "</span></div>" +
      '<div class="row" style="cursor:default"><span class="row-main"><span class="row-title">Target OS</span></span><span class="row-value">' + D.about.target + "</span></div></div>";
  }
  function toolsBody(st) {
    return '<div class="group">' +
      row("bookmark", "var(--action)", "Saved Places", "Favorites & recent history", "open-sheet", null, { sheet: "saved" }) +
      row("folder", "var(--route)", "Import GPX Route", "Preview a .gpx route", "open-gpx") +
      row("check", "var(--signal)", "Connection Health", "Checks & diagnostics", "open-health") +
      row("gear", "var(--text-secondary)", "Settings", "Units, map, compatibility", "open-sheet", null, { sheet: "settings" }) +
      "</div>";
  }
  function gpxBody(st) {
    var rows = D.gpxFiles.map(function (f) {
      return '<button type="button" class="row file-row" data-action="gpx-pick" data-payload=\'{"name":"' + f.name + '"}\'>' +
        '<span class="row-icon">' + I("doc") + '</span><span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">' + f.name + '</span><span class="row-sub">' + f.size + (f.valid ? " · " + f.points + " points" : "") + "</span></span>" + I("chevR", "chev") + "</button>";
    }).join("");
    return '<p class="group-note" style="margin-top:0">Select a .gpx file. Imported routes replace the current preview and aren’t saved.</p>' +
      '<div class="group-title">Recents</div><div class="group">' + rows + "</div>";
  }
  function shareBody(st) {
    var s = st.share;
    var targets = [["airdrop", "#0A84FF", "AirDrop"], ["message", "#30D158", "Messages"], ["mail", "#0A84FF", "Mail"], ["note", "#FF9F0A", "Notes"]].map(function (t) {
      return '<button type="button" class="share-target" data-action="share-target" data-payload=\'{"target":"' + t[2] + '"}\'><span class="st-icon" style="background:' + t[1] + '">' + I(t[0]) + "</span><span>" + t[2] + "</span></button>";
    }).join("");
    return '<div class="share-file"><span class="sf-icon">' + I(s.kind === "gpx" ? "map" : "doc") + '</span>' +
      '<span class="od-stack" style="--od-gap:1px"><span class="sf-name">' + GP.esc(s.name) + '</span><span class="sf-size">' + s.size + " · " + (s.kind === "gpx" ? "GPX route" : "Text report") + "</span></span></div>" +
      '<div class="share-targets">' + targets + "</div>" +
      '<div class="group">' +
      row("folder", "var(--text-secondary)", "Save to Files", null, "share-save") +
      row("copy", "var(--text-secondary)", "Copy", null, "share-copy") +
      "</div>";
  }

  /* ── search overlay ── */
  function renderSearch(st) {
    if (st.sheet !== "search") return "";
    var q = st.search.query.trim(), results = "";
    var coordMatch = /^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/.exec(q);
    if (coordMatch) {
      var lat = +coordMatch[1], lon = +coordMatch[2];
      results = '<button type="button" class="row" data-action="search-pick-coord" data-payload=\'{"lat":' + lat + ',"lon":' + lon + '}\'>' +
        '<span class="row-icon" style="background:var(--action-tint);color:var(--action)">' + I("pin") + '</span>' +
        '<span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">Dropped pin</span><span class="row-sub telemetry">' + GP.fmtCoord(lat, lon) + "</span></span>" + I("chevR", "chev") + "</button>";
    } else if (q) {
      var matches = D.places.filter(function (p) { return (p.name + " " + p.address).toLowerCase().indexOf(q.toLowerCase()) >= 0; });
      results = matches.length ? matches.map(function (p) {
        return '<button type="button" class="row" data-action="search-pick" data-payload=\'{"id":"' + p.id + '"}\'>' +
          '<span class="row-icon" style="background:var(--action-tint);color:var(--action)">' + I("pin") + '</span>' +
          '<span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">' + GP.esc(p.name) + '</span><span class="row-sub">' + GP.esc(p.address) + "</span></span>" + I("chevR", "chev") + "</button>";
      }).join("") : '<div class="search-hint">No matches. Try a place name or “lat, lon”.</div>';
    } else {
      results = D.places.slice(0, 5).map(function (p) {
        return '<button type="button" class="row" data-action="search-pick" data-payload=\'{"id":"' + p.id + '"}\'>' +
          '<span class="row-icon" style="background:var(--action-tint);color:var(--action)">' + I("pin") + '</span>' +
          '<span class="row-main od-stack" style="--od-gap:1px"><span class="row-title">' + GP.esc(p.name) + '</span><span class="row-sub">' + GP.esc(p.address) + "</span></span>" + I("chevR", "chev") + "</button>";
      }).join("");
    }
    return '<button type="button" class="sheet-scrim" data-action="close-sheet" aria-label="Close search" tabindex="-1" style="background:var(--scrim)"></button>' +
      '<div class="search-panel" role="dialog" aria-label="Search"><div class="sp-input">' + I("search") +
      '<input type="text" id="gp-search-input" placeholder="Search place or lat, lon" value="' + GP.esc(st.search.query) + '" aria-label="Search place or latitude, longitude" autocomplete="off">' +
      '<button type="button" class="search-clear" data-action="close-sheet" aria-label="Cancel search">' + I("xmark") + "</button></div>" +
      '<div class="search-results">' + results + "</div></div>";
  }

  /* ── alert / toast / onboarding ── */
  function renderAlert(st) {
    if (st.alert !== "stop-confirm") return "";
    return '<dialog class="ios-alert" open aria-label="Stop and restore confirmation"><div class="alert-box">' +
      '<div class="alert-title">' + C.stopConfirmTitle + '</div><div class="alert-body">' + C.stopConfirmBody + "</div>" +
      '<div class="alert-actions"><button type="button" data-action="stop-cancel">Cancel</button>' +
      '<button type="button" class="alert-destructive" data-action="stop-confirm">Stop &amp; Restore</button></div></div></dialog>';
  }
  function renderToast(st) {
    if (!st.toast) return "";
    return '<div class="toast" role="status">' + I("checkFill") + "<span>" + GP.esc(st.toast) + "</span></div>";
  }
  function renderOnboarding(st) {
    if (!st.onboarding) return "";
    var steps = C.steps.map(function (s, i) {
      return '<div class="onb-step"><span class="step-num">' + (i + 1) + '</span><span class="od-stack" style="--od-gap:2px"><span class="os-title">' + s[0] + '</span><span class="os-body">' + s[1] + "</span></span></div>";
    }).join("");
    return '<div class="onboarding"><div class="onb-app"><span class="onb-mark">' + I("map") + '</span><span class="od-stack" style="--od-gap:0"><span class="onb-name">GeoPilot</span><span class="onb-ver">Version ' + D.about.version + "</span></span></div>" +
      "<h1>" + C.onboardingTitle + '</h1><p class="onb-lead">' + C.onboardingLead + "</p>" + steps +
      '<div class="onb-note">' + I("locate") + "<p>" + C.permission + "</p></div>" +
      '<div class="onb-note warn">' + I("shield") + "<p>" + C.responsibility + "</p></div>" +
      '<div class="onb-actions">' + btn("onb-continue", "Open Device", "btn-primary", "iphone") +
      btn("onb-skip", "Not now", "btn-secondary") + "</div></div>";
  }

  GP.renderApp = function (st) {
    return '<div class="app" data-theme="' + st.theme + '" data-reduce-transparency="' + !!st.reduceTransparency + '" data-increase-contrast="' + !!st.increaseContrast + '">' +
      '<div class="map-layer" data-map-layer>' + GP.mapSVG(st) + "</div>" +
      renderTop(st) + renderDeck(st) + renderOnboarding(st) + renderSearch(st) + renderSheet(st) + renderAlert(st) + renderToast(st) +
      "</div>";
  };

  /* ── handset shell wrapper ── */
  var STATUS_ICONS = '<span class="status-icons">' +
    '<svg viewBox="0 0 18 12"><path d="M1 10.5h2V8H1v2.5Zm4 0h2V5.5H5v5Zm4 0h2V3H9v7.5Zm4 0h2V.5h-2v10Z"/></svg>' +
    '<svg viewBox="0 0 18 12"><path d="M9 11.2 7.2 9.4a2.55 2.55 0 0 1 3.6 0L9 11.2Zm4.1-4.1-1.35 1.35a3.9 3.9 0 0 0-5.5 0L4.9 7.1a5.8 5.8 0 0 1 8.2 0Zm3-3-1.35 1.35a8.15 8.15 0 0 0-11.5 0L1.9 4.1a10.05 10.05 0 0 1 14.2 0Z"/></svg>' +
    '<svg class="battery" viewBox="0 0 27 12"><path fill-rule="evenodd" d="M2.5 1h19A2.5 2.5 0 0 1 24 3.5v5a2.5 2.5 0 0 1-2.5 2.5h-19A2.5 2.5 0 0 1 0 8.5v-5A2.5 2.5 0 0 1 2.5 1Zm0 1A1.5 1.5 0 0 0 1 3.5v5A1.5 1.5 0 0 0 2.5 10h19A1.5 1.5 0 0 0 23 8.5v-5A1.5 1.5 0 0 0 21.5 2h-19Zm.5 1h17.5A1.5 1.5 0 0 1 22 4.5v3A1.5 1.5 0 0 1 20.5 9H3V3Zm22 1.5a1.5 1.5 0 0 1 0 3v-3Z"/></svg></span>';
  GP.makePhone = function (st) {
    var fg = st.theme === "dark" ? "#F5F7FA" : "#111214";
    return '<div class="phone-frame" data-phone-shell data-platform="iphone" style="--phone-system-fg:' + fg + '">' +
      '<span class="hardware-button silent" aria-hidden="true"></span><span class="hardware-button volume-up" aria-hidden="true"></span>' +
      '<span class="hardware-button volume-down" aria-hidden="true"></span><span class="hardware-button power" aria-hidden="true"></span>' +
      '<section class="phone-screen"><main class="phone-content" data-phone-content>' + GP.renderApp(st) + "</main>" +
      '<div class="status-bar" aria-hidden="true"><span>9:41</span>' + STATUS_ICONS + "</div>" +
      '<div class="dynamic-island" aria-hidden="true"></div><div class="home-indicator" aria-hidden="true"></div></section></div>';
  };
})();
