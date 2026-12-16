# GeoPilot — Atlas Cockpit · Design Notes

Design handoff for the GeoPilot 0.1.0 iOS UI/UX rebuild. Entry: **`index.html`** (open directly in a browser; local CSS/JS only, no CDN, no external fonts).

- Direction: **Atlas Cockpit** — Apple Maps as the primary canvas, calm floating **iOS 27 Liquid Glass** controls, SF Pro, monospaced telemetry, one blue action accent, green = active, indigo = route, orange = attention, red = Stop/danger.
- Revision 0.2: the functional/control layer now wears a deliberate Liquid Glass material system (not a generic blur). See below.
- Baseline: OpenDesign **Apple** design system governs the handoff *page chrome*; the authoritative product roles/tokens from `docs/ui-ux.md` govern the *app inside the handsets*.
- UI copy is English and taken from the docs. Demo content uses real San Francisco referents (Ferry Building, Pier 39, Coit Tower, the Embarcadero). Device values (name, 6-digit PIN, `10.7.0.0/24` endpoint) are plausible samples consistent with the PRD.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | Handoff page: hero, interactive prototype, state gallery, tokens, components, motion, accessibility, invariants |
| `css/tokens.css` | Layout primitives (`@layer od-layout`), Apple page tokens, GeoPilot product tokens (light/dark) |
| `css/shell.css` | Bundled iPhone handset anatomy (bezel, Dynamic Island, status glyphs, home indicator, safe areas) |
| `css/app.css` | In-handset app UI: map, materials, deck, sheets, components, map cartography |
| `css/handoff.css` | Page chrome, gallery grid, inspector, spec tables, specimens |
| `js/data.js` | Real demo content (places, route, health, logs, settings, GPX files, copy) |
| `js/map.js` | Code-drawn Apple Maps-style SVG cartography + route/marker geometry |
| `js/app.js` | Icon family, formatters, `renderApp(state)`, `makePhone(state)` |
| `js/interactive.js` | Live state machine, flows, timers, joystick, preset states |
| `js/gallery.js` | Static state gallery grouped by flow with PRD tags |
| `js/handoff.js` | Page wiring: mount prototype, build gallery/inspector/swatches |

## Screen coverage

Every required screen/state is present as a real iPhone 16 Pro handset (393×852 pt). The gallery is grouped by flow; the interactive prototype drives the same states live.

- **First run & readiness** — S01 onboarding (3 steps, permission reasoning, own-device/restore note); S02 Map Ready / Setup needed / Attention. `ONB-01/02, MAP-01/02, G1, BG-02`.
- **Place & fixed** — S03 place card (favorite, Start Location, Route menu); S04 fixed simulating + update error. `MAP-05, FIX-01/02, STOP-01`.
- **Route** — S05 preview (name/mode/distance/speed/start/reverse/export); S06 active / paused / arrived. `ROUTE-01/02, GPX-02`.
- **Joystick** — S07 mode/speed/pad/close with Stop below the pad. `JOY-01/02`.
- **Device sheet** — S08 Setup (Pairing → PIN → Tunnel → Device, Advanced manual endpoint); S09 Health (overall + 8 checks + actions, attention variant); S10 Diagnostics (log + privacy + export/share). `SETUP-01..05, HEALTH-01/02, DIAG-01..03`.
- **GPX** — S11 import picker / success / invalid-file / while-running / export share. `GPX-01..04`.
- **Saved & Settings** — S12 Favorites + Recent History (edit-to-delete); S13 Units & Map, Location Compatibility, About. `SAVED-01, SET-01`.
- **Safety & recovery** — S14 Stop confirmation / Restoring / Restore failed / Error banner. `STOP-02/03, NFR-SAFE-02`.
- **Dark mode** — key screens (Map Ready, Fixed, Route active, Joystick, Health, Diagnostics, Stop confirm) with independently audited dark cartography and surfaces. `NFR-IOS-01`.

## iOS 27 Liquid Glass material (revision 0.2)

The 0.1 design used a generic translucent blur; this revision makes Liquid Glass a visible signature of the functional layer, in both the live prototype and the gallery. Implements PRD §6.9 (`GLASS-01..07`) and `docs/ui-ux.md` §3.2.

