# Release Checklist

Compact go/no-go list for the next release (2026-12-08). Built on `main @ 3b606b7`, the chain that
carries page interaction, script dialogs, the two-instance example, creation failure
diagnostics, the x64 path without `WebView2Helper.dll`, the new-window policy and ten
self-tests before this wave. This update adds the navigation policy, a twelfth self-test,
and the `SECURITY.md` note that the policy covers only the top-level document. Publishing
is manual and requires explicit maintainer sign-off.

## Automated gates (all green, verified locally)

| Gate | Command | Result |
|------|---------|--------|
| Hygiene (secrets/paths/AI artifacts) | `python scripts/run_checks.py` | PASSED — 0 findings across 249 files |
| Protocol check vs WebView2 SDK 1.0.3650.58 | `python scripts/check_protocol.py` | PASSED — 62 UDF vtable accesses, 4 helper vtable accesses, 5 message ids, 8 DllCall signatures, 3 helper DLLs |
| JS syntax | `node --check` (via run_checks.py) | PASSED — 74 files |
| AutoIt syntax (Au3Check 3.3.18.0) | via run_checks.py | PASSED — 88 files |
| AutoIt self-tests | `python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>` | PASSED — 15 files, 826 checks, on the x86 and again on the x64 interpreter |
| Public safety scan | `node tests/run-tests.js` | PASSED — 252 files, 0 problems |
| AutoIt static analysis | via run-tests.js | PASSED — 88 files, 0 errors, 0 warnings |
| JS bridge tests | via run-tests.js | 13 passed, 0 failed |
| Script injection tests | via run-tests.js | 11 passed, 0 failed |
| Page interaction tests | via run-tests.js | 17 + 6 + 9 passed, 0 failed |
| Extension CSP tests | via run-tests.js | 3 passed, 0 failed |
| Docs/UDF surface alignment | via run-tests.js | 21 UDF files, 52 functions ↔ 56 README rows ↔ 52 wiki sections |

`run_checks.py` runs the self-tests with the interpreter it is given. To cover both
architectures, call it a second time with `AutoIt3_x64.exe`. The fifteen self-tests:

| Self-test | Checks | What it executes |
|-----------|--------|------------------|
| `ArgumentSelfTest.au3` | 150 | the instance argument of the public functions: the array, a raw pointer, a damaged array |
| `BoundsSelfTest.au3` | 6 | the bounds call |
| `CaptureSelfTest.au3` | 5 | the stream of a capture |
| `CreationSelfTest.au3` | 42 | the helper protocol, the controller fence, the guards of a creation |
| `DialogSelfTest.au3` | 41 | the dialog rules, the argument pass-through, refused inputs |
| `DomSelfTest.au3` | 136 | the plumbing of the page scripts |
| `FrameNavigationSelfTest.au3` | 50 | the frame policy texts, the decision of every policy, the two layers of the events, the name of the frame, the two console lines, the refused inputs |
| `InstanceSelfTest.au3` | 48 | what belongs to one instance |
| `JsonSelfTest.au3` | 93 | the JSON quoting |
| `MessageQueueSelfTest.au3` | 11 | the message queue of each instance |
| `NewWindowSelfTest.au3` | 57 | the policy texts, the decision of every policy, the callback arguments, refused inputs |
| `NavigationSelfTest.au3` | 71 | the navigation policy texts, the decision of every policy, the origin and scheme rules, the callback arguments, refused inputs |
| `RegistrySelfTest.au3` | 29 | the event table |
| `ReentrancySelfTest.au3` | 44 | the refusal of a waiting script call in every callback that calls user code, nested callbacks, the one console line, the arguments and the error macros a callback gets and answers |
| `ScriptQueueSelfTest.au3` | 43 | the requests and their handler objects, the answer of the own request, the late answer of a script that timed out, the callback of an asynchronous call, the count of `_WebView2_ScriptQueuePending()`, the row of a closed instance, refused callbacks |

Three fixes of a creation are guarded by a check that was run against a broken copy:
the controller fence (`CreationSelfTest.au3` fails two checks with an empty fence and one
without its call in `_WebView2_Create()`), the window of the UDF (five checks fail
without it) and the message ids of the helper DLL (`check_protocol.py` fails on a UDF
constant that differs, on a base it cannot compute and on one changed message id in a
DLL).

The refusal of a waiting call from inside a callback is guarded the same way: against
sixteen broken copies of the UDF, one at a time - no guard in front of the script call
or in front of the page functions, a handler that does not count itself, a depth that
never falls, a line for every refusal, a wrapper that loses `@error`/`@extended`, a
polling call that goes on after a refusal, a page function that swallows it -
`ReentrancySelfTest.au3` fails between one and 21 named checks, on the x86 and on the
x64 interpreter. Live, the line of the proof that waits inside the message callback was
red with the UDF from before the cut (27 PASS, 1 FAIL: error 4 after 1002 ms on x64 and
1005 ms on x86, `@extended = 0`) and is green with the new one (28 PASS: refused at
once).

