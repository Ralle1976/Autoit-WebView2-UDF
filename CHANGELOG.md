# Changelog

All notable changes to the WebView2 UDF are documented here.

## [Unreleased]

### Added

- Page interaction (`Include/WebView2_Dom.au3`, its script templates in
  `WebView2_DomScripts.au3`): wait for an element, read it, fill it in and click it
  without writing a script for the page — `_WebView2_WaitForElement`,
  `_WebView2_ElementExists`, `_WebView2_GetElementText`, `_WebView2_GetElementValue`,
  `_WebView2_GetElementAttribute`, `_WebView2_GetElementProperty`,
  `_WebView2_SetElementValue`, `_WebView2_ClickElement`. Every function takes the array
  from `_WebView2_Create` or a raw `ICoreWebView2` pointer and a CSS selector, and
  reports a failure through `@error`/`@extended`.
- `_WebView2_SetElementValue` sets the value through the element's own setter and fires
  `input` and `change`, the way typing does. It refuses a disabled element, a file input
  and a value the browser did not take as given. The value travels as a JSON string
  literal, so it needs no escaping.
- `Examples/Example_PageInteraction.au3`: runnable demo that fills a registration form
  and reads it back. Run it with `/proof` for a self-verifying run (121 checks on one
  page; exit code 0 only when every check passed).
- `tests/lib/page-interaction-tests.js`, `page-rules-tests.js`, `page-text-tests.js`:
  offline tests that run the page scripts of `WebView2_Dom.au3` against a fake document.
- `tests/au3/*SelfTest.au3` and the `--autoit3` option of `scripts/run_checks.py`:
  self-tests of the UDF internals that need `AutoIt3.exe` but no browser.
- `_WebView2_JsonUnquote($sJson)`: decodes a JSON string literal such as the text result
  of `_WebView2_ExecuteScript()`.
- `_WebView2_AddScriptToExecuteOnDocumentCreated($vWebView2, $sJavaScript [, $iTimeout])`:
  injects JavaScript that runs in **every** document the WebView2 loads, before the
  page's own scripts (`ICoreWebView2::AddScriptToExecuteOnDocumentCreated`). Returns
  the id of the injected script. No helper DLL is needed — the completion handler is
  AutoIt-native, like the navigation and WebMessage handlers.
- `_WebView2_RemoveScriptToExecuteOnDocumentCreated($vWebView2, $sScriptId)`: removes a
  script added with `_WebView2_AddScriptToExecuteOnDocumentCreated`.
- `_WebView2_InjectValuePoller($vWebView2, $aPaths [, $iIntervalMs])`: injects a poller
  that reads values from every document and posts them to AutoIt over the WebMessage
  bridge. This is the shortest way to read values out of a page the application does
  not own — the page needs no cooperation and never calls `postMessage` itself.
  Paths are property paths relative to the page window (`"speed"`, `"telemetry.speed"`);
  a path that is not an identifier path is rejected.
- `Include/WebView2_Script.au3`: new module holding the script-injection API (included
  by `WebView2_Native.au3`).
- `Examples/Example_ScriptInjection.au3`: runnable demo of the value poller. Run it
  with `/proof` for a self-verifying run (exit code 0 when values arrived).
- `tests/lib/script-injection-tests.js`: offline tests that extract the injected
  JavaScript from the UDF, run it against a fake page and check what it posts —
  including that child frames stay silent, that a missing value becomes `null`,
  that a page without the message bridge does not break the poller, and that the
  path pattern rejects injection attempts.
- `docs/assets/scriptinjection-proof.png`: rendered proof of the value poller reading
  `speed` and `dist` out of a page that never calls `postMessage`.

- `_WebView2_SetFocus($vController [, $sReason])`: moves keyboard focus to the
  WebView2 control via `ICoreWebView2Controller::MoveFocus` (reasons:
  `programmatic`, `next`, `previous`). A WebView2 control never receives
  keyboard input until it has focus — required after GUI switches.
- `_WebView2_GetVersion($vWebView2)`: returns the browser version of the
  runtime actually loaded by the environment
  (`ICoreWebView2Environment::get_BrowserVersionString`) for About dialogs and
  diagnostics.