- **Two layers.** Functional/control layer only wears glass: search + readiness entry (one grouped surface), tools menu, map locate/recenter, Context Deck, sheet segmented/toolbar controls, and the Stop alert. Content layer (map, lists, forms, logs, list rows, settings rows) stays opaque/standard. No glass-on-glass, no glass content cards.
- **Optical recipe, not just blur.** Each glass surface combines: translucent fill (Regular ≈ 68%, Clear ≈ 32%), backdrop blur + 1.4× saturation (Regular 28px / Clear 12px), a specular top highlight, a 1px gradient rim masked to a ring (bright top-left → dim bottom-right = refraction/lensing facet), inner bottom darkening, a soft diffusion shadow, adaptive light/dark tint, and a press response (highlight lift + 2% scale). The map visibly shows through the floating controls.
- **Regular vs Clear.** Regular for text-heavy controls; Clear only for the small locate control over the rich map, with a ~30% dimming layer for contrast on a bright map.
- **Grouped glass.** Search + readiness share one fluid panel (`GlassEffectContainer` semantics); deck controls group within the deck surface; the group morphs softly on mode/sheet change.
- **Sparing color.** Glass carries no brand hue. Only the primary action (action tint) and Stop & Restore (danger tint) use prominent tinted glass (`glassProminent`); Stop stays highly legible (≈ 92% tint, white text). Never a whole row of tinted controls.
- **Tokens.** `glass-fill-regular/clear`, `glass-rim`, `glass-highlight`, `glass-shadow`, `glass-blur-regular/clear`, `glass-saturate`, `glass-dim`, `glass-edge-dark`, `glass-tint-action/danger`, plus `glass-opaque*` and `glass-contrast*` fallbacks — light and dark, in `css/tokens.css`.
- **Accessibility fallbacks (first-class).** Reduce Transparency → opaque system surface, blur/refraction removed; Increase Contrast → stronger fill + heavier rim; Reduce Motion → morph/refraction/press-scale off, static hierarchy + click feedback remain. Toggle Reduce Transparency / Increase Contrast live in the inspector. Targets stay ≥ 44pt.
- **Dedicated specimen.** A "Liquid Glass material" section on the handoff page renders Regular + Clear over real map content in light, dark, Reduce Transparency, and Increase Contrast, with the optical recipe and token table.
- **SwiftUI mapping.** `glassEffect(_:in:)`, `Glass.regular`/`.clear`, `.tint(_:)`, `.interactive()`, `GlassEffectContainer`, `.buttonStyle(.glass)`/`.glassProminent`; system bars/sheets/alerts adopt platform material. The browser `backdrop-filter` is a visual approximation to verify on device.

## Key decisions

1. **One renderer, two uses.** `renderApp(state)` builds both the live handset and every gallery snapshot, so content and craft never diverge. Gallery frames are static design specimens; the interactive prototype is the working flow.
2. **Readiness vs activity.** A single pill/deck system expresses both; errors badge on top without overriding activity, so Stop never disappears. Readiness is derived from setup (pairing + tunnel + device), not stored separately.
3. **Map as hero.** The cartography is illustrative code-drawn SVG (no tiles, no stock images, per the imagery rule for maps/diagrams). It is drawn larger than the viewport so "follow" panning never reveals an edge; light/dark is a pure token swap. Replace with MapKit in the real app.
4. **Safe stop is structural.** Stop & Restore is a full-width destructive action in fixed, route (active/paused/complete), joystick, and restore-failed decks; the confirm is a native-style alert that no sheet/banner/joystick can cover.
5. **Progressive disclosure.** Setup is three steps with completed summaries; manual endpoint is Advanced; logs live in Diagnostics, not the setup flow; secondary tools live in one Tools menu (≤3 quick icons on the map).
6. **Privacy by construction.** No pairing XML, alt IRK/IRK, or Keychain material exists anywhere in the data or UI; the diagnostics privacy note states exactly what the report contains.
7. **Instrument precision.** Coordinates/speed/distance use monospaced tabular digits in fixed-width containers so 5 Hz updates don't jitter layout. Route time is demo-compressed; telemetry shows real values.
8. **Native craft.** iOS 27 Liquid Glass on the functional layer (see above), opaque grouped sheet content, iOS segmented tabs/toggles/alerts, 44 pt targets, visible focus, Reduce Motion / Reduce Transparency / Increase Contrast support, status as text+icon+color.

## Assumptions & limits

- The map is illustrative cartography, not live Apple Maps tiles; coordinates for named places are real, dropped-pin coordinates use a linear screen mapping.
- Multiple handsets are used because the brief explicitly asks for a gallery; the interactive prototype keeps one persistent handset.
- System surfaces (VPN authorization prompt, file picker, share sheet) are represented as design mocks of the system UI; "Copy" actually copies the report text, other share targets give prototype feedback.
- No persistence: prototype state is in-memory and resets on reload (preview may block storage).
- The design source is placed in the GeoPilot repository at `design/geopilot-ui-ux/`, with `docs/prd.md` and `docs/ui-ux.md` at the repository docs directory; `index.html` is the entry.
