# Release Checklist (for Tango)

Compact go/no-go list for the next release. Verified on branch
`fleet/job-mxbwqjnc-728b25` (2026-12-06). No automated deploy exists for this
repository — publishing happens only after Tango's explicit go.

## Automated gates (all green, verified locally)

| Gate | Command | Result |
|------|---------|--------|
| Hygiene (secrets/paths/AI artifacts) | `python scripts/run_checks.py` | PASSED — 0 findings across 154 files |
| Protocol check vs WebView2 SDK 1.0.3650.58 | `python scripts/run_checks.py` | PASSED — 25 UDF vtable accesses verified |
| JS syntax | `node --check` (via run_checks.py) | PASSED — 68 files |
| AutoIt syntax (Au3Check) | via run_checks.py | PASSED — 22 files |
| JS bridge tests | `node tests/run-tests.js` | 13 passed, 0 failed |
| AutoIt static analysis | via run-tests.js | 0 errors, 0 warnings |
| Docs/UDF surface alignment | via run-tests.js | 32 functions ↔ 32 README rows ↔ 32 wiki sections |

## Live proof (interactive machine with WebView2 Runtime required)

Verified 2026-12-06 on a desktop session with the runtime installed
(scratch script, not committed):

- `_WebView2_SetNavigationCallback` registers without error; callback fired
  with `success=True` on every completed navigation.
- `_WebView2_WaitForNavigation` and `_WebView2_NavigateAndWait` returned True
  and the subsequent `_WebView2_CapturePreview` wrote valid PNGs (visual
  content checked, ~24 kB each).

To re-run: any script that creates a WebView2 GUI, calls
`_WebView2_NavigateAndWait`, then `_WebView2_CapturePreview`. Requires
`WebView2Loader.dll` **and** `WebView2Helper.dll` reachable
(`bin\extract_dll.bat` extracts both).

## Known limitations (documented, non-blocking)

- Without `WebView2Helper.dll`, `_WebView2_Create` can fail with
  HRESULT 0x802A000C (fallback controller path) — documented in
  `docs/wiki/Troubleshooting.md`; the repo ships all DLL variants in `bin/`.
- Only one navigation wait at a time (shared singleton handler,
  last-registered WebView2 wins) — documented in the API reference.

## Zero-leak status

- `git diff` scanned manually: no credentials, no absolute local paths,
  no private IPs/hostnames, no AI artifacts (only hits: the legitimate
  COM event `$tToken` variable).
- Hygiene gate (above) additionally scanned all 154 tracked files.

## Before publishing (manual steps)

1. Merge `fleet/job-mxbwqjnc-728b25` into `main` (manual merge — this repo
   is public; never auto-push main).
2. Spot-check the GitHub rendering of README.md and the wiki pages.
3. Tag the release and update this file's "Verified" line.

No deploy pipeline is configured for this repository — the only CI workflow
is the `Public Hygiene Gate` (`hygiene.yml`, runs on PRs and main pushes).
Nothing publishes automatically.