- `Examples/Example_LiveSmoke.au3`: non-interactive installation verification.
  Renders a demo page, proves the JavaScript bridge in both directions, checks
  `_WebView2_SetFocus` (via `document.hasFocus()`), `_WebView2_GetVersion`,
  captures PNG and JPEG and writes a PASS/FAIL report plus screenshots into an
  output directory (`Exit 0` only when every check passed).
- `_WebView2_SetScriptDialogCallback($vWebView2 [, $vCallback = False])`: answers the
  JavaScript dialogs of the instance — `alert`, `confirm`, `prompt` and `beforeunload`.
  `False` (default) dismisses every dialog, as Playwright and Puppeteer do without a
  handler; `True` accepts every dialog; a function name decides per dialog with kind,
  message, address and default text. The first call disables the runtime's own dialogs
  and registers the event once. It must run after `_WebView2_Create` and before the first
  navigation: the runtime reads the setting when it creates a document (measured). A
  dialog is answered within the running call, so a click or a wait no longer hangs.
- `Include/WebView2_Dialog.au3`: new module holding the dialog API (included by
  `WebView2_Native.au3`).
- `Examples/Example_ScriptDialogs.au3`: runnable demo with the three policies on one
  page. `/proof` writes a PASS/FAIL report and `scriptdialogs.png` (51 checks live,
  x64 and x86).
- `_WebView2_SetNewWindowPolicy($vWebView2 [, $vPolicy = "deny"])`: decides what a page's
  request for a new window does - `window.open()` or a link with `target="_blank"`.
  `"deny"` (default) blocks the window, as Playwright and Puppeteer do; `"allow"` lets the
  runtime decide; `"browser"` sends a web address (http or https, no quotes, whitespace or
  control characters) to the system browser instead; a function name decides per request
  with the address and whether a user click asked for it. The event is registered once,
  on a document that is already loaded too. No window is created before the event is
  answered, so nothing opens outside the GUI.
- `Include/WebView2_NewWindow.au3`: new module holding the new window API (included by
  `WebView2_Native.au3`).
- `Examples/Example_NewWindow.au3`: runnable demo with the policies on one page.
  `/proof` writes a PASS/FAIL report and `newwindow.png` (28 checks live, plus two for
  the capture, x64 and x86).
- `tests/au3/NewWindowSelfTest.au3`: self-test of the policy texts, the decision of
  every policy, the callback arguments and the refused inputs, without a browser.
- `tests/au3/DialogSelfTest.au3`: self-test of the decision rules, the argument
  pass-through and the refused inputs, without a browser.
- `docs/assets/scriptdialogs-proof.png`: rendered proof of the three policies.
- `Examples/Example_TwoInstances.au3`: two WebView2 controls in one window and one
  process. The left one acts (navigates, posts a message, opens a dialog), the right one
  shows what the host received — one callback each. `/proof <directory>` writes
  `report.txt` and `twoinstances.png` (82 checks live, x64 and x86); `/nohelper` runs the
  same round without `WebView2Helper.dll` and adds one check (83).
- `$WV2_USE_HELPER_DLL = False` (set before the first `_WebView2_Create()`): keeps the
  UDF from loading `WebView2Helper.dll`, so the AutoIt-native path can be run on a
  machine that has the DLL.
- `Include/WebView2_Events.au3`: the table that remembers which shared event handler is
  registered on which instance (included by `WebView2_Native.au3`).
- `Include/WebView2_CreateHandlers.au3`: the completed handlers of the environment and
  the controller, moved out of `WebView2_Callbacks.au3` without a changed line.
- `Include/WebView2_Notify.au3`: the window on which the handlers of
  `WebView2Helper.dll` report how a creation ended (included by `WebView2_Native.au3`).
- `Include/WebView2_UserDataFolder.au3`: the look at the user data folder that comes
  before a creation starts the runtime (included by `WebView2_Native.au3`).
- `tests/au3/RegistrySelfTest.au3`: self-test of the event table, without a browser.
- `docs/assets/twoinstances-proof.png`: rendered proof of the two-instance round.
- `Examples/includes/TwoInstances_OwnCallbacks.au3`: the two-instance example also runs
  its round with a callback function of its own for each control.