## Live proof (machine with WebView2 Runtime required)

Runtime 158.0.4370.61, AutoIt 3.3.16.1. Every run is non-interactive and exits 0 only
when all of its checks pass; all of them were repeated on the x86 and on the x64
interpreter.

| Proof | Command | Result |
|-------|---------|--------|
| Installation smoke | `Example_LiveSmoke.au3 <dir>` | 16 PASS, exit 0 (x64, x86; with `/nohelper` again on both) |
| Page interaction | `Example_PageInteraction.au3 /proof <dir>` | 121 PASS, exit 0 (x64, x86) |
| Script dialogs | `Example_ScriptDialogs.au3 /proof <dir>` | 51 PASS, exit 0 (x64, x86) |
| New windows | `Example_NewWindow.au3 /proof <dir>` | 30 PASS, exit 0 (x64, x86) |
| Navigation policy | `Example_NavigationPolicy.au3 /proof <dir>` | 48 PASS, exit 0 (x64, x86) |
| Frame navigation policy | `Example_FrameNavigation.au3 /proof <dir>` | 27 PASS, exit 0 (x64, x86) |
| Frame navigation soak | `Example_FrameNavigation.au3 /soak` | 2 PASS, exit 0 (x64, x86); 300 frames created and removed: +40 KB (x64), +0 KB (x86); 50 cycles of creating and closing a control, without the policy +440 KB and with it +420 KB (x64), +240 KB and +280 KB (x86) |
| Script queue | `Example_ScriptQueue.au3 /proof <dir>` | 28 PASS, exit 0 (x64, x86) |
| Script queue soak | `Example_ScriptQueue.au3 /soak` | 2 PASS, exit 0 (x64, x86); 12 000 asynchronous calls in 24 blocks, every callback ran once, 0 open; from the first to the last block 0.21 → 0.19 ms per call (x64), 0.25 → 0.23 ms (x86); working set of the script +492 KB (x64), +480 KB (x86) |
| Two instances | `Example_TwoInstances.au3 /proof <dir>` | 82 PASS, exit 0 (x64, x86); `/nohelper` 83 PASS (x64, x86) |
| Web message bridge | `Example_WebMessage.au3 /proof` | callback=116, poll=115 (x64, x86) |
| Script injection | `Example_ScriptInjection.au3 /proof` | 102 messages from a page that never calls `postMessage` (x64, x86) |
| Refused creations | first three steps of the smoke test, fresh process each | 80 runs, no timeout (x64, x86; 30 + 30 with the helper DLL, 10 + 10 without): error 7 at once, refused creation error 4 in 213–241 ms, every real instance created |

The smoke test measures what a refused creation costs now: a user data folder below a
file answers at once with error 7, a creation the runtime refuses answers in 213–242 ms
with error 4 and the HRESULT of the runtime (`0x80070578` for a parent window that is no
window) in `@extended`. Before this wave the same case ended as a timeout.

The rendered proofs are in `docs/assets/`: `livesmoke-proof.png`, `newwindow-proof.png`,
`navigationproof.png`, `scriptdialogs-proof.png`, `twoinstances-proof.png`,
`scriptinjection-proof.png`, `framenavigation-proof.png` and `scriptqueue-proof.png`.
Each shows the page the runtime rendered, the proof pictures name the number of checks
that passed before the capture, and no picture shows a failure or an empty band. The two
new pictures were checked by their pixels (canvas `#16202e`, surface `#1e2c40`, accent
`#7fd88f`, border `#2f4258`, text `#e8eaf0`, muted `#93a3ba`) and by the readout the
checks wrote into the page; a review by a model that looks at the picture itself is
still open.

## What this wave changed for a user

- `_WebView2_Create()` answered a creation the runtime refused as a timeout after the
  whole wait. It answers error 3 or 4 at once, with the HRESULT in `@extended`;
  `@extended = 2` still means a timeout. A user data folder that is a file or lies below
  one is refused with error 7 before the runtime is started.
- Each step of a creation waits 60 seconds (`$WV2_CREATE_TIMEOUT`) instead of 15; on a
  machine under full load the runtime needed up to 21 seconds.
- Without `WebView2Helper.dll`, `_WebView2_Create()` failed on x64. The `/nohelper`
  runs above pass there.
- With two controls, navigation completion, the callbacks and the message queue belong to
  the instance; a second `_WebView2_Set*Callback()` call no longer reports an event
  twice.
