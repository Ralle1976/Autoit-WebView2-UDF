# Release Checklist (for Tango)

Compact go/no-go list for the next release. Verified on branch
`fleet/job-mxc3r4ud-0aca3f` (2026-12-06, based on `main @ e658bfa`). No
automated deploy exists for this repository — publishing happens only after
Tango's explicit go.

## Automated gates (all green, verified locally)

| Gate | Command | Result |
|------|---------|--------|
| Hygiene (secrets/paths/AI artifacts) | `python scripts/run_checks.py` | PASSED — 0 findings across 164 files |
| Protocol check vs WebView2 SDK 1.0.3650.58 | `python scripts/run_checks.py` | PASSED — 31 UDF vtable accesses verified |
| JS syntax | `node --check` (via run_checks.py) | PASSED — 70 files |
| AutoIt syntax (Au3Check 3.3.18.0 and 3.3.16.1) | via run_checks.py | PASSED — 26 files each |
| JS bridge tests | `node tests/run-tests.js` | 16 passed, 0 failed (13 bridge + 3 CSP) |
| Script injection tests | via run-tests.js | 11 passed, 0 failed |
| AutoIt static analysis | via run-tests.js | 0 errors, 0 warnings |
| Docs/UDF surface alignment | via run-tests.js | 38 functions ↔ 38 README rows ↔ 38 wiki sections |

## Live proof (interactive machine with WebView2 Runtime required)

Verified 2026-12-06 via the committed, non-interactive
`Examples/Example_LiveSmoke.au3` (13/13 checks, exit 0):

- Full environment chain: runtime check, loader DLL, environment + controller
  creation (helper DLL path), navigation, `about:blank` source.
- JavaScript bridge in both directions: `2+3 -> 5` (AutoIt→JS) and
  `postMessage('smoke-ping')` received via `_WebView2_PollWebMessage` (JS→AutoIt).
- New API live proof: `_WebView2_SetFocus` (`document.hasFocus()` = `true`)
  and `_WebView2_GetVersion` (`158.0.4370.61`).
- `_WebView2_CapturePreview` wrote valid PNG (22 914 bytes, `89504E47` magic)
  and JPEG (28 598 bytes, `FFD8FFE0` magic); rendered content visually checked
  (banner, version table, timestamp visible — `docs/assets/livesmoke-proof.png`).

### Script injection (new in this wave)

Verified 2026-12-06 via the committed, non-interactive
`Examples/Example_ScriptInjection.au3` (`/proof` switch, exit 0):

- `_WebView2_AddScriptToExecuteOnDocumentCreated` returned a script id
  (`2`) — the completion handler fired without the helper DLL.
- The injected poller read `speed` and `dist` out of a page that **never**
  calls `window.chrome.webview.postMessage` — 101 messages in 10 s, values
  tracked live (`{"speed":69,"dist":145.08}`).
- `_WebView2_RemoveScriptToExecuteOnDocumentCreated` returned `True` and
  removed the injected script.
- Rendered proof visually checked (`docs/assets/scriptinjection-proof.png`).

To re-run: `AutoIt3_x64.exe Examples\Example_ScriptInjection.au3 /proof` —
requires `WebView2Loader.dll` **and** `WebView2Helper.dll` reachable
(`bin\extract_dll.bat` extracts both).

## Known limitations (documented, non-blocking)

- Without `WebView2Helper.dll`, `_WebView2_Create` can fail with
  HRESULT 0x802A000C (fallback controller path) — documented in
  `docs/wiki/Troubleshooting.md`; the repo ships all DLL variants in `bin/`.
- Only one navigation wait at a time (shared singleton handler,
  last-registered WebView2 wins) — documented in the API reference.
- The injected script only affects documents created **after** the call —
  inject before navigating.
- A page running in a sandbox or under a restrictive Content-Security-Policy
  can limit what the injected script may do.

## Zero-leak status

- `git diff` scanned manually: no credentials, no absolute local paths,
  no private IPs/hostnames, no AI artifacts (only hits: the legitimate
  COM event `$tToken` variable).
- Hygiene gate (above) additionally scanned all 164 tracked files.

## Before publishing (manual steps)

1. Merge `fleet/job-mxc3r4ud-0aca3f` into `main` (manual merge — this repo
   is public; never auto-push main).
2. Spot-check the GitHub rendering of README.md and the wiki pages.
3. Tag the release and update this file's "Verified" line.

No deploy pipeline is configured for this repository — the only CI workflow
is the `Public Hygiene Gate` (`hygiene.yml`, runs on PRs and main pushes).
Nothing publishes automatically.
