# Release Checklist

Compact go/no-go list for the next release (2026-12-10). Built on `main @ 6ce0daa`, the chain
that carries page interaction, script dialogs, the two-instance example, creation failure
diagnostics, the x64 path without `WebView2Helper.dll`, the new-window policy, the
navigation policy, the frame policy, the script queue and fourteen self-tests before this
wave. This update adds the eight cuts of `docs/REGELWERK.md`: the script queue that finds
its request by number and lets go of it, the frame policy in two layers, the refusal of a
waiting call from inside a callback, a creation whose result no window message can forge,
the search for the two DLLs without the system and profile folders (**breaking**), the
source of a web message, three self-tests and two static rules of the UDF. Publishing is
manual and requires explicit maintainer sign-off.

## Automated gates (all green, verified locally)

| Gate | Command | Result |
|------|---------|--------|
| Hygiene (secrets/paths/AI artifacts) | `python scripts/run_checks.py` | PASSED — 0 findings across 257 files |
| Protocol check vs WebView2 SDK 1.0.3650.58 | `python scripts/check_protocol.py` | PASSED — 63 UDF vtable accesses, 4 helper vtable accesses, 5 message ids, 7 DllCall signatures, 3 helper DLLs |
| Rules of the UDF | `python scripts/check_udf_rules.py` | PASSED — 22 files, 2 rules: nothing in `Include/` reads `wParam` or `lParam`, and no function that opens a DLL names the system or profile folder |
| JS syntax | `node --check` (via run_checks.py) | PASSED — 74 files |
| AutoIt syntax (Au3Check 3.3.16.1) | via run_checks.py | PASSED — 94 files |
| AutoIt self-tests | `python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>` | PASSED — 17 files, 892 checks, on the x86 and again on the x64 interpreter |
| Public safety scan | `node tests/run-tests.js` | PASSED — 257 files, 0 problems |
| AutoIt static analysis | via run-tests.js | PASSED — 94 files, 0 errors, 0 warnings |
| JS bridge tests | via run-tests.js | 13 passed, 0 failed |
| Script injection tests | via run-tests.js | 11 passed, 0 failed |
| Page interaction tests | via run-tests.js | 17 + 6 + 9 passed, 0 failed |
| Extension CSP tests | via run-tests.js | 3 passed, 0 failed |
| Docs/UDF surface alignment | via run-tests.js | 22 UDF files, 52 functions ↔ 57 README rows ↔ 52 wiki sections |

The 57th README row is the troubleshooting row of the refused creation
(`_WebView2_Create()` answers error 4 with `@extended = 0x800700AA`), which starts like a
function row; the 52 functions have 52 rows and 52 wiki sections.

The safety scan counts every file of the working tree, the ignored ones too. The bytecode
cache that Python leaves in `scripts/__pycache__` after `run_checks.py` ran adds five files
to the count; 257 is the tree without it.

`run_checks.py` runs the self-tests with the interpreter it is given. To cover both
architectures, call it a second time with `AutoIt3_x64.exe`. The seventeen self-tests:

| Self-test | Checks | What it executes |
|-----------|--------|------------------|
| `ArgumentSelfTest.au3` | 150 | the instance argument of the public functions: the array, a raw pointer, a damaged array |
| `BoundsSelfTest.au3` | 6 | the bounds call |
| `CaptureSelfTest.au3` | 5 | the stream of a capture |
| `CreationSelfTest.au3` | 43 | the guards of a creation, a window message that is no answer, a helper DLL without the new export, which file the two searches load |
| `DialogSelfTest.au3` | 41 | the dialog rules, the argument pass-through, refused inputs |
| `DomSelfTest.au3` | 136 | the plumbing of the page scripts |
| `FrameNavigationSelfTest.au3` | 50 | the decision of every policy, the two layers of the events, the name of the frame, the two console lines, the table of the instances, the refused inputs |
| `HelperProtocolSelfTest.au3` | 38 | what the wait of a creation reads from the handler of the helper DLL: the result whatever a message says, an answer of another handler, the fence of the controller state, the window the handler reports on |
| `InstanceSelfTest.au3` | 48 | what belongs to one instance |
| `JsonSelfTest.au3` | 93 | the JSON quoting |
| `MessageQueueSelfTest.au3` | 11 | the message queue of each instance |
| `NavigationSelfTest.au3` | 71 | the navigation policy texts, the decision of every policy, the origin and scheme rules, the callback arguments, refused inputs |
| `NewWindowSelfTest.au3` | 57 | the policy texts, the decision of every policy, the callback arguments, refused inputs |
| `ReentrancySelfTest.au3` | 44 | the refusal of a waiting script call in every callback that calls user code, nested callbacks, the one console line, the arguments and the error macros a callback gets and answers |
| `RegistrySelfTest.au3` | 29 | the event table |
| `ScriptQueueSelfTest.au3` | 43 | the requests and their handler objects, the answer of the own request, the late answer of a script that timed out, the callback of an asynchronous call, the count of `_WebView2_ScriptQueuePending()`, the row of a closed instance, refused callbacks |
| `WebMessageSelfTest.au3` | 27 | a callback with two parameters, by name and by reference, the order of the two arguments, a callback with one parameter, event arguments without a source, a callback of three parameters, and that every message is queued as before |