- A damaged instance array is refused with error 1 instead of ending in a fatal AutoIt
  error; `_WebView2_CapturePreview()` no longer crashes the x86 interpreter;
  `_WebView2_WaitForNavigation()`, `_WebView2_PollWebMessage()` and
  `_WebView2_SetBounds()` set `@error` on their failure paths.
- `window.open()` opened a second window that no one could answer. One call decides for
  every request of the instance: `_WebView2_SetNewWindowPolicy()` blocks the window
  (default), lets the runtime decide, sends a web address to the system browser, or lets
  a callback decide per request.
- A page could navigate the top-level document wherever it wanted - a link, a form, a
  script that sets `location.href`. One call decides for every navigation of the
  instance: `_WebView2_SetNavigationPolicy()` blocks it (default), lets the runtime
  decide, keeps an allow-list of origins, or lets a callback decide per navigation.
- A frame of the page could still navigate wherever it wanted: an iframe is its own
  rectangle and never reached the policy of the top-level document. One call decides for
  every frame navigation of the instance: `_WebView2_SetFrameNavigationPolicy()` blocks
  it (default), lets the runtime decide, keeps an allow-list of origins, or lets a
  callback decide per navigation - with the name of the frame as its fourth argument.
- `_WebView2_ExecuteScript()` returned the late answer of a script that timed out as the
  result of the next call. Every call has its own completion handler and its own request
  now, so a late answer is dropped; a completion that reports a failure ends the call
  with error 4 and the HRESULT in `@extended`.
- `_WebView2_ExecuteScriptAsync()` never called its callback. It gets the answer now
  (`YourFunc($sResult, $bSuccess)`), and a callback that is no function is refused with
  error 4.
- A script call made from inside a callback of the UDF waited for its whole timeout and
  ended with error 4, because no answer can arrive while the callback runs. From inside
  a callback `_WebView2_ExecuteScript()` and the page interaction functions answer error
  4 with `@extended = 0x80010001` at once now, and the process gets one console line.
  `_WebView2_ExecuteScriptAsync()` still works there.

## Known limitations (documented, non-blocking)

- The creation state is kept once per process: create instances one after the other. A
  second `_WebView2_Create()` from inside a WebView2 callback answers error 6.
- What is kept for a controller is cleared before the runtime is asked for one. What the
  helper DLL keeps itself for a late answer is not cleared with it, and a late answer
  that arrives during the wait of the next creation is not told apart.
- The injected script only affects documents created **after** the call — inject before
  navigating.
- A page running in a sandbox or under a restrictive Content-Security-Policy can limit
  what the injected script may do; a sandbox without `allow-modals` ignores `alert()`.
- Script dialogs: one policy per process (the last call wins for all instances); the
  function must run before the first navigation; the callback must not call a WebView2
  function; accepting `beforeunload` lets a page leave without asking.
- New windows: one policy per process (the last call wins for all instances); the
  callback runs while the page waits and must not call a WebView2 function.
- Frame navigation: one policy per process (the last call wins for all instances); call
  the function before the first navigation. Only the event of a frame knows the frame and
  its name, and a frame that existed before the call has none: a callback policy cancels
  such a frame and the instance writes one console line, the same for every frame on a
  runtime from before `ICoreWebView2Frame2` (1.0.1108.44). The name is page content and
  no identity - two frames may carry the same name. A `"deny"` policy also cancels the
  `about:blank` navigation of a frame a page creates and leaves empty.
- A request of a script that never answers stays in the queue of `WebView2_ScriptQueue.au3`
  for the process lifetime: the runtime may still call its handler, so the handler object
  must not be freed.
- The callback of `_WebView2_ExecuteScriptAsync()` arrives when the UDF pumps messages
  the next time; a script that waits in its own message loop without calling the UDF
  never gets it.
- No script call waits inside a callback of the UDF: `_WebView2_ExecuteScript()` and
  the page interaction functions are refused there (error 4, `@extended = 0x80010001`).
  A callback that needs something from the page starts an asynchronous call.

## Zero-leak status

- Diff of the branch scanned: no credentials, no absolute local paths, no private
  IPs/hostnames, no AI artifacts. Console output of a live run names local install
  paths; no such path is written into a tracked file.
- The hygiene gate (above) additionally scanned all 237 files of the working tree.

## Before publishing (manual steps)

1. Verify all CI checks pass on `main`.
2. Spot-check the GitHub rendering of README.md and the wiki pages.
3. Tag the release (recommended: v2.1.0) and update this file's "Verified" line.

No deploy pipeline is configured for this repository — the only CI workflow is the
`Public Hygiene Gate` (`hygiene.yml`, runs on PRs and main pushes; it runs the hygiene
scan and the protocol check). Nothing publishes automatically.
