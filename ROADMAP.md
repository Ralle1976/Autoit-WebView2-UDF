# Roadmap

## Current Scope

- Native COM WebView2 integration for AutoIt3 (`Include/WebView2_*.au3`)
- Page interaction: wait for, read, fill and click elements by CSS selector (`Include/WebView2_Dom.au3`)
- Script dialogs: answer `alert`, `confirm` and `prompt` without a human click (`Include/WebView2_Dialog.au3`)
- C helper DLL (`src/WebView2Helper.c`) with x86/x64 build scripts
- Optional extensions (`WV2_Chart`, `WV2_Animation`, `WV2React`) and `SQLiteManager` example

## Near-Term Priorities

- Maintain compatibility with current Microsoft Edge WebView2 Runtime releases and AutoIt 3.3.16+
- Keep x86/x64 helper build scripts and callback examples reproducible
- Fix reported COM/event-loop bugs with minimal reproduction scripts

## Backlog

- Page interaction, next steps: setters for text, attribute and property; frames and
  shadow DOM
- `NewWindowRequested` (`target="_blank"`): decide whether a new window opens in the
  same WebView2, the default browser or not at all
- Cancel a navigation in `NavigationStarting` (allow-list of origins)
- `_WebView2_ExecuteScript()` returns the late answer of a script that timed out as the
  result of the next call (the page interaction functions already drop it)
- A repo-wide check that AutoIt array loops stop at `UBound($a) - 1`; today only
  `tests/lib/script-injection-tests.js` guards its module

## Next Milestone

- Release tag v2.1.0 after the maintainer's go (see `docs/RELEASE_CHECKLIST.md`)

## Maintenance & Quality

- Automated zero-leak repository hygiene checks in CI
- Keep API documentation and examples aligned with `Include/`

## Non-Goals

- Adding ActiveX wrappers or third-party browser engines
- Bundling heavy external runtime dependencies into the core UDF
