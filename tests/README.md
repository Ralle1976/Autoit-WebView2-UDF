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
* checks that `_WebView2_JsonEscape()`/`_WebView2_JsonQuote()` exist and cover the
  required escape sequences. This is a source-level check - the AutoIt functions are
  not executed, so their runtime behaviour is not covered here.
* checks that `src/WebView2Helper.c` does not free its static COM vtable and uses
  interlocked reference counting. This is a source-level check, the helper is not
  compiled or executed here.

### 4. UDF surface / docs alignment (`lib/udf-surface-tests.js`)

Keeps the documented API surface and the UDF in sync in both directions:

* every function listed in a `#CURRENT#` block of `Include/*.au3` must appear in the
  README API tables and have a section in `docs/wiki/API-Reference.md`
* every function documented in README or wiki must exist as a public `Func` in
  `Include/*.au3` (no invented documentation)
* every `Include/*.au3` file must be listed in the README file structure tree

## Adding tests

Keep tests dependency-free. If a check needs DOM behaviour, extend the shim in
`lib/js-bridge-tests.js` rather than adding jsdom. Every new check must be deterministic
and must not touch the network or the file system outside the repository.
