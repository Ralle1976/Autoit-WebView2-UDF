# Changelog

All notable changes to the WebView2 UDF are documented here.

## [Unreleased]

### Added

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

### Fixed

- README extension snippets: `_WV2React_CreateComponent` example used swapped
  arguments (id/type) and the `_WV2Anim_Animate` example passed a string
  instead of a properties array plus a non-existent easing constant — both
  snippets are now copy-paste-correct (found through a context-blind buyer
  review of the README).
- README/INSTALL/wiki FAQ listed Windows 7/8.1 as supported although Microsoft
  has ended WebView2 Runtime support for them; the docs now say so explicitly.
- `Example_LiveSmoke.au3` accessed the WebView2 array via subscript in a
  failure path where creation had returned a scalar 0.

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

- `Examples/Example_CapturePreview.au3` now waits for the demo page to finish
  loading before reporting "rendered", closing the race where a fast click on
  "Capture PNG" captured the previous/blank page.
