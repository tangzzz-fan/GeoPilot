/* GeoPilot state gallery — every required screen/state rendered as a real handset
   at a fixed state, grouped by flow, with PRD requirement tags for traceability.
   Dark-mode variants of the key screens close the gallery. */
window.GP = window.GP || {};

GP.gallery = [
  {
    title: "First run & readiness",
    blurb: "Onboarding explains the three-step setup and why location access is needed. The readiness pill answers “can I simulate?” without opening Device.",
    frames: [
      { p: "onboarding", id: "S01", title: "First-run setup", tags: "ONB-01 · ONB-02", note: "Three steps, permission reasoning, and the own-device / restore responsibility note. One screen, not a marketing page." },
      { p: "ready", id: "S02", title: "Map · Ready", tags: "MAP-01 · MAP-02", note: "Map is the canvas. Light idle deck, search + readiness pill float at the top edge; tools live in one menu." },
      { p: "setup-needed", id: "S02", title: "Map · Setup needed", tags: "MAP-02 · G1", note: "Readiness pill turns attention-orange with an icon + text; the deck offers a one-tap Open Device." },
      { p: "attention", id: "S14", title: "Map · Attention", tags: "BG-02 · NFR-SAFE-02", note: "Background keep-alive unavailable is a light, non-blocking notice — never a forced modal." }
    ]
  },
  {
    title: "Place & fixed simulation",
    blurb: "Selecting a place opens a single context card. Start Location begins fixed simulation; Stop & Restore is always present.",
    frames: [
      { p: "place", id: "S03", title: "Place selected", tags: "MAP-05", note: "Name, address, monospaced coordinates, favorite toggle, Start Location and the Route mode menu." },
      { p: "fixed", id: "S04", title: "Fixed · simulating", tags: "FIX-01 · STOP-01", note: "“Simulating · Fixed” with a live green dot, current coordinates, Update Location, and a full-width Stop & Restore." },
      { p: "fixed-error", id: "S04", title: "Fixed · update error", tags: "FIX-02 · STOP-01", note: "Update failure keeps the last state and the Stop entry; the banner carries a Retry action." }
    ]
  },
  {
    title: "Route",
    blurb: "Apple Maps route preview and 5 Hz simulation. Pause is “route paused”, still simulating — never a silent stop.",
    frames: [
      { p: "route-preview", id: "S05", title: "Route preview", tags: "ROUTE-01 · GPX-02", note: "Name, mode, distance, ETA, speed stepper, Start Walking, Reverse and Export GPX." },
      { p: "route-active", id: "S06", title: "Route · active", tags: "ROUTE-01 · ROUTE-02", note: "Indigo progress along the Embarcadero, remaining distance, Pause / Reverse / Stop." },
      { p: "route-paused", id: "S06", title: "Route · paused", tags: "ROUTE-02 · STOP-01", note: "Header reads “Route paused · still simulating”; Resume replaces Pause; Stop stays reachable." },
      { p: "route-complete", id: "S06", title: "Route · arrived", tags: "ROUTE-02", note: "Explicit arrival confirmation, Hold Position at the endpoint, or Stop & Restore." }
    ]
  },
  {
    title: "Joystick",
    blurb: "The joystick replaces the deck — one context at a time. Stop & Restore stays below the pad.",
    frames: [
      { p: "joystick", id: "S07", title: "Joystick active", tags: "JOY-01 · JOY-02", note: "Mode chips, speed stepper, large pad with heading + coordinate readout, Close, and Stop & Restore." }
    ]
  },
  {
    title: "Device sheet",
    blurb: "Setup is a three-step flow (Pairing → Tunnel → Device); Health and Diagnostics are sibling tabs. Technical detail stays secondary.",
    frames: [
      { p: "device-setup", id: "S08", title: "Setup · not paired", tags: "SETUP-01", note: "Step 1 active with Developer Mode guidance and Pair This iPhone; later steps wait." },
      { p: "device-pin", id: "S08", title: "Setup · pairing PIN", tags: "SETUP-01 · SETUP-04", note: "Large monospaced 6-digit PIN, listening port, Open Settings and Cancel." },
      { p: "device-tunnel", id: "S08", title: "Setup · tunnel", tags: "SETUP-02", note: "System VPN authorization wait — the state never claims Connected before the real result." },
      { p: "device-found", id: "S08", title: "Setup · device found", tags: "SETUP-03 · SETUP-05", note: "Discovered service selected; manual endpoint tucked into Advanced." },
      { p: "device-health", id: "S09", title: "Connection Health", tags: "HEALTH-01 · HEALTH-02", note: "Overall status + eight checks, each icon + text + color; Run Health Check / Refresh / Export." },
      { p: "device-health-attention", id: "S09", title: "Health · attention", tags: "BG-02 · HEALTH-01", note: "Background keep-alive unavailable shows the reason and a repair path." },
      { p: "device-diagnostics", id: "S10", title: "Diagnostics log", tags: "DIAG-01 · DIAG-03", note: "Monospaced logs, newest first, with the privacy note. No pairing XML, IRK, or keys." },
      { p: "share-diagnostics", id: "S10", title: "Diagnostics export", tags: "DIAG-02", note: "Export opens the system share panel; nothing is sent without a user action." }
    ]
  },
  {
    title: "GPX import & export",
    blurb: "GPX lives with routes. Import previews and auto-centers; errors explain what happened without breaking current state.",
    frames: [
      { p: "gpx-import", id: "S11", title: "Import · file picker", tags: "GPX-01", note: "System-style .gpx picker. Imported routes replace the preview and aren’t saved." },
      { p: "gpx-success", id: "S11", title: "Import · success", tags: "GPX-01 · GPX-04", note: "Route enters preview with name + point count and the not-saved hint." },
      { p: "gpx-error", id: "S11", title: "Import · invalid file", tags: "GPX-03", note: "Clear parse-error copy; the current map state is untouched." },
      { p: "gpx-running", id: "S11", title: "Import · route running", tags: "GPX-03", note: "Importing during a running route is rejected with a Stop-first action." },
      { p: "share-gpx", id: "S11", title: "Export GPX", tags: "GPX-02", note: "Current preview exports as .gpx through the system share panel." }
    ]
  },
  {
    title: "Saved Places & Settings",
    blurb: "Favorites and history are preserved; settings keep units, follow, mainland-China correction, and About.",
    frames: [
      { p: "saved", id: "S12", title: "Saved Places", tags: "SAVED-01", note: "Favorites + Recent History; tap to select, Edit mode to delete without mis-taps." },
      { p: "settings", id: "S13", title: "Settings", tags: "SET-01", note: "Units & Map, Location Compatibility (Automatic / Off / Force), and About read from the bundle." }
    ]
  },
  {
    title: "Safety & recovery",
    blurb: "Stop & Restore is confirmed, shows progress, and never disappears — even when restore fails.",
    frames: [
      { p: "stop-confirm", id: "S14", title: "Stop confirmation", tags: "STOP-03", note: "Native alert explains restoring takes a few seconds; destructive action is distinct." },
      { p: "restoring", id: "S14", title: "Restoring…", tags: "STOP-02", note: "Non-blocking restoring state; repeat taps are avoided." },
      { p: "restore-failed", id: "S14", title: "Restore failed", tags: "STOP-02 · NFR-SAFE-02", note: "Retry plus the session-ended guidance; the Stop entry remains." },
      { p: "error-banner", id: "S14", title: "Error banner", tags: "NFR-SAFE-02", note: "Icon + message + next action, below the pill — it never covers the deck or Stop." }
    ]
  },
  {
    title: "Dark mode · key screens",
    blurb: "Same semantics, no new hues. Surfaces, map cartography, and status colors all adapt independently.",
    frames: [
      { p: "ready", dark: true, id: "S02", title: "Map · Ready", tags: "NFR-IOS-01", note: "Dark cartography with the same road hierarchy and labels." },
      { p: "fixed", dark: true, id: "S04", title: "Fixed · simulating", tags: "FIX-01", note: "Green signal and red Stop keep their roles on dark surfaces." },
      { p: "route-active", dark: true, id: "S06", title: "Route · active", tags: "ROUTE-01", note: "Indigo route progress remains legible over dark water and land." },
      { p: "joystick", dark: true, id: "S07", title: "Joystick", tags: "JOY-01", note: "Pad, knob, and telemetry contrast audited for dark mode." },
      { p: "device-health", dark: true, id: "S09", title: "Connection Health", tags: "HEALTH-01", note: "Status icons + text carry meaning without relying on color alone." },
      { p: "device-diagnostics", dark: true, id: "S10", title: "Diagnostics", tags: "DIAG-01", note: "Monospaced logs stay readable; privacy note intact." },
      { p: "stop-confirm", dark: true, id: "S14", title: "Stop confirmation", tags: "STOP-03", note: "System-style alert material adapts to dark appearance." }
    ]
  }
];

GP.buildGallery = function (container) {
  var html = "";
  GP.gallery.forEach(function (sec, si) {
    html += '<section class="gallery-section" id="gallery-' + si + '">' +
      '<div class="gallery-head"><h3>' + sec.title + '</h3><p>' + sec.blurb + "</p></div>" +
      '<div class="gallery-grid">';
    sec.frames.forEach(function (f) {
      var st = GP.preset(f.p);
      if (f.dark) st.theme = "dark";
      html += '<figure class="frame-card">' +
        '<div class="frame-scaler" style="--s:0.56">' + GP.makePhone(st) + "</div>" +
        "<figcaption>" +
        '<span class="frame-top"><span class="frame-id">' + f.id + '</span><span class="frame-title">' + f.title + "</span>" + (f.dark ? '<span class="frame-dark">Dark</span>' : "") + "</span>" +
        '<span class="frame-tags">' + f.tags + "</span>" +
        '<span class="frame-note">' + f.note + "</span>" +
        "</figcaption></figure>";
    });
    html += "</div></section>";
  });
  container.innerHTML = html;
};