- `$WV2_CREATE_TIMEOUT` (60000): how long `_WebView2_Create()` waits for each of its
  two steps, the environment and the controller. Fifteen seconds were not enough on a
  machine under full load.
- `_WebView2_SetMessageCallback` and `_WebView2_SetNavigationCallback` take the callback
  as a function reference as well as by name. `True`, which no event callback can use,
  is refused with error 1.
- `docs/assets/livesmoke-proof.png`: rendered proof of the live smoke test.
- Six more self-tests without a browser. Fakes stand in for the environment, the
  controller and the WebView2 (`tests/au3/FakeComKit.au3`, `FakeInstanceKit.au3`):
  `ArgumentSelfTest.au3` (the instance argument of 36 public functions),
  `BoundsSelfTest.au3`, `CaptureSelfTest.au3` (the stream of a capture),
  `CreationSelfTest.au3` (the helper protocol and the guards of a creation),
  `InstanceSelfTest.au3` and `MessageQueueSelfTest.au3` (what belongs to one
  instance). Ten self-tests in all; `scripts/run_checks.py` finds each of them.
- `_WebView2_SetNavigationPolicy($vWebView2 [, $vPolicy = "deny"])`: decides whether the
  top-level document may navigate - a link, a form, a script that sets `location.href`.
  `"deny"` (default) cancels every navigation, `"allow"` lets the runtime decide, an
  array of origins keeps an allow-list (scheme and host without case, default port
  ignored; a path is not part of an origin; an entry without `//` is a scheme rule such
  as `"data"` for the addresses `NavigateToString` travels as), a function name decides
  per navigation with the address, whether a click asked for it and whether it is a
  redirect. The event is registered once, on a document that is already loaded too.
- `Include/WebView2_Navigation.au3`: new module holding the navigation API (included by
  `WebView2_Native.au3`).
- `Examples/Example_NavigationPolicy.au3`: runnable demo with the policies on one page.
  `/proof` writes a PASS/FAIL report and `navigation.png` (46 checks live, plus two for
  the capture, x64 and x86).
- `tests/au3/NavigationSelfTest.au3`: self-test of the policy texts, the decision of
  every policy, the origin and scheme rules, the callback arguments and the refused
  inputs, without a browser.
- `docs/assets/navigationproof.png`: rendered proof of the allowed page and the eight
  policy rows.

- `_WebView2_SetFrameNavigationPolicy($vWebView2, $vPolicy = "deny")`: decides what the
  navigation of a frame does — an iframe navigates its own rectangle and never reaches
  `_WebView2_SetNavigationPolicy()`. The same four policies as for the top-level
  document: `"deny"` (default), `"allow"`, an allow-list of origins and a function that
  decides per navigation (`YourFunc($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)`).
  The events are registered by the first call, once per instance; a script that never
  calls the function keeps the behavior of the runtime. The policy of the frames and the
  policy of the top-level document are two values.
- The callback gets the name of the frame as its fourth argument. The name is page
  content: it is read from the frame at every navigation, goes to the callback and
  nowhere else. A function with three parameters stays valid - it is called without the
  name, and the instance writes one console line that says so.
- The decision is made in two layers. The event of the instance
  (`ICoreWebView2::add_FrameNavigationStarting`) comes for every frame but hands over
  no frame: it never calls the callback and reads no name. Every frame created after the
  call gets an event of its own (`ICoreWebView2_4::add_FrameCreated`,
  `ICoreWebView2Frame2::add_NavigationStarting`, frames nested in a frame through
  `ICoreWebView2Frame7::add_FrameCreated`), and that event decides alone. A frame without
  an event of its own — created before the call, or on a runtime from before
  `ICoreWebView2Frame2` (1.0.1108.44) — is decided by the first layer: `"deny"`,
  `"allow"` and an allow-list decide it, a function cannot, so the frame is canceled and
  the instance writes one console line. Call the function before the first navigation.
- A runtime without `ICoreWebView2_4` (before 1.0.902.49) gets nothing registered: the
  function answers `@error = 2` and `@extended = 2`.