Every fix of this wave is guarded by a check that was run against a broken copy, one
mutant at a time, on the x64 interpreter (the reentrancy and the frame mutants again on
x86):

- **Script queue** (`ScriptQueueSelfTest.au3`): a wait that goes by the place in the queue
  fails one check, a count that counts answered rows fails three, a cleanup that runs at
  the next new call only fails one, a callback that runs in `_WebView2_Close()` fails one.
  Live, the proof against the UDF from before the cuts failed six checks (9 requests open
  after a renderer that hangs, a callback from a closed control); after the cuts it fails
  five checks against a count of answered rows and two against a callback that runs in
  `_WebView2_Close()`.
- **Frame policy** (`FrameNavigationSelfTest.au3`, 50 checks): a callback that is called
  with three arguments fails three checks, no wide net behind the event of the frame two,
  and one each for a mark that is deleted in the first instance only, no query of the
  capability, a decision that is not written under a fixed policy, and a table that keeps
  the row of a closed instance. In the soak, a frame reference that is not released grows
  the memory by 340 KB over 300 frames, and a reference that is taken per decision by
  19 220 KB.
- **Refusal from inside a callback** (`ReentrancySelfTest.au3`): sixteen broken copies,
  one to 21 named checks. Live, the line of the proof that waits inside the message
  callback was red with the UDF from before the cut (27 PASS, 1 FAIL: error 4 after
  1002 ms on x64 and 1005 ms on x86, `@extended = 0`) and is green with the new one
  (28 PASS: refused at once).
- **Forged creation message**: before the fix, all four kinds of message together ended
  both creations with `@error = 3` and the pointer `0x1234` of the forger, on x64 and on
  x86 — four checks failed. One kind alone failed one to four checks, except the message
  of the controller with a pointer: its log ends right after `Controller created: 4660`,
  with no result line. Against broken copies after the fix: a window procedure that reads
  `lParam` or `wParam` again, or a wait that takes the pointer out of the message it
  pumped, fails the static rule with one finding and two to five checks of the self-tests
  of a creation (live, the proof stays green against a window procedure that reads
  `lParam` while the helper DLL is in use, because the wait asks the handler; with
  `/nohelper` it fails three checks). A helper DLL that answers with the last object of
  any creation fails four of them, one that answers for memory that is no handler one.
- **Controller fence and window of the UDF**: an empty `_WV2CB_FenceControllerState()`
  and a missing call in `_WebView2_Create()` fail one check of
  `HelperProtocolSelfTest.au3` each; a missing window fails one check of
  `CreationSelfTest.au3` and one of `HelperProtocolSelfTest.au3`.
- **DLL search**: a fallback to `@SystemDir` or `@LocalAppDataDir` fails the static rule
  with one finding; a relative path that counts from the working directory again fails
  three checks of `CreationSelfTest.au3` for the loader and four for the helper.
- **Web message source** (`WebMessageSelfTest.au3`): a callback that gets the message
  only fails nine checks, arguments the other way round nine, `get_Source` read from
  the place of `get_WebMessageAsJson` six plus the protocol check. A callback with one
  parameter that no longer runs fails two checks and four of `InstanceSelfTest.au3`.
- **Literal vtable index** (`check_protocol.py`): ten mutants, eight refused; a comment
  and a struct that is no vtable pass.

The message ids of the helper DLL are guarded by `check_protocol.py` as before (it fails
on a UDF constant that differs, on a base it cannot compute and on one changed message id
in a DLL); that part of the check did not change in this wave.

## Live proof (machine with WebView2 Runtime required)

Runtime 158.0.4370.61, AutoIt 3.3.16.1. Every run is non-interactive and exits 0 only
when all of its checks pass; all of them were run on the x86 and on the x64 interpreter,
one after the other, on the working tree of this wave.

