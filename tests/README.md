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
  `Switch`/`EndSwitch`, `With`/`EndWith`, `Do`/`Until`, `#Region`/`#EndRegion`
  (both `EndIf` and `End If` spellings, single-line `If ... Then ...` handled)
* duplicate `Func` names inside one file
* every `#include "..."` target exists
* `#include-once` in library files
* regression rule: no raw variable may be interpolated into a JS string literal
  (`fn('" & $value & "')`) - use `_WebView2_JsonQuote()` instead

### 3. JavaScript and bridge tests (`lib/js-bridge-tests.js`)

* parses every shipped `.js` file with the Node VM parser
* loads `SQLiteManager/ui/scripts.js` against a minimal DOM shim and feeds it hostile
  table/column names, asserting that
  - `renderSchema()` produces DOM nodes with `textContent` and function handlers,
  - `showTableInfo()`, autocomplete and the JOIN hint never emit markup,
  - `highlightSQL()` escapes both regex metacharacters and HTML,
  - `generateMermaidERD()` sanitizes identifiers,
  - no dynamic inline `onclick`/`innerHTML` interpolation creeps back in
* verifies `_WebView2_JsonEscape()`/`_WebView2_JsonQuote()` cover all required escapes
* verifies `src/WebView2Helper.c` does not free its static COM vtable and uses interlocked
  reference counting

## Adding tests

Keep tests dependency-free. If a check needs DOM behaviour, extend the shim in
`lib/js-bridge-tests.js` rather than adding jsdom. Every new check must be deterministic
and must not touch the network or the file system outside the repository.