- `Include/WebView2_FrameNavigation.au3` holds the policy, `Include/WebView2_Frames.au3`
  the events, the interfaces and the table of the instances (both included by
  `WebView2_Native.au3`). The table has one row per instance and no pointer to a frame;
  `_WebView2_Close()` forgets the row.
- `Examples/Example_FrameNavigation.au3`: runnable demo with the policies on a page with
  frames. `/proof` writes a PASS/FAIL report and `framenavigation.png` (25 checks live,
  plus two for the capture, x64 and x86). `/soak` creates and removes 300 frames and
  runs 50 cycles of creating and closing a control, three times without the policy and
  three times with it.
- `tests/au3/FrameNavigationSelfTest.au3`: self-test without a browser (50 checks) of
  the decision of every policy, the two layers, the name of the frame, the two console
  lines and the refused inputs; `tests/au3/FakeFrameKit.au3` holds its fake frames.
- `docs/assets/framenavigation-proof.png`: rendered proof of the frame policy page.
- `Include/WebView2_ScriptQueue.au3`: new module that gives every `ExecuteScript` call a
  completion handler and a request of its own. The handler object carries the number of
  its request, so an answer can only reach the call that started it. A waiting call
  reads its row by that number and never by a place in the queue, and `_WebView2_Close()`
  forgets the rows of the instance.
- `_WebView2_ScriptQueuePending()`: how many script calls of the process have not
  answered yet. A call that ran into its timeout counts until its late answer arrives;
  the function reports no error.
- `Examples/Example_ScriptQueue.au3`: runnable demo of the queue. `/proof` writes a
  PASS/FAIL report and `scriptqueue.png` (26 checks live, plus two for the capture, x64
  and x86); `/soak` places 12 000 asynchronous calls in 24 blocks. The checks are in
  `Examples/includes/ScriptQueue_Proof.au3` and `Examples/includes/ScriptQueue_Soak.au3`.
- `tests/au3/ScriptQueueSelfTest.au3`: self-test of the requests, the answers, the late
  answer of a script that timed out, the callback of an asynchronous call, the count of
  `_WebView2_ScriptQueuePending()` and the refused callbacks, without a browser
  (43 checks).
- `docs/assets/scriptqueue-proof.png`: rendered proof of the queue page.
- `Include/WebView2_Reentrancy.au3`: the counter behind the refusal below. Every handler
  of the UDF that calls user code goes through it, so the UDF knows when a script call
  comes from inside a callback.
- `tests/au3/ReentrancySelfTest.au3`: self-test without a browser (44 checks) of the
  refusal in every callback that calls user code, of nested callbacks, and of the
  arguments and the `@error`/`@extended` a callback gets and answers.
- `Examples/Example_CreationMessage.au3`: a second process posts the two window messages
  of a creation to the script, with a pointer and a result code of its own, while a
  refused and a real creation run. Both have to end with the result of the runtime
  (11 checks, x64 and x86; `/nohelper`, and `/variant N` for one of the four kinds of
  message). The second process is `Examples/includes/CreationMessage_Forger.au3`.
- `scripts/check_udf_rules.py`: static rule that no code in `Include/` reads `wParam` or
  `lParam` of a window message; `scripts/run_checks.py` runs it, and so does the
  `Public Hygiene Gate` workflow of GitHub Actions (`.github/workflows/hygiene.yml`).
- `scripts/check_udf_rules.py` has a second rule: no function of the UDF that opens a DLL
  names the system folder or the profile of the user (`@SystemDir`, `@WindowsDir`,
  `@LocalAppDataDir`). Before the change below the rule counts seven lines.
- `scripts/check_protocol.py` refuses a vtable access at a computed place: a vtable
  in `Include/` that is created as `"ptr[" & $n & "]"` or read as
  `DllStructGetData($tMethods, 1, $i)` is a finding. Before, the check knew digits
  only. Ten mutants prove the rule: eight are refused, a comment and a struct that is
  no vtable pass.
- `tests/au3/HelperProtocolSelfTest.au3` (new, 38 checks): what the wait of a creation
  reads from the handler of the helper DLL — the result whatever a message says, an
  answer of another handler that is not taken for the one in use, and what is put away
  before the runtime is asked for a controller. These tests moved out of
  `CreationSelfTest.au3`, which had grown from 42 to 73 checks with them. It now runs
  43: the guards of a creation, a window message that is no answer, a helper DLL without
  the export, and eight times which file the two searches load.
