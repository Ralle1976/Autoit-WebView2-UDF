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
| Values passed by the **application developer** into `_WebView2_*` / `WV2React_*` / extension functions | semi-trusted | must be escaped before they reach a script or JSON payload |
| Content of a loaded web page (`window.chrome.webview.postMessage`) | **untrusted** | must be validated by the application |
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
* The helpers escape `\`, `"`, `\b`, `\t`, `\n`, `\f`, `\r`, all remaining control
  characters and the JavaScript line separators U+2028/U+2029.
* JSON payloads built by the UDF (`WV2_Chart`, `WV2_Animation`, `WV2React_*`,
  `SQLiteManager`) use these helpers for every dynamic field.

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
* `_WebView2_JsonEscape()` escapes the control characters U+0001 to U+001F. U+0000 is not
  escaped, because AutoIt's string functions do not handle a NUL needle reliably. A value
  that can carry a NUL byte must not be passed into a JSON payload.
* The escape helpers produce a JSON/JS string literal. They do not HTML-escape, so a
  value that is placed inside an HTML attribute or an HTML `<script>` block must be
  escaped for that context as well. `_WebView2_ExecuteScript()` runs in the page's
  script context and is therefore not affected.