| Proof | Command | Result |
|-------|---------|--------|
| Installation smoke | `Example_LiveSmoke.au3 <dir>` | 16 PASS, exit 0 (x64, x86; with `/nohelper` again on both) |
| Page interaction | `Example_PageInteraction.au3 /proof <dir>` | 121 PASS, exit 0 (x64, x86) |
| Script dialogs | `Example_ScriptDialogs.au3 /proof <dir>` | 51 PASS, exit 0 (x64, x86) |
| New windows | `Example_NewWindow.au3 /proof <dir>` | 30 PASS, exit 0 (x64, x86) |
| Navigation policy | `Example_NavigationPolicy.au3 /proof <dir>` | 48 PASS, exit 0 (x64, x86) |
| Frame navigation policy | `Example_FrameNavigation.au3 /proof <dir>` | 27 PASS, exit 0 (x64, x86) |
| Frame navigation soak | `Example_FrameNavigation.au3 /soak` | 2 PASS, exit 0 (x64, x86); 300 frames created and removed: +40 KB (x64), +20 KB (x86); 50 cycles of creating and closing a control, without the policy +420 KB and with it +420 KB (x64), +280 KB and +260 KB (x86) |
| Script queue | `Example_ScriptQueue.au3 /proof <dir>` | 28 PASS, exit 0 (x64, x86) |
| Script queue soak | `Example_ScriptQueue.au3 /soak` | 2 PASS, exit 0 (x64, x86); 12 000 asynchronous calls in 24 blocks, every callback ran once, 0 open; from the first to the last block 0.20 → 0.18 ms per call (x64), 0.27 → 0.21 ms (x86); working set of the script +572 KB (x64), +484 KB (x86) |
| Two instances | `Example_TwoInstances.au3 /proof <dir>` | 82 PASS, exit 0 (x64, x86); `/nohelper` 83 PASS (x64, x86) |
| Forged creation message | `Example_CreationMessage.au3 <dir> [/nohelper] [/variant N]` | 11 PASS, exit 0 (x64, x86; twice with the helper DLL, twice with `/nohelper`, and once for each of the four kinds of message alone) |
| Web message bridge | `Example_WebMessage.au3 /proof` | 4 PASS, exit 0 (x64, x86); callback=116, poll=115 (x64) and 116 (x86) — the poll count depends on timing; every message names `about:blank` as its source |
| Script injection | `Example_ScriptInjection.au3 /proof` | 102 messages from a page that never calls `postMessage` (x64, x86) |

The smoke test measures what a refused creation costs: a user data folder below a file
answers at once with error 7, a creation the runtime refuses answers in 216–223 ms with
error 4 and the HRESULT of the runtime (`0x80070578` for a parent window that is no
window) in `@extended`, with and without the helper DLL. Before the cut of this wave the
refusal arrived just as fast (248 ms on x64, 258 ms on x86), but its result came out of a
window message: under the four kinds of forged message together the same case ended with
`@error = 3` and the pointer of the forger, after 270 ms and 308 ms.

The memory numbers of the two soaks move by some ten KB from run to run. The limits are
100 KB of noise over 300 frames and 100 KB between the cycles with and without the frame
policy.

The rendered proofs are in `docs/assets/`: `livesmoke-proof.png`, `newwindow-proof.png`,
`navigationproof.png`, `scriptdialogs-proof.png`, `twoinstances-proof.png`,
`scriptinjection-proof.png`, `framenavigation-proof.png` and `scriptqueue-proof.png`.
Each shows the page the runtime rendered; six name how many checks had passed before the
capture (25 to 80, and twelve `PASS` rows in the smoke test) and none shows a failure. They
come from x64 runs; the x86 runs are proven by their logs. On 2026-12-10 a model that looks
at the picture itself sighted all eight: every readout is filled, five pictures name the
runtime 158.0.4370.61, and the frame picture shows the denied frame empty next to the three
frames that loaded. The two new pictures were checked before that by their pixels (canvas
`#16202e`, surface `#1e2c40`, accent `#7fd88f`, border `#2f4258`, text `#e8eaf0`, muted
`#93a3ba`) and by the readout the checks wrote into the page.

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
  Every frame created after the call gets an event of its own that decides alone, frames
  nested in a frame included.
- `_WebView2_ExecuteScript()` returned the late answer of a script that timed out as the
  result of the next call. Every call has its own completion handler and its own request
  now, so a late answer is dropped; a completion that reports a failure ends the call
  with error 4 and the HRESULT in `@extended`. The memory of an answered request is
  released right after the hand-over, `_WebView2_Close()` clears the requests of its
  instance, and `_WebView2_ScriptQueuePending()` says how many are open.
- `_WebView2_ExecuteScriptAsync()` never called its callback. It gets the answer now
  (`YourFunc($sResult, $bSuccess)`), and a callback that is no function is refused with
  error 4.
- A script call made from inside a callback of the UDF waited for its whole timeout and
  ended with error 4, because no answer can arrive while the callback runs. From inside
  a callback `_WebView2_ExecuteScript()` and the page interaction functions answer error
  4 with `@extended = 0x80010001` at once now, and the process gets one console line.
  `_WebView2_ExecuteScriptAsync()` still works there.