- `Include/WebView2_WebMessage.au3`: the `WebMessageReceived` event of the UDF — the
  queue and the callback of each instance, and the source of a message — in a file of
  its own. `WebView2_Events.au3` keeps the navigation event.
- `tests/au3/WebMessageSelfTest.au3`: self-test without a browser (27 checks) of a
  callback with two parameters, by name and by reference, the order of the two
  arguments, a callback with one parameter, event arguments without a source, a
  callback of three parameters, and that every message is queued as before.
- `Example_WebMessage.au3 /proof`: the example runs without a person and reports how
  many messages the callback and the poll delivered, whether every message names the
  source of the page, and what a post from a frame reaches (four checks on Runtime 158,
  x64 and x86). The frames page is `Examples/includes/WebMessage_Proof.au3`.

### Changed

- `WebView2Helper.dll` in `bin/` was rebuilt for x86 and x64 with the export
  `WV2Helper_GetHandlerResult`. **Update the DLLs together with the `Include` folder:**
  the UDF does not use a helper DLL of an earlier version any more. The console says
  `is older than this UDF, the handlers of AutoIt take over`, and the script runs without
  the DLL. The waits of a creation moved from `WebView2_Callbacks.au3` to
  `WebView2_Notify.au3`.
- **Breaking:** the UDF no longer looks for `WebView2Loader.dll` and `WebView2Helper.dll`
  in the system directory, in `System32` and `SysWOW64`, or in the profile of the user
  (`%LOCALAPPDATA%\WebView2UDF`, `%LOCALAPPDATA%\Microsoft\WebView2\Loader`). Every
  program of the same user can put a DLL there, so every application that uses the UDF
  would load it. The search knows the folder of the script, a `bin` folder next to it or
  up to three levels above it, and an `Include` folder next to it or one level above,
  and nothing else. An installation that kept the DLLs in one of the old places moves
  them into a folder of the script, or names the files before the first
  `_WebView2_Create()`: `_WebView2_GetLoaderDll($sPath)` takes the path of the loader,
  `_WV2CB_LoadHelperDll($sPath)` the path of the helper.
- A relative path in `$sPath` of `_WebView2_GetLoaderDll()` and `_WV2CB_LoadHelperDll()`
  counts from the folder of the script, never from the working directory. Before this
  change the path stood before the fixed places of the list and followed the search
  order of Windows, which includes the working directory. Measured before the fix on x64
  and x86: a DLL that only a relative path from the working directory reached was
  loaded. The console says now when a path that was given is not there, and the line
  `not found` names the places the UDF looked in.
- The callback of `_WebView2_SetMessageCallback()` gets a second argument, the source
  of the message: `Func _OnWebMessage($sMessage, $sSource)`. The source is the address
  of the top-level document that raised the event; a page set with
  `_WebView2_NavigateToString()` reports `about:blank`. It names the document the
  control shows, not the script that ran. A callback with one parameter runs as before,
  and `_WebView2_PollWebMessage()` returns the message alone, as before. Measured on
  Runtime 158: a frame that posts with its own `window.chrome.webview` does not reach
  the callback; a frame of the page's own origin can post through
  `parent.chrome.webview`, and its message names the page as its source.
- The documentation names the default user data folder as it is:
  `@AppDataDir & "\WebView2UDF"`, a folder in the roaming part of the profile that every
  program of the same user shares (the wiki said `@LocalAppDataDir`). `SECURITY.md` says
  what the folder shares and names an own folder under `@LocalAppDataDir` for
  confidential state.
- The error table of `_WebView2_Create()`, the README and the troubleshooting page name
  `@error = 4` with `@extended = 0x800700AA`: the browser process of the user data folder
  from an earlier host is still alive and refuses new creations; after a crash this can
  last up to a minute (measured on Runtime 158: nine starts were refused, the one at
  55 s was free). The call answers at once; wait and create again.

### Fixed

