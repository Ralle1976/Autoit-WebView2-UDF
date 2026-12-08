# DESIGN.md — Autoit-WebView2-UDF

This repository is a library, so design applies to the surfaces a person actually sees:
the example windows, the demo pages they render, the proof screenshots in `docs/assets/`
and the HTML manual. Those surfaces exist to prove what the library does. Every pixel
has to carry evidence — a measured value, a state, a result — and nothing decorative.

## Aesthetic Direction
- Domain & visual reference: a measurement bench. Values sit in labelled rows the way an
  oscilloscope readout does; density and typography follow the Edge DevTools panel
  (scannable rows, monospace values).
- Surface mode: dark matte-graphite. One mode only — the pages are rendered inside
  WebView2 on Windows.

## Tokens
- Canvas / Surface / Border: `#16202e` / `#1e2c40` / `#2f4258`
- Text Primary / Muted: `#e8eaf0` / `#93a3ba`
- Single Accent: `#7fd88f` — used ONLY for the primary button and the active state
- Signals (status only): Success `#4ade80` | Warning `#fbbf24` | Danger `#fca5a5`

Contrast against the canvas, computed with the WCAG relative-luminance formula:
text 13.6:1, muted 6.4:1, accent 9.5:1, success 9.4:1, warning 9.8:1, danger 8.6:1.
Muted on a surface reaches 5.5:1. Status is never shown by colour alone — every signal
is paired with a text label.

## Typography
- Display / Headings: Segoe UI, weight 600, tracking `-0.01em`
- Body: Segoe UI, 14px, line-height 1.5
- Data / Mono: Consolas, `font-variant-numeric: tabular-nums` — values, selectors, timestamps

## Layout & Elevation
- Workbench split: a form or input column on the left (about 60 %), a readout column on
  the right (about 40 %), separated by a `1px` hairline. Never a row of equal cards.
- Rows, not boxes: label on the left in muted text, value on the right in mono.
- Radius: `4px` for controls, `6px` for panels.
- Borders: `1px` hairlines and tonal surface steps only — no drop shadows.
- Motion: none, or `transition-colors` at 150ms on hover and state changes. Respect
  `prefers-reduced-motion`.

## Example Windows
- One AutoIt GUI per example, default system chrome. A status rail above the WebView
  carries one line per step; the page itself shows the state.
- A `/proof` switch runs the same steps without interaction and exits with the number of
  failed checks, so a screenshot and a log can be produced by a script.

## Forbidden in This Repo
- Zero blue/purple gradients, zero ambient glow orbs, zero sparkle hero with three
  equal cards, zero `transition-all`, zero shadow stacking.
- Zero rounded-2xl-everything, zero decorative KPI tiles, zero placeholder charts.
- No signal colour as decoration and no accent outside the primary action and the
  active state.
