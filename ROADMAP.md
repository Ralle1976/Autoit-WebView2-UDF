# Roadmap

## Current Scope

- Native COM WebView2 integration for AutoIt3 (`Include/WebView2_*.au3`)
- Page interaction: wait for, read, fill and click elements by CSS selector (`Include/WebView2_Dom.au3`)
- Script dialogs: answer `alert`, `confirm` and `prompt` without a human click (`Include/WebView2_Dialog.au3`)
- Navigation policy: decide what the top-level document's navigation does (`Include/WebView2_Navigation.au3`)
- Frame navigation policy: the same four policies for the frames of a page (`Include/WebView2_FrameNavigation.au3`)
- Script queue: one completion handler and one request per `ExecuteScript` call (`Include/WebView2_ScriptQueue.au3`)
- C helper DLL (`src/WebView2Helper.c`) with x86/x64 build scripts
- Optional extensions (`WV2_Chart`, `WV2_Animation`, `WV2React`) and `SQLiteManager` example

## Near-Term Priorities

- Maintain compatibility with current Microsoft Edge WebView2 Runtime releases and AutoIt 3.3.16+
- Keep x86/x64 helper build scripts and callback examples reproducible
- Fix reported COM/event-loop bugs with minimal reproduction scripts

## Next Wave (Blueprint)

Blueprint: `docs/RAHMENPLAN.md` (sections 8–9), `docs/LANDKARTE.md` (domain map),
`docs/SPEC_WALL.md` § 13 (draft spec), `docs/ACCEPTANCE_TESTS.md` section J (planned
checks). Three gaps of wave 7 become the next feature set:

- Frame name: the frame policy moves its event source to `ICoreWebView2_4::add_FrameCreated`
  plus `ICoreWebView2Frame2::add_NavigationStarting` per frame; the callback receives the
  frame name as a fourth argument. The SDK has no frame enumeration, so frames older than
  the first policy call stay outside it — the documented pattern is to call the policy
  before the first navigation (same as the script dialogs)
- Script queue made visible: a public `_WebView2_ScriptQueuePending()` counts open rows;
  `_WebView2_Pump()` frees answered abandoned rows without a new call; freeing
  never-answering rows on close is decided only after a measured sandbox proof
- Pump-once: a public `_WebView2_Pump()` dispatches the thread's pending messages once and
  returns their count, so async callbacks arrive in the caller's own loop (the recipe for
  issue #1: receive values that change every ~100 ms from a page you do not own)

## Extension Hooks (dock without rework)

- Policies per instance instead of per process (today the last call wins for all instances)
- A frame-name allow-list, once names exist (the frame table carries names from day one)
- Origin binding as an API (today a documented recipe)
- Handler release (`remove_*` calls) with a measured benefit
- Downloads, `PrintToPdf`, cookies and profiles as modules below the umbrella
- A repo-wide check that AutoIt array loops stop at `UBound($a) - 1`

## Backlog

- Page interaction, next steps: setters for text, attribute and property; frames and
  shadow DOM

## Next Milestone

- Release tag v2.1.0, the PR and the answer to issue #1 after the maintainer's go
  (see `docs/RELEASE_CHECKLIST.md`)

## Maintenance & Quality

- Automated zero-leak repository hygiene checks in CI
- Keep API documentation and examples aligned with `Include/`

## Non-Goals

- Adding ActiveX wrappers or third-party browser engines
- Bundling heavy external runtime dependencies into the core UDF