- The window procedure of a creation took the pointer out of the two window messages of
  the helper DLL, and any process of the same user can post them: a forged message made
  the next creation take its pointer for the environment or the controller (measured
  before the fix: under the four kinds of forged message both creations ended with
  `@error = 3` and the pointer `0x1234` of the forger). The message only wakes the
  waiting call now. The result code, the environment or the controller and its
  `CoreWebView2` are read from the handler the helper DLL made for that creation, so a
  late answer of an earlier creation is not taken for it either. A refusal of the runtime
  ends the creation at once with its HRESULT, under that fire as well.

- `_WebView2_ExecuteScript()` returned the late answer of a script that timed out as the
  result of the next call, because every call shared one completion handler and one
  result flag. Every call has its own handler object and its own request now: the late
  answer ends in the request of the call that gave up and is dropped. A completion that
  reports a failure ends the call with `@error = 4` and the HRESULT in `@extended`
  (a timeout keeps `@extended = 0`).
- A waiting script call from inside a callback of the UDF could only run into its
  timeout, because its answer arrives after the callback has returned: the call ended
  with `@error = 4` and `@extended = 0` (measured: 1002 to 1007 ms for a limit of
  1000 ms, in the script callback and in the message callback). Every callback of the
  UDF that calls user code refuses it at once now: `@error = 4`, `@extended = 0x80010001`
  (`RPC_E_CALL_REJECTED`), one console line per process. The same holds for the page
  interaction functions of `WebView2_Dom.au3`. A callback takes what it needs from its
  arguments, or it starts an asynchronous call - `_WebView2_ExecuteScriptAsync()` is not
  refused.
- `_WebView2_ExecuteScriptAsync()` never called its `$fCallback` and documented the
  parameter as unused. The callback is called with the answer now
  (`YourFunc($sResult, $bSuccess)`), on the UI thread inside the completion handler.
  A `$fCallback` that is neither 0 nor a function is refused with `@error = 4`.
- The wait of a script polled `WV2Helper_GetScriptResult` of the helper DLL, although the
  UDF always answers with its own handler — a result the helper kept from an earlier
  build would have been taken for an answer. The poll is gone.
- The script handler of `WebView2_Callbacks.au3` and the handler of
  `AddScriptToExecuteOnDocumentCreated` in `WebView2_Script.au3` shared the same four
  `DllCallback` handles; the queue of `WebView2_ScriptQueue.au3` registers its own.

- `_WebView2_JsonEscape()` now escapes every control character U+0000 to U+001F. A NUL
  was passed through and ended the script, because it travels as a wide string.
- `_WV2COM_PtrToWStr()` cut every string at 65 536 characters, so a long page text or
  script result arrived truncated. The limit is now 16 777 216 characters.
- Wiki examples in `JavaScript-Communication.md` and `Examples.md` searched the raw
  script result for a JSON fragment and could never match. They decode the result with
  `_WebView2_JsonUnquote()` first.
- README extension snippets: `_WV2React_CreateComponent` example used swapped
  arguments (id/type) and the `_WV2Anim_Animate` example passed a string
  instead of a properties array plus a non-existent easing constant — both
  snippets are now copy-paste-correct (found through a context-blind buyer
  review of the README).
- README/INSTALL/wiki FAQ listed Windows 7/8.1 as supported although Microsoft
  has ended WebView2 Runtime support for them; the docs now say so explicitly.
- `tests/run-tests.js` counted a group that failed twice, so one failing group read as
  two. `scripts/check_protocol.py` read the message ids of the helper only as
  `WM_USER + n` and reported all five as different once the DLL posted on `WM_APP`; it
  compares the values now.
- `Example_LiveSmoke.au3` accessed the WebView2 array via subscript in a
  failure path where creation had returned a scalar 0.
- A second call of `_WebView2_SetNavigationCallback`, `_WebView2_SetMessageCallback` or
  `_WebView2_SetScriptDialogCallback` for the same instance registered the shared event
  again, so one navigation, message or dialog was reported twice or three times and
  `_WebView2_PollWebMessage` returned one message more than once. The event is now
  registered once per instance, and `_WebView2_Close()` forgets the instance.
