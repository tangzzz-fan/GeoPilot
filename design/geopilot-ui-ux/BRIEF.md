# GeoPilot UI/UX — OpenDesign Brief

This project is the design workspace for the GeoPilot iOS UI/UX redesign. This is the repository copy of the brief; documentation links point to the GeoPilot repo layout.

## Source of truth

Read these files first, completely:

- `../../docs/prd.md` — product scope, users, flows, requirements, non-goals, and design acceptance criteria.
- `../../docs/ui-ux.md` — design direction ("Atlas Cockpit"), visual tokens, iOS 27 **Liquid Glass** material system (see §3.2), information architecture, screen and state specifications, component rules, accessibility, and copy rules.

## Confirmed brief

- Artifact type: product prototype
- Platform: mobile
- Scope: product shell
- Fidelity: polished
- Product: GeoPilot 0.1.0 — an on-device iOS 27+ location simulation developer tool
- UI copy: English, matching the current app; notes/annotations may be Chinese

## Design direction

A native iOS "Atlas Cockpit": Apple Maps as the primary canvas, calm floating Liquid Glass controls, SF Pro, a single blue action accent, green for simulated/active state, indigo for routes, and strict safety semantics. This is an app UI, not a marketing landing page, not a web dashboard, and not a sci-fi HUD. Avoid purple/blue gradient SaaS visuals, heavy generic glassmorphism, neon, fake charts, and placeholder content.

## Mandatory iOS 27 Liquid Glass revision

The current design is too flat: it uses generic translucent/blur material only and does not visibly demonstrate iOS 27 Liquid Glass. This must be corrected in the existing design, not just described in notes:

- Liquid Glass lives only on the functional/control layer: search, readiness pill/status entry, tools menu, map quick controls, Context Deck, sheet navigation/segmented/toolbar controls, alerts. Content (map, lists, forms, logs, content cards, list rows) stays on standard materials or opaque surfaces. No glass-on-glass and no glass on content cards.
- Clearly show the optical recipe, not just a CSS blur: translucent fill, backdrop blur with saturation, a specular rim/highlight, refraction/lensing edge, soft shadow, adaptive light/dark tint, and an interactive press/highlight response.
- Show both Regular and Clear variants where appropriate: Regular for text-heavy controls; Clear only for small controls over the rich map, with sufficient contrast/dimming.
- Group adjacent glass surfaces (search + readiness entry, map quick controls, deck controls) with GlassEffectContainer-like fluid grouping/morphing.
- Use color sparingly on glass; only primary actions/status may be tinted; never tint a whole row of controls. A prominent Stop & Restore may use a danger-tinted prominent glass button but must remain highly legible.
- Include a dedicated Liquid Glass material specimen on the handoff page over real map/content, in light and dark, plus a Reduce Transparency opaque fallback. A small "Reduce Transparency" inspector toggle is encouraged.
- Respect Reduce Transparency, Increase Contrast, and Reduce Motion in the design notes and states. Keep 44 pt targets and accessible labels.
- In the real app, SwiftUI should use native Liquid Glass APIs (`glassEffect(_:in:)`, `GlassEffectContainer`, `.buttonStyle(.glass)` / `.glassProminent`, system bars/sheets/alerts). The HTML prototype approximates this but must make the material unmistakable.

## What to design

Cover the full product shell and these key states with high-fidelity iPhone frames:

1. First-run/setup guidance and permissions reasoning
2. Map idle/ready, setup-needed, and attention states
3. Place selected: favorite, Start Location, Route menu
4. Fixed-location simulation active: telemetry and Stop & Restore
5. Route preview: name, mode, distance, speed, start/reverse/export
6. Route active and paused: progress, speed, controls, Stop
7. Joystick mode: mode, speed, pad, close, Stop still available
8. Device sheet with Setup (Pairing → Tunnel → Device), Health, Diagnostics tabs
9. Connection Health checks and actions
10. Diagnostics log, privacy note, and export/share flow
11. GPX import/export entry, preview, success, error
12. Saved Places, Settings
13. Error/recovery states and Stop & Restore confirmation/restore failure

## Hard constraints

- Preserve every existing feature listed in the PRD. Do not invent features such as manual route drawing, route libraries, language/theme toggles, app icons, Shortcuts, or backup/restore.
- Stop & Restore Real Location must remain discoverable in every active simulation mode and in error states.
- Health reports and diagnostics exports must never expose pairing XML, alt IRK/IRK keys, or Keychain secrets.
- English UI copy; real copy from the docs; no Lorem ipsum, placeholder images, or fake data.
- Self-contained HTML/CSS/JS with local assets only; no external CDN dependencies.
- Use an iPhone device frame (prefer iPhone 15/16 Pro proportions) and show the screens as a design-spec gallery or interactive prototype.
- The active OpenDesign design system ("apple") is the baseline. The product-specific roles and tokens in `../../docs/ui-ux.md` are authoritative where they conflict.
- Deliver `index.html` as the entry file plus any CSS/JS assets needed to preview the design. Keep `DESIGN-NOTES.md` updated with coverage and decisions.

## Deliverable quality bar

The result should look like a premium native iOS 27 app design handoff: clear hierarchy, coherent tokens, complete states, real content, dark-mode coverage for key screens, accessible touch targets and labels, and deliberate motion notes. Liquid Glass must be a visible signature of the app's functional layer. It should be easy for a SwiftUI engineer to translate into the real app using native iOS 27 APIs.
