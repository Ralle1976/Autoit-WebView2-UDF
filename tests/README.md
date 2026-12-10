# Offline tests

Deterministic checks that run completely offline. No network, no npm packages, no
AutoIt/WebView2 installation required.

```bash
node tests/run-tests.js            # all checks
node tests/run-tests.js --skip-git # skip git-based artefact checks
```

Requires Node.js 18 or newer.

## What is checked

### 1. Public safety scan (`run-tests.js`)

Scans every tracked text file for:

* private keys, AWS/GitHub/Slack/Google/OpenAI style tokens, IBANs
* hard-coded local user profile paths (Windows user folders, Unix home directories)
* `.env` files
* build artefacts (`.exe`, `.obj`, `.pdb`, `.lib`, `.exp`, `.log`, `.tmp`) plus untracked
  artefacts in the working tree

`example.com` placeholder addresses in the documentation are ignored on purpose.

### 2. AutoIt static analysis (`lib/au3-analyzer.js`)

* balanced `Func`/`EndFunc`, `If`/`EndIf`, `While`/`WEnd`, `For`/`Next`, `Select`/`EndSelect`,
  `Switch`/`EndSwitch`, `With`/`EndWith`, `Do`/`Loop`/`Until`, `#Region`/`#EndRegion`
  (both `EndIf` and `End If` spellings, single-line `If ... Then ...` handled)
* duplicate `Func` names inside one file
* every `#include "..."` target exists (Windows-style `\` paths are normalised, so the
  check also works on case-sensitive CI runners)
* `#include-once` in library files
* regression rule: no raw variable may be interpolated into a single-quoted JS string
  literal (`fn('" & $value & "')`) - use `_WebView2_JsonQuote()` instead. A
  double-quoted literal (`fn(" & $value & ")`) is not matched, because that form
  carries an already escaped JSON literal in this code base.

### 3. JavaScript and bridge tests (`lib/js-bridge-tests.js`)

* parses every shipped `.js` file with the Node VM parser
* loads `SQLiteManager/ui/scripts.js` against a minimal DOM shim and feeds it hostile
  table/column names, asserting that
  - `renderSchema()` produces DOM nodes with `textContent` and function handlers,
  - `showTableInfo()`, autocomplete and the JOIN hint never emit markup,
  - `highlightSQL()` escapes both regex metacharacters and HTML,
  - `generateMermaidERD()` sanitizes identifiers,
  - no dynamic inline `onclick`/`innerHTML` interpolation creeps back in
* checks that `_WebView2_JsonEscape()`/`_WebView2_JsonQuote()` exist in
  `Include/WebView2_Json.au3` and cover the required escape sequences, U+0000
  included. This is a source-level check - the AutoIt functions are not executed;
  their runtime behaviour is covered by the AutoIt self-tests (see below).
* checks that `src/WebView2Helper.c` does not free its static COM vtable and uses
  interlocked reference counting. This is a source-level check, the helper is not
  compiled or executed here.

### 4. Script injection tests (`lib/script-injection-tests.js`)

* takes the poller script that `Include/WebView2_Script.au3` injects and runs it
  against a fake page: it posts the watched values once per document, resolves nested
  and indexed paths, reports a missing value as `null`, stays silent in child frames,
  honours the interval, survives a missing web message bridge, and its path pattern
  rejects injection attempts
* source rules: the path loop stays within the array bounds, the public API exists
  with SDK vtable indices

### 5. Extension CSP tests (`lib/extension-csp-tests.js`)

Static checks of the opt-in Content-Security-Policy of the WV2_Chart / WV2_Animation
pages: the flag defaults to off, the policy locks everything down except inline code
and the one CDN host, and the meta tag precedes the first script tag.

### 6. Page interaction tests (`lib/page-interaction-tests.js`, `lib/page-rules-tests.js`, `lib/page-text-tests.js`)

* `lib/page-script-harness.js` rebuilds the seven page scripts of
  `Include/WebView2_DomScripts.au3` and runs them in a Node VM context against a
  small object model (`document`, `Event`). No browser is involved.
* behaviour: selector and argument reach the page unchanged; a rejected selector gives
  `{s: ...}`, a missing element `false`, a missing value, attribute or property `1`,
  an exception `{e: ...}`; `value` goes through the nearest setter of the prototype
  chain; `input` fires before `change`, both bubble; refusals `4` to `7` leave the
  element alone; a value the browser changes gives `8` without an event; a lone
  surrogate becomes U+FFFD, with and without `String.prototype.toWellFormed`
* text (`lib/page-text-tests.js`): a displayed element gives its `innerText`; an
  element that displays no text but has `textContent` gives that text when
  `checkVisibility()` says it is not displayed (hidden, or inside a collapsed
  section); `checkVisibility()` is asked only for such an element, is not required to
  exist, and its exception comes back as `{e: ...}`
* source rules: every placeholder appears once; every text return goes through `w()`;
  `_WV2DOM_Fill` splits and quotes instead of replacing; no selector or argument is
  concatenated into a script; the answer carries the label and only a labelled answer
  counts; no `Return` line calls an internal function that reports through `@error`

### 7. UDF surface / docs alignment (`lib/udf-surface-tests.js`)

Keeps the documented API surface and the UDF in sync in both directions:

* every function listed in a `#CURRENT#` block of `Include/*.au3` must appear in the
  README API tables and have a section in `docs/wiki/API-Reference.md`
* every function documented in README or wiki must exist as a public `Func` in
  `Include/*.au3` (no invented documentation)
* every `Include/*.au3` file must be listed in the README file structure tree
* no function is defined in two Include files
* in the page interaction modules, every function is either an internal `_WV2` helper
  or listed in `#CURRENT#`

## AutoIt self-tests (optional)

The seventeen `tests/au3/*SelfTest.au3` files execute the AutoIt functions that the
source-level checks above can only read: the JSON quoting, the plumbing of the page
scripts, the dialog rules, the event table, and — with `FakeComKit.au3`,
`FakeFrameKit.au3` and `FakeInstanceKit.au3` standing in for the browser objects — the
instance argument of the public functions, the bounds call, the stream of a capture, the
creation, what belongs to one instance, the message queue of each and the source of a
message. They need an AutoIt installation and no browser:

```bash
python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>
```

Without `--autoit3` the step reports `SKIPPED` and the exit code stays 0. The self-tests
run with the interpreter that is passed; a second call with `AutoIt3_x64.exe` covers x64.

## Adding tests

Keep tests dependency-free. If a check needs DOM behaviour, extend the shim in
`lib/js-bridge-tests.js` rather than adding jsdom; if it needs the page scripts, use
`lib/page-script-harness.js`. Every new check must be deterministic and must not touch
the network or the file system outside the repository.