- `_WebView2_Create()` cleared the message queue and the flags of the instances that
  existed already, so a message that waited was lost. It now resets only the creation
  that starts.
- Without `WebView2Helper.dll`, `_WebView2_Create()` failed on x64: the AutoIt completed
  handlers did not keep the environment and the controller, and the runtime released the
  environment when the callback returned. The handlers now hold a reference of their own;
  `Example_TwoInstances.au3 /nohelper /proof` passes on x64 and x86 (83 checks each).
- Navigation completion, the navigation and message callbacks and the message queue
  were kept once per process. With two controls a wait ended on the navigation of the
  other one, `_WebView2_PollWebMessage()` could return the message of the other page,
  and a new control was not called back at all: `Example_TwoInstances.au3 /proof`
  failed three checks on both interpreters. They belong to the instance now
  (`Include/WebView2_Events.au3`), the script dialog event too. The dialog policy of
  `_WebView2_SetScriptDialogCallback()` stays shared on purpose: the last call wins.
- Every public function refused a missing instance with error 1, but an array that was
  too short or had two dimensions ended in a fatal AutoIt error in most of them. The
  instance argument is now read through one helper (`__WV2_ArrayElement`), and a
  damaged array is refused like a missing one.
- `_WebView2_Create()` gave up after 15 seconds per step. On a machine under full load
  the runtime needs up to 21 seconds for one, so two of six attempts failed (measured
  with 16 busy loops on the x64 interpreter). Each step now waits 60 seconds
  (`$WV2_CREATE_TIMEOUT`); the same series passes six of six.
- `_WebView2_Create()` reported an environment or controller that the runtime refused
  (a user data folder that cannot be used, for example) as a timeout after the whole
  wait. It answers error 3 or 4 at once now, with the HRESULT of the runtime in
  `@extended`; `@extended = 2` still means a timeout.
- The shipped `WebView2Helper.dll` reported the result of a creation on `WM_USER+100`
  while the UDF reads `WM_APP+100`. A creation still worked through the polling of the
  UDF, a refused one ended as a timeout. The DLL posts on `WM_APP+100` (built again for
  x64 and x86) and guards its state with a critical section. `scripts/check_protocol.py`
  fails as long as a DLL in `bin/` does not carry the message IDs of the source, which
  is what shipped here.
- With that DLL a refused creation still ended as a timeout at times, once in the live
  runs of this version: AutoIt delivers window messages itself, in `Sleep()` and between
  its own statements, so the report to the window of the script was gone before the
  wait of the UDF read it. The handlers of the DLL report on a window of the UDF now,
  whose window procedure keeps the result whoever delivers the message. A success never
  depended on the message. `tests/au3/CreationSelfTest.au3` fails five checks without
  the window and passes with it, on x64 and x86.
- A user data folder that is a file or lies below one is refused with error 7 before the
  runtime is started (`Include/WebView2_UserDataFolder.au3`). The runtime took the
  environment for such a folder, started a browser process for it and refused the
  controller; the refusal reached the UDF in most runs after about 0.4 seconds, but in
  three live runs of this version that process never answered: the creation ended with
  error 4 and `@extended = 2` after the timeout and the process stayed. Every other
  folder goes to the runtime as before. `Examples/Example_LiveSmoke.au3` checks the
  folder below a file and a creation the runtime refuses, for a parent window that is no
  window.
- What the UDF kept for a controller was not cleared before it asked the runtime for
  one: the late answer of an earlier creation, delivered while the environment of the
  next was created, was taken for the new controller. It is cleared before the call now
  (`_WV2CB_FenceControllerState()` in `Include/WebView2_CreateHandlers.au3`);
  `tests/au3/CreationSelfTest.au3` fails two checks with an empty fence and one without
  the call, on x64 and x86. Two gaps stay: what the helper DLL keeps itself for such an
  answer is not put away with it, and an answer that arrives during the wait of the next
  creation is still not told apart.
- `_WebView2_Create()` called a second time from inside a WebView2 callback while the
  first creation was waiting was handed the pointers of the first. It answers error 6
  now; create instances one after the other.
- `_WebView2_CapturePreview()` released the captured stream twice — the
  `ObjCreateInterface` wrapper released the reference it took over, and the function
  released it again — and crashed the x86 interpreter. The stream is released once,
  through its vtable.