- The window procedure of a creation took the environment or the controller out of two
  window messages, and any process of the same user can post them: a forged message made
  a creation take a pointer of the forger. The message only wakes the waiting call now;
  the result is read from the handler that was made for that creation.
- **Breaking:** the UDF no longer looks for `WebView2Loader.dll` and
  `WebView2Helper.dll` in the system folder, in `System32` and `SysWOW64`, or in the
  profile of the user. It knows the folder of the script, a `bin` folder next to it or up
  to three levels above it, and an `Include` folder next to it or one level above. An
  installation that kept the DLLs in one of the old places moves them next to the script
  or names the files before the first creation: `_WebView2_GetLoaderDll($sPath)` and
  `_WV2CB_LoadHelperDll($sPath)`. A relative path counts from the folder of the script,
  never from the working directory.
- `WebView2Helper.dll` was rebuilt. The UDF does not use a helper DLL of an earlier
  version any more: the console says so and the script runs without the DLL. Update
  `bin/` together with `Include/`.
- The callback of `_WebView2_SetMessageCallback()` gets a second argument, the source of
  the message: `Func _OnWebMessage($sMessage, $sSource)`. A callback with one parameter
  runs as before, and `_WebView2_PollWebMessage()` returns the message alone.
- The default user data folder is `@AppDataDir & "\WebView2UDF"` (the wiki said
  `@LocalAppDataDir`). While the browser process of that folder from an earlier host is
  alive, a creation answers `@error = 4` with `@extended = 0x800700AA`: wait and create
  again.

## Known limitations (documented, non-blocking)

- The creation state is kept once per process: create instances one after the other. A
  second `_WebView2_Create()` from inside a WebView2 callback answers error 6.
- The result of a creation step is read from the handler that was made for that creation,
  so a late answer of an earlier creation does not reach the next one. Without
  `WebView2Helper.dll` the two handlers of AutoIt exist once per process. There a
  controller answer of an earlier creation that arrives while the environment of the next
  one is created is put away before the runtime is asked for a controller; one that
  arrives after that point would be taken for the answer of the next creation. That
  window was not reached in a measurement.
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
- A request of a script that never answers keeps its row and its handler object for the
  lifetime of the process, because the runtime may still call that handler, and
  `_WebView2_ScriptQueuePending()` counts it. `_WebView2_Close()` ends what it can: with
  a renderer that hangs the runtime still answers, the row goes and no callback runs
  (measured). A request whose answer never comes stays counted after the close; that
  case was not reached in a measurement.
- The callback of `_WebView2_ExecuteScriptAsync()` runs on the UI thread inside the
  completion handler, without the script doing anything: AutoIt dispatches its messages
  in `Sleep()` and between its statements. It does not arrive while the script stays
  inside a native call, and not for a control that is closed before the answer.
- No script call waits inside a callback of the UDF: `_WebView2_ExecuteScript()` and
  the page interaction functions are refused there (error 4, `@extended = 0x80010001`).
  A callback that needs something from the page starts an asynchronous call.
- The source of a web message names the top-level document that raised the event, not
  the script that ran; a frame that posts through `parent.chrome.webview` names the page.
  `_WebView2_PollWebMessage()` returns the message without its source.
- The rule that no function of the UDF names the system or profile folder is static. A
  DLL that someone puts into one of the folders the search knows is still loaded.
- Without `$sUserDataFolder` every application of the same user shares
  `@AppDataDir & "\WebView2UDF"`. A host that ended the hard way can leave its browser
  process behind, and the next start is refused for up to a minute (`@error = 4`,
  `@extended = 0x800700AA`): wait and create again.
- A page whose renderer hangs answers no script call. Measured once, on x64, with an
  endless loop in the page and 3 000 calls: the first thousand never answered, the
  others were answered `null` and reported as a success, and a fresh synchronous call
  returned `null` with `@error = 0`. The cause is not investigated; read `null` from a
  page that may hang with care.

## Zero-leak status

- Diff of the branch scanned: no credentials, no absolute local paths, no private
  IPs/hostnames, no AI artifacts. Console output of a live run names local install
  paths; no such path is written into a tracked file.
- The hygiene gate (above) scanned all 257 files of the working tree, tracked and not
  ignored; the whole branch is in them.

## Before publishing (manual steps)

1. Verify all CI checks pass on `main`.
2. Spot-check the GitHub rendering of README.md and the wiki pages.
3. Tag the release (recommended: v2.1.0) and update the date in the first line of this file.

No deploy pipeline is configured for this repository — the only CI workflow is the
`Public Hygiene Gate` (`hygiene.yml`, runs on PRs and main pushes; it runs the hygiene
scan, the protocol check and the two rules of the UDF). The step of the rules was added in
this wave and has not run on GitHub yet; the three scripts pass locally under Python 3.12,
the version the workflow uses. Nothing publishes automatically.
