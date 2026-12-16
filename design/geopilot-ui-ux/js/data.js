/* GeoPilot demo content. Real San Francisco referents; device values are
   plausible samples consistent with the PRD (6-digit PIN, 10.7.0.0/24 loopback).
   No pairing XML, IRK, or Keychain material anywhere in this file. */
window.GP = window.GP || {};

GP.data = {
  device: { name: "Tango's iPhone", model: "iPhone 16 Pro", os: "iOS 27.0" },
  pairing: { pin: "482913", port: 49152, pairedAt: "Today at 12:04" },
  tunnel: { subnet: "10.7.0.0/24", endpoint: "10.7.0.2" },

  places: [
    { id: "ferry",   name: "Ferry Building Marketplace", address: "1 Ferry Building, San Francisco, CA 94111", lat: 37.7955, lon: -122.3937, x: 248, y: 470 },
    { id: "pier39",  name: "Pier 39",                    address: "Beach St & The Embarcadero, San Francisco, CA 94133", lat: 37.8087, lon: -122.4098, x: 288, y: 204 },
    { id: "coit",    name: "Coit Tower",                 address: "1 Telegraph Hill Blvd, San Francisco, CA 94133", lat: 37.8024, lon: -122.4058, x: 212, y: 258 },
    { id: "wharf",   name: "Fisherman's Wharf",          address: "Beach St & The Embarcadero, San Francisco, CA 94133", lat: 37.8080, lon: -122.4177, x: 262, y: 150 },
    { id: "salesforce", name: "Salesforce Park",         address: "425 Mission St, San Francisco, CA 94105", lat: 37.7897, lon: -122.3972, x: 208, y: 560 },
    { id: "bluebottle", name: "Blue Bottle Coffee",      address: "1 Ferry Building #7, San Francisco, CA 94111", lat: 37.7956, lon: -122.3935, x: 240, y: 486 },
    { id: "rincon",  name: "Rincon Park",                address: "The Embarcadero & Harrison St, San Francisco, CA 94105", lat: 37.7916, lon: -122.3899, x: 232, y: 528 }
  ],

  /* Route geometry in map screen coordinates: Ferry Building → Pier 39
     along The Embarcadero. Real distance ≈ 2.1 km. */
  routePoints: [
    [248, 468], [255, 430], [261, 392], [263, 352],
    [259, 314], [261, 278], [269, 246], [279, 218], [288, 204]
  ],
  route: {
    name: "Embarcadero Walk",
    from: "Ferry Building", to: "Pier 39",
    distKm: 2.1,
    modes: {
      walk:  { label: "Walking", speedKmh: 5,  etaMin: 26 },
      cycle: { label: "Cycling", speedKmh: 16, etaMin: 8 },
      drive: { label: "Driving", speedKmh: 28, etaMin: 5 }
    }
  },

  gpxFiles: [
    { name: "embarcadero-walk.gpx", size: "18 KB", points: 128, distKm: 2.1, valid: true,  routeName: "Embarcadero Walk" },
    { name: "broken-route.gpx",     size: "4 KB",  points: 0,   distKm: 0,   valid: false, error: "“broken-route.gpx” isn't valid GPX. The XML could not be parsed." },
    { name: "single-point.gpx",     size: "1 KB",  points: 1,   distKm: 0,   valid: false, error: "A route needs at least 2 points. “single-point.gpx” contains 1." }
  ],

  healthItems: [
    { id: "pairing",  title: "Pairing",               ok: "Paired · Tango's iPhone",            bad: "Not paired",                    warn: null },
    { id: "location", title: "Location Permission",   ok: "Authorized · Always",                bad: "Denied",                        warn: "While Using only" },
    { id: "tunnel",   title: "Built-in Tunnel",       ok: "Connected · 10.7.0.2",               bad: "Disconnected",                  warn: null },
    { id: "discover", title: "Device Discovery",      ok: "1 service found",                    bad: "No services found",             warn: null },
    { id: "dvt",      title: "DVT Session",           ok: "Connected",                          bad: "Not connected",                 warn: null },
    { id: "sim",      title: "Location Simulation",   ok: "Idle",                               bad: "Idle",                          warn: null },
    { id: "bg",       title: "Background Keep-Alive", ok: "Available",                          bad: "Unavailable · location permission denied", warn: null },
    { id: "lasterr",  title: "Last Error",            ok: "None",                               bad: "Location update failed · 12:05", warn: null }
  ],

  logs: [
    ["12:06:02.412", "INFO", "Health", "Health check completed · 8 items · OK"],
    ["12:05:48.907", "INFO", "LocationEngine", "Simulation started · fixed · 37.7955, -122.3937"],
    ["12:05:48.881", "INFO", "DVT", "Session attached · device 10.7.0.2"],
    ["12:05:47.204", "INFO", "Tunnel", "Loopback tunnel connected · 10.7.0.2"],
    ["12:05:46.630", "INFO", "Tunnel", "VPN configuration authorized"],
    ["12:05:44.118", "INFO", "Discovery", "Found service · Tango's iPhone · _remotepairing._tcp"],
    ["12:04:17.980", "INFO", "Pairing", "Paired with Tango's iPhone · PIN verified"],
    ["12:04:02.311", "INFO", "Pairing", "Listening on port 49152 · Bonjour broadcast started"],
    ["12:03:58.027", "INFO", "App", "GeoPilot 0.1.0 (1) launched · iOS 27.0"],
    ["12:03:58.010", "INFO", "Location", "Permission status · authorizedAlways"],
    ["12:03:57.994", "INFO", "KeepAlive", "Background location keep-alive available"]
  ],

  diagnosticsPrivacy: "The report includes app version, device info, health results, and recent logs. It never includes pairing records or keys. Logs may contain coordinates and your device name.",

  saved: {
    favorites: ["ferry", "pier39", "coit"],
    recent: [
      { id: "salesforce", at: "Today · 11:42" },
      { id: "bluebottle", at: "Today · 09:15" },
      { id: "wharf", at: "Yesterday · 17:30" },
      { id: "rincon", at: "Yesterday · 12:08" }
    ]
  },

  settings: { units: "metric", follow: true, china: "auto" },

  chinaNote: "Converts GCJ-02 coordinates to WGS-84 for maps in mainland China. Automatic detects the region from the selected location.",

  about: { version: "0.1.0 (1)", core: "Rust · built-in loopback tunnel", target: "iOS 27+ · iPhone" },

  copy: {
    onboardingTitle: "Set up GeoPilot",
    onboardingLead: "Simulate your iPhone's location for development and testing — entirely on this device.",
    steps: [
      ["Pair this iPhone", "Enable Developer Mode, then pair GeoPilot with this iPhone using a 6-digit PIN."],
      ["Connect the built-in tunnel", "A local loopback connection links GeoPilot to your device. No remote service is involved."],
      ["Find your device", "GeoPilot discovers your iPhone automatically and reports when it's ready to simulate."]
    ],
    permission: "Location access lets GeoPilot simulate your position and keep the session alive while the app is in the background.",
    responsibility: "Only use GeoPilot on a device you own and control. Location simulation affects every app on this iPhone — restore your real location when you finish testing.",
    stopConfirmTitle: "Stop & Restore Real Location?",
    stopConfirmBody: "GeoPilot will stop simulating and restore your real location. This takes a few seconds.",
    restoreFailed: "Couldn't restore your real location. The simulation session may have ended — check your actual location in Maps.",
    sessionEnded: "The simulation session has ended. Your real location should already be active — verify it in Maps.",
    updateFailed: "Location update failed. Check the tunnel connection, then retry.",
    bgUnavailable: "Background keep-alive unavailable. Location permission is denied — simulation continues in the foreground.",
    importWhileRunning: "Stop the current route before importing a new one.",
    importedNotSaved: "Imported routes replace the current preview and aren't saved.",
    readyHint: "Search a place, enter lat, lon, or tap the map.",
    setupHint: "Pair this iPhone, connect the tunnel, and find your device.",
    noFavorites: "No favorites yet. Tap the star on a place card to save it here.",
    noServices: "No devices found yet. Make sure this iPhone is unlocked and Developer Mode is on."
  }
};

GP.placeById = function (id) {
  return GP.data.places.find(function (p) { return p.id === id; }) || null;
};