- `_WebView2_WaitForNavigation`, `_WebView2_PollWebMessage` and `_WebView2_SetBounds`
  returned their result on a failure path without `SetError`, so the caller read
  `@error = 0`. `_WebView2Runtime_CheckAndPromptInstall()` reported a failed download
  as 1 and a failed installation as 2 — the numbers of
  `_WebView2Runtime_DownloadAndInstall()` — where its header promises 2 and 3. All four
  report the documented error now.
- `Example_ScriptInjection.au3 /proof` ended from inside its timer function and never
  looked at the page: it captures its own picture now (`scriptinjection.png` into the
  output directory) and fails when no picture was written. The injection and the
  WebMessage example no longer show a message box in a `/proof` run, which nobody
  could have clicked away.

### Added

- `_WebView2_WaitForNavigation($vWebView2 [, $iTimeout])`: wait synchronously
  until the current navigation completes. Returns the navigation success flag;
  pumps messages so COM events fire on the UI thread.
- `_WebView2_NavigateAndWait($vWebView2, $sUrl [, $iTimeout])`: navigate to a
  URL and block until the navigation completed (forwards @error/@extended from
  both steps).
- AutoIt-native `ICoreWebView2NavigationCompletedEventHandler` registered via
  `add_NavigationCompleted` (direct vtable call, index 15) — navigation
  completion detection now works without the helper DLL.
- `docs/wiki/Troubleshooting.md`: entry for controller creation failing with
  HRESULT 0x802A000C when the helper DLL is missing.
- `_WebView2_PollWebMessage($vWebView2)`: return the next message posted from
  JavaScript via `window.chrome.webview.postMessage` (pull mode of the
  WebMessage bridge). Pumps Windows messages so the COM event fires; incoming
  messages are buffered in a 64-entry FIFO queue (oldest dropped when full).
- `Examples/Example_WebMessage.au3`: streaming demo (telemetry JSON every
  100 ms) covering both receive modes; run with `/proof` for a self-verifying
  run (exit code 0 when callback and poll paths both delivered messages).

### Fixed

- `_WebView2_SetNavigationCallback` now actually works: it previously passed
  the AutoIt function name as an HWND to the helper DLL (could never succeed);
  it now registers the AutoIt-native navigation event handler and returns
  False with @error only on real registration failures.
- The navigation-completed handler invokes the user callback reliably: the
  previous-style numeric guard (`<> 0`) silently skipped string callback
  names because AutoIt coerces non-numeric strings to 0 in numeric
  comparisons (found and fixed through a live navigation test).
- Navigation completion flags are reset in `_WebView2_Navigate` /
  `_WebView2_NavigateToString` (the operation initiators), so
  `_WebView2_WaitForNavigation` can no longer miss an event that fired
  between the navigation call and the wait.
- `_WebView2_SetMessageCallback` now actually works: it previously passed the
  AutoIt function name as an HWND to the helper DLL (could never succeed); it
  now registers the AutoIt-native `ICoreWebView2WebMessageReceivedEventHandler`
  via `add_WebMessageReceived` (direct vtable call, index 34) — the
  JavaScript→AutoIt message bridge no longer requires WebView2Helper.dll.

### Changed

- `_WebView2_ExecuteScript()` and `_WebView2_ExecuteScriptAsync()` moved to
  `Include/WebView2_Execute.au3`; `_WebView2_JsonEscape()` and `_WebView2_JsonQuote()`
  moved to `Include/WebView2_Json.au3`. `WebView2_Native.au3` includes both files, so
  existing scripts are unaffected. `_WebView2_ExecuteScript()` accepts the array from
  `_WebView2_Create` as well as a raw pointer, and the script path no longer prints
  results and handler addresses to the console.
- `Examples/Example_CapturePreview.au3` now waits for the demo page to finish
  loading before reporting "rendered", closing the race where a fast click on
  "Capture PNG" captured the previous/blank page.
- The proof pictures in `docs/assets/` show the count line of their run, and the
  captions below them say what was measured. `Example_LiveSmoke.au3` ends `report.txt`
  with a `RESULT:` line.
