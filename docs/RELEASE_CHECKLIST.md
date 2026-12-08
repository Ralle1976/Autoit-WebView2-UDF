# Release Checklist (for Tango)

Compact go/no-go list for the next release. Verified on branch
`fleet/job-mxdq855e-bb7271` (2026-12-08, based on `main @ ce92398`). The branch carries
the Wave 3 milestone (page interaction) and the first Wave 4 function (script dialogs).
No automated deploy exists for this repository — publishing happens only after Tango's
explicit go.

## Automated gates (all green, verified locally)

| Gate | Command | Result |
|------|---------|--------|
| Hygiene (secrets/paths/AI artifacts) | `python scripts/run_checks.py` | PASSED — 0 findings across 192 files |
| Protocol check vs WebView2 SDK 1.0.3650.58 | `python scripts/run_checks.py` | PASSED — 40 UDF vtable accesses verified |
| JS syntax | `node --check` (via run_checks.py) | PASSED — 74 files |
| AutoIt syntax (Au3Check 3.3.16.1) | via run_checks.py | PASSED — 43 files |
| AutoIt self-tests (Json, Dom, Dialog) | via run_checks.py --autoit3 | PASSED — 3 files, 41/41 dialog checks |
| JS bridge tests | `node tests/run-tests.js` | 13 passed, 0 failed |
| Script injection tests | via run-tests.js | 11 passed, 0 failed |
| Page interaction tests | via run-tests.js | 17 + 6 + 9 passed, 0 failed |
| Extension CSP tests | via run-tests.js | 3 passed, 0 failed |
| Docs/UDF surface alignment | via run-tests.js | 48 functions ↔ 50 README rows ↔ 48 wiki sections |

## Live proof (interactive machine with WebView2 Runtime required)

Runtime 158.0.4370.61, AutoIt 3.3.16.1, x64 and x86. Every run is non-interactive and
exits 0 only when all of its checks pass.

| Proof | Command | Result |
|-------|---------|--------|
| Installation smoke | `Example_LiveSmoke.au3 <dir>` | RESULT: ALL CHECKS PASSED (x64) |
| Script injection | `Example_ScriptInjection.au3 /proof` | 101 messages from a page that never calls `postMessage` (x64) |
| Web message bridge | `Example_WebMessage.au3 /proof` | callback=116, poll=115 (x64) |
| Page interaction (Wave 3) | `Example_PageInteraction.au3 /proof <dir>` | 121 PASS, exit 0 (x64 and x86) |
| Script dialogs (Wave 4) | `Example_ScriptDialogs.au3 /proof <dir>` | 51 PASS, exit 0 (x64 and x86); `scriptdialogs.png` visually checked |

### Script dialogs (new in this wave)

- `_WebView2_SetScriptDialogCallback()` was installed **before** the first navigation —
  the runtime reads `AreDefaultScriptDialogsEnabled` when it creates a document. Set
  after loading, the page keeps its dialogs and the script runs into its timeout
  (measured).
- Dismiss: `confirm()` returns `false`, `prompt()` returns `null`; a click that opens a
  dialog returns in 12–31 ms instead of blocking.
- Accept: `confirm()` returns `true`, `prompt()` returns its default text `Ada`.
- Per-dialog callback: kind, message, address and default text arrive unchanged,
  including quotes, backslash, line feed and U+2028; a text return becomes the prompt
  result `Grace`; a second install does not fire the callback twice.
- A dialog that opens while `_WebView2_WaitForElement()` pumps messages is answered; the
  wait ends with its normal timeout (3) instead of a blocked page (2/2).
- No page content appears on the console (checked against the proof log).
- Rendered proof visually checked (`docs/assets/scriptdialogs-proof.png`), follows
  `DESIGN.md` (graphite canvas, one accent for the primary action, rows not cards).

## Known limitations (documented, non-blocking)

- Without `WebView2Helper.dll`, `_WebView2_Create` can fail with
  HRESULT 0x802A000C (fallback controller path) — documented in
  `docs/wiki/Troubleshooting.md`; the repo ships all DLL variants in `bin/`.
- Only one navigation wait at a time (shared singleton handler,
  last-registered WebView2 wins) — documented in the API reference.
- The injected script only affects documents created **after** the call —
  inject before navigating.
- A page running in a sandbox or under a restrictive Content-Security-Policy
  can limit what the injected script may do; a sandbox without `allow-modals` ignores
  `alert()`.
- Script dialogs: one policy per process (the last call wins for all instances); the
  function must run before the first navigation; the callback must not call a WebView2
  function; accepting `beforeunload` lets a page leave without asking.
- `_WebView2_ExecuteScript()` still returns a late answer as the result of the next call
  (documented in the function, `SECURITY.md` and the RAHMENPLAN backlog). The page
  interaction functions are safe against it.

## Zero-leak status

- `git diff` scanned: no credentials, no absolute local paths, no private IPs/hostnames,
  no AI artifacts. Runtime console output names local install paths, but no such path is
  written into a tracked file.
- Hygiene gate (above) additionally scanned all 192 tracked files.
- The dialog proof logs no page content; a grep for the demo messages in the proof log
  returns 0 lines.

## Before publishing (manual steps)

1. Merge `fleet/job-mxdq855e-bb7271` into `main` (manual merge — this repo is public;
   never auto-push main).
2. Spot-check the GitHub rendering of README.md and the wiki pages.
3. Tag the release (recommended: v2.1.0) and update this file's "Verified" line.

No deploy pipeline is configured for this repository — the only CI workflow is the
`Public Hygiene Gate` (`hygiene.yml`, runs on PRs and main pushes). Nothing publishes
automatically.
