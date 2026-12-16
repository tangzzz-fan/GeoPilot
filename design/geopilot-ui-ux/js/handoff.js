/* Handoff page wiring: mount the live prototype, build the gallery, the state
   inspector, and the color-role swatches. All controls here are handoff chrome
   (outside the handset) — the app itself exposes only real product UI. */
window.GP = window.GP || {};

(function () {
  var INSPECTOR = [
    ["Map & readiness", [["onboarding", "First run"], ["ready", "Ready"], ["setup-needed", "Setup needed"], ["attention", "Attention"]]],
    ["Place & fixed", [["place", "Place selected"], ["fixed", "Fixed active"], ["fixed-error", "Update error"]]],
    ["Route", [["route-preview", "Preview"], ["route-active", "Active"], ["route-paused", "Paused"], ["route-complete", "Arrived"]]],
    ["Joystick", [["joystick", "Joystick"]]],
    ["Device sheet", [["device-setup", "Setup"], ["device-pin", "Pairing PIN"], ["device-tunnel", "Tunnel"], ["device-found", "Device found"], ["device-health", "Health"], ["device-health-attention", "Health · attention"], ["device-diagnostics", "Diagnostics"], ["share-diagnostics", "Export"]]],
    ["GPX", [["gpx-import", "Import"], ["gpx-success", "Success"], ["gpx-error", "Error"], ["gpx-running", "While running"], ["share-gpx", "Export GPX"]]],
    ["Saved & Settings", [["saved", "Saved Places"], ["settings", "Settings"]]],
    ["Safety & recovery", [["stop-confirm", "Stop confirm"], ["restoring", "Restoring"], ["restore-failed", "Restore failed"], ["error-banner", "Error banner"]]]
  ];

  var ROLES = [
    ["action", "#007AFF", "#0A84FF", "Primary buttons, selection, links"],
    ["signal", "#1E9E57", "#30D158", "Simulated marker, active / On state"],
    ["route", "#5856D6", "#5E5CE6", "Route polyline, progress, route semantics"],
    ["attention", "#C26A00", "#FF9F0A", "Recoverable warnings, setup incomplete"],
    ["danger", "#D70015", "#FF453A", "Stop & Restore, destructive, severe errors"],
    ["telemetry", "#0071BC", "#64D2FF", "Coordinates, speed, distance, session data"],
    ["text-primary", "#111315", "#F5F7FA", "Titles and key values"],
    ["text-secondary", "#5F6570", "#A1A7B0", "Descriptions, units, helper info"],
    ["text-tertiary", "#8E949E", "#7C828C", "Timestamps, placeholders, disabled"],
    ["separator", "#00000014", "#FFFFFF1F", "Dividers and card edges"]
  ];

  function buildInspector() {
    var host = document.getElementById("insp-jumps");
    var html = "";
    INSPECTOR.forEach(function (g) {
      html += '<div class="insp-group"><p class="g-title">' + g[0] + '</p><div class="jump-grid">';
      g[1].forEach(function (j) {
        html += '<button type="button" class="jump-btn" data-jump="' + j[0] + '">' + j[1] + "</button>";
      });
      html += "</div></div>";
    });
    host.innerHTML = html;
    host.addEventListener("click", function (e) {
      var b = e.target.closest("[data-jump]");
      if (!b) return;
      host.querySelectorAll(".jump-btn").forEach(function (x) { x.classList.remove("active"); });
      b.classList.add("active");
      GP.interactive.jump(b.dataset.jump);
    });

    var theme = document.getElementById("insp-theme");
    theme.addEventListener("click", function (e) {
      var b = e.target.closest("[data-theme]");
      if (!b) return;
      theme.querySelectorAll("button").forEach(function (x) { x.classList.remove("active"); });
      b.classList.add("active");
      GP.interactive.setTheme(b.dataset.theme);
    });
    document.getElementById("insp-reset").addEventListener("click", function () {
      host.querySelectorAll(".jump-btn").forEach(function (x) { x.classList.remove("active"); });
      GP.interactive.reset();
    });

    var rt = document.getElementById("insp-rt");
    if (rt) rt.addEventListener("click", function () {
      var on = rt.getAttribute("aria-checked") !== "true";
      rt.setAttribute("aria-checked", on); rt.classList.toggle("on", on);
      GP.interactive.setReduceTransparency(on);
    });
    var ic = document.getElementById("insp-ic");
    if (ic) ic.addEventListener("click", function () {
      var on = ic.getAttribute("aria-checked") !== "true";
      ic.setAttribute("aria-checked", on); ic.classList.toggle("on", on);
      GP.interactive.setIncreaseContrast(on);
    });
  }

  /* Dedicated Liquid Glass specimen over real map content: Regular + Clear,
     light / dark, and the Reduce Transparency / Increase Contrast fallbacks. */
  function glassTile(opts) {
    var st = GP.preset("fixed");
    var cls = "glass-tile gp-tokens" + (opts.dark ? " gp-dark" : "");
    var attrs = ' data-theme="' + (opts.dark ? "dark" : "light") + '" data-reduce-transparency="' + !!opts.rt + '" data-increase-contrast="' + !!opts.ic + '"';
    var ui =
      '<div class="glass-tile-ui">' +
      '<div class="top-glass glass-group material">' +
      '<div class="search-row"><span class="search-field">' + GP.icon("search") + '<span style="flex:1;font-size:15px;color:var(--text-tertiary)">Search place or lat, lon</span></span>' +
      '<span class="tools-btn">' + GP.icon("ellipsis") + "</span></div>" +
      '<div class="glass-sep"></div>' +
      '<span class="readiness-pill"><span class="dot dot-sim"></span>' + GP.icon("radius") + '<span class="pill-label">Simulating · Fixed</span>' + GP.icon("chevR", "chev") + "</span></div>" +
      '<span class="locate-btn material glass--clear glass-tile-locate">' + GP.icon("locate") + "</span>" +
      '<div class="deck-card material glass-tile-deck">' +
      '<div class="deck-head"><span class="state-dot live"></span><span class="deck-title">Simulating · Fixed</span></div>' +
      '<div class="telemetry telemetry-big" style="font-size:18px">37.7955, -122.3937</div>' +
      '<button type="button" class="btn btn-destructive btn-sm" style="margin-top:10px">' + GP.icon("stop") + "<span>Stop &amp; Restore</span></button>" +
      "</div></div>";
    return '<figure class="' + cls + '"' + attrs + '><div class="glass-tile-stage"><div class="glass-tile-map">' + GP.mapSVG(st) + "</div>" + ui +
      '</div><figcaption class="glass-tile-label">' + opts.label + "</figcaption></figure>";
  }
  function buildGlassSpecimen() {
    var host = document.getElementById("glass-specimen");
    if (!host) return;
    host.innerHTML =
      glassTile({ label: "Regular + Clear · Light" }) +
      glassTile({ label: "Regular + Clear · Dark", dark: true }) +
      glassTile({ label: "Reduce Transparency · opaque fallback", rt: true }) +
      glassTile({ label: "Increase Contrast · Light", ic: true });
  }

  function buildTokens() {
    var host = document.getElementById("token-colors");
    host.innerHTML = ROLES.map(function (r) {
      return '<div class="token-card"><span class="role">' + r[0] + '</span><p class="use">' + r[3] + "</p>" +
        '<div class="swatch-row">' +
        '<div class="swatch"><div class="chip-color" style="background:' + r[1] + '"></div><span class="mode">Light</span><span class="hex">' + r[1] + "</span></div>" +
        '<div class="swatch"><div class="chip-color" style="background:' + r[2] + '"></div><span class="mode">Dark</span><span class="hex">' + r[2] + "</span></div>" +
        "</div></div>";
    }).join("");
  }

  function boot() {
    GP.interactive.mount(document.getElementById("live-phone"));
    GP.buildGallery(document.getElementById("gallery"));
    buildInspector();
    buildTokens();
    buildGlassSpecimen();
    var y = document.getElementById("year"); if (y) y.textContent = new Date().getFullYear();
  }

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", boot);
  else boot();
})();
