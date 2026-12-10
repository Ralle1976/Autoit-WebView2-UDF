# Roadmap

## Current Scope

- Native COM WebView2 integration for AutoIt3 (`Include/WebView2_*.au3`)
- Page interaction: wait for, read, fill and click elements by CSS selector (`Include/WebView2_Dom.au3`)
- Script dialogs: answer `alert`, `confirm` and `prompt` without a human click (`Include/WebView2_Dialog.au3`)
- Navigation policy: decide what the top-level document's navigation does (`Include/WebView2_Navigation.au3`)
- Frame navigation policy: the same four policies for the frames of a page (`Include/WebView2_FrameNavigation.au3`)
- Script queue: one completion handler and one request per `ExecuteScript` call (`Include/WebView2_ScriptQueue.au3`)
- Frame events: the navigation event of a frame and a table with one row per instance (`Include/WebView2_Frames.au3`)
- Reentrancy guard: a wait from inside a callback fails fast (`Include/WebView2_Reentrancy.au3`)
- Web message event: the message and the source of the document that raised it (`Include/WebView2_WebMessage.au3`)
- C helper DLL (`src/WebView2Helper.c`) with x86/x64 build scripts
- Optional extensions (`WV2_Chart`, `WV2_Animation`, `WV2React`) and `SQLiteManager` example

## Near-Term Priorities

- Maintain compatibility with current Microsoft Edge WebView2 Runtime releases and AutoIt 3.3.16+
- Keep x86/x64 helper build scripts and callback examples reproducible
- Fix reported COM/event-loop bugs with minimal reproduction scripts

## Stage 3 of the Rules (Built, Not Merged)

Rules: `docs/REGELWERK.md`; verdict and measurements: `docs/EGM_STUFE2.md`; checks:
`docs/ACCEPTANCE_TESTS.md` section J; evidence: `docs/wave-8-Autoit-WebView2-UDF.md`. The
blueprint of stage 1 was rejected as written: a second model family, a hostile buyer's audit
and a chief architect's audit attacked it, and every finding was re-measured on the runtime
(x64 and x86). Stage 3 built the rules of the verdict in eight cuts. Seven of them were
made behind a check that was red before the cut; for the eighth, the DLL search, five
mutants bring the old state back, and each one fails:

- Script queue: every wait finds its row by request number (a waiting call could return the
  answer of another request — measured, x64 and x86); answered rows are freed at cleanup
  points outside the callback of the runtime; a public `_WebView2_ScriptQueuePending()`
  counts the requests without an answer; a waiting call from inside a callback fails fast
  instead of blocking until its timeout
- Frame name: two layers. The WebView2-wide event stays and covers the frames without their
  own event; every frame created after the policy call gets its own navigation handler, and
  the callback receives the frame name as a fourth argument (a three-argument callback stays
  valid)
- Security: the result of a creation step comes from the handler of that creation, never
  from a window message (a second process could hand the UDF a pointer — measured; the
  helper DLL has a new export and was rebuilt); the DLL search knows the folder of the
  script and `bin`/`Include` there and above it, not the system and profile folders; the
  message callback receives the source of the document
- Docs that promised the old state: late answer, frame callback, default folder, release
  checklist (`docs/REGELWERK.md` section 6)

The pump-once call is vetoed: the async callback arrives without any call into the UDF
(measured), so the premise of that milestone was wrong. This is a scope change against the
milestone "public pump-once API".

## Extension Hooks (dock without rework)

- Policies per instance instead of per process (today the last call wins for all instances)
- A frame-name allow-list as its own policy (today the callback receives the name per
  navigation and compares it itself; the UDF holds no reference to a frame)
- A pump call in its own file (unbuilt): the eight wait loops dispatch messages, and none of
  them checks `WM_QUIT` (read in code, not measured)
- An origin allow-list for messages (the callback receives the source as its second argument
  since stage 3 and compares it itself)
- A default folder per application under `@LocalAppDataDir` (maintainer decision; today
  every application of a user profile shares one roaming folder)
- Origin binding as an API (today a documented recipe)
- Handler release (`remove_*` calls) with a measured benefit
- Downloads, `PrintToPdf`, cookies and profiles as modules below the umbrella
- A repo-wide check that AutoIt array loops stop at `UBound($a) - 1`

## Backlog

- Page interaction, next steps: setters for text, attribute and property; frames and
  shadow DOM

## Next Milestone

- Release tag v2.1.0, the PR and the answer to issue #1 after the maintainer's go
  (see `docs/RELEASE_CHECKLIST.md`); before that the merge of the branch that carries stage
  3 (`docs/wave-8-Autoit-WebView2-UDF.md`). Issue #1 needs only the reply: recipe and demo are
  verified (`_WebView2_InjectValuePoller()`), without a pump call

## Maintenance & Quality

- Automated zero-leak repository hygiene checks in CI
- Keep API documentation and examples aligned with `Include/`

## Non-Goals

- Adding ActiveX wrappers or third-party browser engines
- Bundling heavy external runtime dependencies into the core UDF
