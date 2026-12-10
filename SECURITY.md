# Security Policy

This project embeds a Chromium-based browser (WebView2) in AutoIt applications and bridges
AutoIt <-> JavaScript. That bridge is the primary attack surface, so this document describes
the trust model and the rules the code base follows.

## Supported versions

The `main` branch and the current release are supported. Older snapshots do not receive
security fixes.

## Reporting a vulnerability

Please **do not open a public issue** for a security problem. Report it privately via
GitHub's "Report a vulnerability" (Security advisory) on
https://github.com/Ralle1976/Autoit-WebView2-UDF/security/advisories/new

Include:

- Affected file(s), script(s), or component(s) / function
- Minimal reproduction steps or proof of concept
- Expected impact and any suggested remediation

You will get an acknowledgement as soon as possible; please allow time for a fix before
any public disclosure.

## Trust model

| Data source | Trust level | Handling |
|-------------|-------------|----------|
| AutoIt code and constants shipped in this repository | trusted | may build scripts freely |
| Values passed by the **application developer** into `_WebView2_*` / `WV2React_*` / extension functions | semi-trusted | must be escaped before they reach a script or JSON payload; the page interaction functions quote their selector, name and value themselves |
| Content of a loaded web page (`window.chrome.webview.postMessage`) | **untrusted** | must be validated by the application |
| Text that the page interaction functions read from an element (`_WebView2_GetElementText()`, `_WebView2_GetElementValue()`, ...) | **untrusted** | same as page content: validate it before use |
| Message, address and default text of a script dialog, as passed to a `_WebView2_SetScriptDialogCallback()` callback | **untrusted** | the UDF never writes it to the console; validate it in the callback before use |
| Database metadata and rows (SQLiteManager) | **untrusted** | must be escaped before it reaches HTML/JS |
| Remote HTTP responses used by examples (Nominatim/Photon) | **untrusted** | must be HTML-escaped before rendering |

Anything that crosses the bridge from the page into AutoIt has to be treated like user input:
do not pass it to `Run`, `ShellExecute`, SQL statements or file paths without validation.

## Escaping rules

Partially enforced by `node tests/run-tests.js`: the static analyser rejects a raw
variable interpolated into a single-quoted JS string literal, and the bridge tests
assert that the escape helpers are present. The rules below are still the
authoritative contract - a passing test run is not a proof that a bridge call is safe.

### AutoIt -> JavaScript

Never interpolate a raw value into a script string:

```autoit
; WRONG - quotes/newlines break out of the string literal
Local $sScript = "showMessage('" & $sValue & "')"

; RIGHT
Local $sScript = "showMessage(" & _WebView2_JsonQuote($sValue) & ")"
```

* `_WebView2_JsonQuote($s)` returns a complete double-quoted JS/JSON string literal.
* `_WebView2_JsonEscape($s)` returns the escaped content without quotes, for use inside
  an existing literal or a JSON object.
* The helpers escape `\`, `"`, `\b`, `\t`, `\n`, `\f`, `\r`, every remaining control
  character U+0000 to U+001F (NUL as `\u0000`) and the JavaScript line separators
  U+2028/U+2029.
* `_WebView2_JsonUnquote($sJson)` decodes a JSON string literal, such as the text result
  of `_WebView2_ExecuteScript()`. A malformed literal is rejected with `@error = 1`.
* JSON payloads built by the UDF (`WV2_Chart`, `WV2_Animation`, `WV2React_*`,
  `SQLiteManager`) use these helpers for every dynamic field.

### Values into a page and text out of it

The page interaction functions in `WebView2_Dom.au3` are the safe default for both
directions:

* `_WebView2_SetElementValue()` passes the value to the page as a JSON string literal.
  The value never becomes part of the script code, so quotes, backslashes or markup in a
  value stay data. The application does not need to escape anything.
* What `_WebView2_GetElementText()`, `_WebView2_GetElementValue()`,
  `_WebView2_GetElementAttribute()` and `_WebView2_GetElementProperty()` return is page
  content. Validate it like a `postMessage` payload.
* A click from `_WebView2_ClickElement()` is a scripted click (`isTrusted = false`).
* Only the top-level document is searched: no frames, no shadow DOM. An application that
  has to reach a frame still needs its own script, under the escaping rules above.

Before typing a password or an API key into a form, compare the URL that
`_WebView2_GetSource()` returns with the origin you expect. A redirect can present an
identical form on another origin.

### JavaScript -> HTML

Database metadata (table, column and view names) and query results are attacker-controlled
whenever the user opens a third-party database file. In `SQLiteManager/ui/scripts.js`:

* names are rendered through `document.createElement` + `textContent`, never through
  HTML string concatenation;
* `esc()` escapes `& < > " '` before any string is assigned to `innerHTML`;
* inline event handlers never contain data values (`element.onclick = function`, not
  `onclick="fn('name')"`).

### SQL

Identifiers that come from the UI or from quoted `.db` metadata are wrapped with
`__SQLQuoteIdent()` (double quotes, embedded quotes doubled). Values are still passed
as SQL literals by `SQLiteManager`'s import/dump code.

## Known limitations (accepted)

