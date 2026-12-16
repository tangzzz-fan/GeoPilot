/* GeoPilot cartography — an Apple Maps-style illustrative map of the SF
   Embarcadero, drawn entirely in SVG (no tiles, no external assets). Colors come
   from --map-* tokens so light/dark is a pure variable swap. The scene is drawn
   larger than the viewport so "follow" panning never reveals an edge. */
window.GP = window.GP || {};

(function () {
  var LAND = "M -80 -80 L 300 -80 C 296 40 292 120 296 180 C 300 240 288 300 282 360 C 276 420 268 450 258 480 C 246 516 220 560 180 620 C 150 664 110 720 80 780 L 60 932 L -80 932 Z";
  var WATER = "M 300 -80 C 296 40 292 120 296 180 C 300 240 288 300 282 360 C 276 420 268 450 258 480 C 246 516 220 560 180 620 C 150 664 110 720 80 780 L 60 932 L 473 932 L 473 -80 Z";
  var EMBARCADERO = "M 286 -80 C 282 40 278 120 282 180 C 286 240 274 300 268 360 C 262 420 254 450 244 480 C 232 516 206 560 166 620 C 136 664 96 720 66 780 L 46 932";
  var MARKET = "M 244 480 L -80 672";
  var COLUMBUS = "M 208 476 L 118 120";
  var HWY = "M -80 900 C 30 862 78 818 122 762";

  function rng(seed) {
    return function () {
      seed |= 0; seed = (seed + 0x6D2B79F5) | 0;
      var t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  function marketY(x) { return 480 - 0.5926 * (x - 244); }

  function buildings() {
    var r = rng(20261216), out = [];
    // North Beach / downtown blocks
    for (var gx = 0; gx < 6; gx++) {
      for (var gy = 0; gy < 9; gy++) {
        var x0 = -40 + gx * 40, y0 = 100 + gy * 40;
        if (x0 > 240) continue;
        var n = 2 + Math.floor(r() * 3);
        for (var i = 0; i < n; i++) {
          var w = 9 + r() * 15, h = 8 + r() * 14;
          var bx = x0 + 4 + r() * (32 - w), by = y0 + 4 + r() * (32 - h);
          // skip park footprints
          if (bx > 144 && bx < 192 && by > 192 && by < 238) continue;
          if (Math.hypot(bx - 212, by - 258) < 40) continue;
          out.push('<rect x="' + bx.toFixed(1) + '" y="' + by.toFixed(1) + '" width="' + w.toFixed(1) + '" height="' + h.toFixed(1) + '" rx="1.5"/>');
        }
      }
    }
    // SOMA blocks, rotated to match Market St
    var soma = [];
    for (var sx = 0; sx < 7; sx++) {
      for (var sy = 0; sy < 5; sy++) {
        var x = -60 + sx * 46, y = 560 + sy * 46, m = 2 + Math.floor(r() * 3);
        for (var j = 0; j < m; j++) {
          var w = 10 + r() * 16, h = 9 + r() * 13;
          soma.push('<rect x="' + (x + 4 + r() * (38 - w)).toFixed(1) + '" y="' + (y + 4 + r() * (38 - h)).toFixed(1) + '" width="' + w.toFixed(1) + '" height="' + h.toFixed(1) + '" rx="1.5"/>');
        }
      }
    }
    return '<g class="map-bldg">' + out.join("") + '</g>' +
      '<g class="map-bldg" transform="rotate(-30.6 120 640)">' + soma.join("") + '</g>';
  }

  function roads() {
    var local = [], art = [];
    // north grid: horizontal streets
    var hNames = { 120: "Chestnut St", 160: "Lombard St", 200: "Greenwich St", 240: "Filbert St", 280: "Union St", 320: "Green St", 360: "Vallejo St", 400: "Broadway", 440: "Pacific Ave" };
    for (var y = 120; y <= 440; y += 40) local.push('<line x1="-80" y1="' + y + '" x2="473" y2="' + y + '"/>');
    // north grid: vertical streets, ending at Market
    [60, 100, 140, 180, 220].forEach(function (x) {
      local.push('<line x1="' + x + '" y1="-80" x2="' + x + '" y2="' + marketY(x).toFixed(0) + '"/>');
    });
    // SOMA: parallel + perpendicular diagonals
    for (var k = 1; k <= 5; k++) {
      var off = k * 46;
      local.push('<line x1="-80" y1="' + (672 + off * 0.86) + '" x2="300" y2="' + (448 + off * 0.86) + '"/>');
    }
    for (var c = 0; c < 6; c++) {
      var px = -40 + c * 56;
      local.push('<line x1="' + px + '" y1="' + (marketY(px) + 6) + '" x2="' + (px + 150) + '" y2="' + (marketY(px) + 6 + 253) + '"/>');
    }
    art.push('<path d="' + MARKET + '"/>');
    art.push('<path d="' + COLUMBUS + '"/>');
    art.push('<path d="' + EMBARCADERO + '"/>');
    return '<g class="map-road-case">' + local.map(function (l) { return l; }).join("") +
      art.map(function (p) { return p.replace("/>", ' data-a="1"/>'); }).join("") + '</g>' +
      '<g class="map-road">' + local.join("") + '</g>' +
      '<g class="map-art-case">' + art.join("") + '</g>' +
      '<g class="map-art">' + art.join("") + '</g>' +
      '<g class="map-hwy-case"><path d="' + HWY + '"/></g>' +
      '<g class="map-hwy"><path d="' + HWY + '"/></g>';
  }

  function label(x, y, text, cls, size, anchor, rot) {
    var t = 'transform="rotate(' + rot + ' ' + x + ' ' + y + ')" ';
    return '<text class="' + cls + '" x="' + x + '" y="' + y + '" font-size="' + size + '" text-anchor="' + (anchor || "middle") + '" ' + (rot ? t : "") + '>' + text + '</text>';
  }

  function labels() {
    var L = [];
    L.push(label(372, 320, "San Francisco Bay", "map-water-label", 13, "middle", 68));
    L.push(label(262, 330, "The Embarcadero", "map-label", 9.5, "middle", -84));
    L.push(label(150, 642, "The Embarcadero", "map-label", 9.5, "middle", -52));
    L.push(label(120, 552, "Market St", "map-label", 9, "middle", -30.6));
    L.push(label(163, 300, "Columbus Ave", "map-label", 8.5, "middle", -76));
    L.push(label(248, 508, "Ferry Building", "map-label-strong", 11, "middle"));
    L.push(label(320, 190, "Pier 39", "map-label-strong", 10.5, "middle"));
    L.push(label(212, 240, "Coit Tower", "map-label-strong", 10, "middle"));
    L.push(label(212, 302, "Telegraph Hill", "map-hood", 9, "middle"));
    L.push(label(168, 218, "Washington Sq", "map-park-label", 8, "middle"));
    L.push(label(120, 264, "North Beach", "map-hood", 10, "middle"));
    L.push(label(150, 520, "South Beach", "map-hood", 9.5, "middle"));
    L.push(label(120, 606, "Rincon Hill", "map-hood", 9.5, "middle"));
    L.push(label(210, 566, "Salesforce Park", "map-park-label", 7.5, "middle"));
    L.push(label(24, 842, "US-101", "map-label", 8.5, "middle", -28));
    // a few street micro-labels
    L.push(label(88, 278, "Union St", "map-street", 7.5, "start"));
    L.push(label(88, 358, "Vallejo St", "map-street", 7.5, "start"));
    L.push(label(88, 398, "Broadway", "map-street", 7.5, "start"));
    L.push(label(62, 190, "Battery St", "map-street", 7.5, "middle", -90));
    L.push(label(142, 190, "Montgomery St", "map-street", 7.5, "middle", -90));
    L.push(label(222, 150, "Grant Ave", "map-street", 7.5, "middle", -90));
    return '<g class="map-labels">' + L.join("") + "</g>";
  }

  function piers() {
    var p = [
      [296, 196, 48, 18], [290, 252, 32, 12], [286, 306, 28, 10],
      [280, 356, 26, 10], [272, 408, 22, 8], [228, 536, 24, 9]
    ];
    var s = p.map(function (r) { return '<rect x="' + r[0] + '" y="' + r[1] + '" width="' + r[2] + '" height="' + r[3] + '" rx="2"/>'; }).join("");
    // Ferry Building footprint + clock tower
    s += '<rect x="246" y="466" width="40" height="24" rx="2"/>';
    s += '<rect x="252" y="462" width="11" height="32" rx="1.5" class="map-tower"/>';
    return '<g class="map-pier">' + s + "</g>";
  }

  function parks() {
    return '<g class="map-park">' +
      '<path d="M 186 246 C 190 226 214 220 232 232 C 250 244 248 272 232 284 C 214 296 190 288 184 270 C 181 260 183 252 186 246 Z"/>' +
      '<rect x="148" y="196" width="40" height="38" rx="4"/>' +
      '<rect x="222" y="522" width="22" height="22" rx="4"/>' +
      '<rect x="188" y="556" width="44" height="15" rx="5"/>' +
      '<rect x="248" y="418" width="16" height="26" rx="4"/>' +
      "</g>";
  }

  // route geometry helpers
  function segLens(pts) {
    var lens = [], total = 0;
    for (var i = 1; i < pts.length; i++) {
      var d = Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]);
      lens.push(d); total += d;
    }
    return { lens: lens, total: total };
  }
  GP.pointAlong = function (pts, t) {
    t = Math.max(0, Math.min(1, t));
    var s = segLens(pts), target = t * s.total, acc = 0;
    for (var i = 0; i < s.lens.length; i++) {
      if (acc + s.lens[i] >= target) {
        var f = s.lens[i] ? (target - acc) / s.lens[i] : 0;
        return { x: pts[i][0] + (pts[i + 1][0] - pts[i][0]) * f, y: pts[i][1] + (pts[i + 1][1] - pts[i][1]) * f };
      }
      acc += s.lens[i];
    }
    return { x: pts[pts.length - 1][0], y: pts[pts.length - 1][1] };
  };
  GP.routePathD = function (pts) {
    return "M " + pts.map(function (p) { return p[0] + " " + p[1]; }).join(" L ");
  };

  GP.coordAt = function (x, y) {
    return { lat: +(37.8120 - y * 0.0000352).toFixed(4), lon: +(-122.4130 + x * 0.0000765).toFixed(4) };
  };

  GP.simMarkerPos = function (st) {
    var a = st.activity;
    if (a === "fixed") return st.place ? { x: st.place.x, y: st.place.y } : { x: 248, y: 470 };
    if (a === "route-active" || a === "route-paused" || a === "route-complete") {
      var t = st.route ? (st.route.reversed ? 1 - st.route.progress : st.route.progress) : 0;
      return GP.pointAlong(GP.data.routePoints, a === "route-complete" ? (st.route.reversed ? 0 : 1) : t);
    }
    if (a === "joystick") {
      var base = st.place ? { x: st.place.x, y: st.place.y } : { x: 150, y: 540 };
      return { x: base.x + (st.simOffset ? st.simOffset.x : 0), y: base.y + (st.simOffset ? st.simOffset.y : 0) };
    }
    return null;
  };

  GP.mapSVG = function (st) {
    var uid = "m" + Math.random().toString(36).slice(2, 8);
    var showRoute = st.route && ["route-preview", "route-active", "route-paused", "route-complete"].indexOf(st.activity) >= 0;
    var prog = st.route ? Math.round((st.route.progress || 0) * 100) : 0;
    var marker = GP.simMarkerPos(st);
    var showPin = st.place && (st.activity === "idle" || st.activity === "route-preview");
    var pan = { x: 0, y: 0 };
    if (marker && st.settings.follow && ["fixed", "route-active", "route-paused", "joystick"].indexOf(st.activity) >= 0) {
      pan.x = Math.max(-40, Math.min(40, -(marker.x - 196) * 0.35));
      pan.y = Math.max(-50, Math.min(50, -(marker.y - 426) * 0.35));
    }
    var routeD = GP.routePathD(GP.data.routePoints);
    var overlay = "";
    if (showRoute) {
      overlay += '<path class="route-case" d="' + routeD + '"/>' +
        '<path class="route-remaining" d="' + routeD + '"/>' +
        '<path class="route-progress" d="' + routeD + '" pathLength="100" stroke-dasharray="' + prog + ' 100"/>' +
        '<circle class="route-end" cx="248" cy="468" r="4.5"/><circle class="route-end" cx="288" cy="204" r="4.5"/>';
    }
    // real location (system blue dot)
    overlay += '<g class="real-loc"><circle cx="150" cy="540" r="19" class="real-halo"/><circle cx="150" cy="540" r="6.5" class="real-dot"/></g>';
    if (showPin) {
      overlay += '<g class="place-pin" transform="translate(' + st.place.x + ' ' + st.place.y + ')">' +
        '<path d="M0 0 C -9 -13 -13 -18 -13 -25 A 13 13 0 1 1 13 -25 C 13 -18 9 -13 0 0 Z"/><circle cx="0" cy="-25" r="5"/></g>';
    }
    if (marker) {
      overlay += '<g class="sim-loc" transform="translate(' + marker.x.toFixed(1) + ' ' + marker.y.toFixed(1) + ')">' +
        '<circle class="sim-pulse" r="10"/><circle class="sim-ring" r="10"/><circle class="sim-core" r="4"/></g>';
    }
    return '<svg class="map-svg" viewBox="0 0 393 852" preserveAspectRatio="xMidYMid slice" aria-hidden="true" focusable="false">' +
      '<defs><clipPath id="land-' + uid + '"><path d="' + LAND + '"/></clipPath></defs>' +
      '<g class="map-world" transform="translate(' + pan.x.toFixed(1) + ' ' + pan.y.toFixed(1) + ')">' +
      '<rect class="map-land" x="-80" y="-80" width="553" height="1012"/>' +
      '<path class="map-water" d="' + WATER + '"/>' +
      '<g clip-path="url(#land-' + uid + ')">' + parks() + buildings() + roads() + "</g>" +
      piers() + labels() +
      '<g class="map-overlay">' + overlay + "</g>" +
      "</g>" +
      '<text class="map-legal" x="10" y="843">©2026 · illustrative map</text>' +
      "</svg>";
  };
})();