* The React-style component library (`ReactFramework/Include/js/*`) intentionally accepts
  HTML in `text`, `content` and `icon` properties, because it is a UI toolkit. Data from
  a web page must not be passed into these properties without escaping.
* The extension pages load Chart.js / Anime.js / Mermaid from public CDNs. `WV2_Chart` and
  `WV2_Animation` can inject a strict Content-Security-Policy through an opt-in flag on
  their `_Init` functions; the Mermaid-based `SQLiteManager` page stays without one, and
  the UDF's own `NavigateToString` pages remain open so applications can add their own
  scripts. Applications handling untrusted content should enable the flag or serve their
  own HTML with a CSP.
* `bin/*.dll` and `bin/webview2.nupkg` are prebuilt Microsoft/AutoIt artifacts that ship
  with the UDF. The C source in `src/` is the reference for `WebView2Helper.dll`; rebuild
  it locally if you need a binary that matches the current source.
* `_WebView2_ExecuteScript()` never returns the late answer of an earlier call: every call
  waits for its own request. A script that ran past its timeout keeps running in the page;
  when it finally answers, the answer is dropped. A request that never answers keeps its row
  in the script queue, because the runtime still holds the pointer to its completion handler;
  closing the instance clears the rows the runtime answers during the close.
* A window message never carries a pointer into the UDF. The result of a creation step is
  read from memory the UDF owns; a posted message only wakes the waiting call.
* The UDF loads `WebView2Loader.dll` and `WebView2Helper.dll` from the directory of the
  script and its `bin` and `Include` folders. It does not fall back to the system
  directory or to a folder in the user profile. Keep those folders writable only for
  administrators and the account that installed the application.
* No script call waits inside a callback of the UDF. No answer can arrive while the
  callback runs, so `_WebView2_ExecuteScript()` and the page interaction functions answer
  `@error = 4` with `@extended = 0x80010001` at once, and the process gets one console
  line. A callback takes what it needs from its arguments, or it starts an asynchronous
  call and reads the answer in its own callback.
* The escape helpers produce a JSON/JS string literal. They do not HTML-escape, so a
  value that is placed inside an HTML attribute or an HTML `<script>` block must be
  escaped for that context as well. `_WebView2_ExecuteScript()` runs in the page's
  script context and is therefore not affected.
* `_WebView2_SetScriptDialogCallback()` is an explicit decision by the caller. Accepting
  every dialog also accepts `beforeunload`, so a page may leave without asking; dismissing
  every dialog keeps a page that asks `beforeunload` from navigating. Choose a callback
  when the page matters. A document that already exists keeps the dialogs it was created
  with; the function must run before the first navigation.
* `_WebView2_SetNavigationPolicy()` sees only the top-level document. A frame inside the
  page (`<iframe>`) navigates its own rectangle and never reaches that policy. It reaches
  `_WebView2_SetFrameNavigationPolicy()`, which is a second, separate value: a script that
  sets only the first keeps the frame behavior of the runtime, so a caller that must hold
  frames has to set both. Neither policy is a sandbox: untrusted content that must not
  navigate at all belongs in its own process or must not be loaded. A page-driven `data:`
  navigation never raises `NavigationStarting` - the browser refuses it itself, measured on
  Runtime 158.0.4370.61 - so a `data:` rule in an allow-list only affects addresses the
  host offers with `_WebView2_NavigateToString()`. A frame that a page creates and leaves
  empty navigates to `about:blank`, which a `"deny"` policy cancels as well.
* The callback of the frame policy gets the name of the frame as its fourth argument. The
  name is page content: the page picks it, two frames may carry the same name, and a frame
  without one hands over `""`. Decide by the address; a decision that trusts the name
  alone trusts the page. Call the function before the first navigation: a frame that
  existed before the call has no event that knows it, so a callback policy cancels it and
  the UDF writes one console line per instance. A callback with three parameters is called
  without the name and decides the same way.
* A message that `window.chrome.webview.postMessage()` sends reaches the callback from
  the top-level document alone (measured on Runtime 158.0.4370.61). A frame that posts
  with its own object runs the call without an error, and nothing arrives. A frame of
  the page's own origin can post through the object of the page, `parent.chrome.webview`:
  the message arrives, and its source is the address of the top-level document. The
  callback gets that source as its second argument, `Func($sMessage, $sSource)`. The
  source names the document the control shows, not the script that ran: it cannot tell
  a frame of the page from the page. A callback that acts on a message compares the
  source with the address it expects and validates the message. A page set with
  `_WebView2_NavigateToString()` reports `about:blank`; two different pages set this way
  both reported it, so the source separates such pages from pages that came from the
  network, not one of them from another. A callback with one parameter still runs and
  gets the message alone.
* The default user data folder (`@AppDataDir & "\WebView2UDF"`) is shared by every
  application of the same user profile that uses this UDF: one browser process serves them
  all, and they share cookies, storage and sessions. The folder roams with the profile. Pass
  an own folder under `@LocalAppDataDir` for confidential state.
* After a crash the runtime can refuse the next start for up to a minute (`@error = 4`,
  `@extended = 0x800700AA`). Wait and create again.
