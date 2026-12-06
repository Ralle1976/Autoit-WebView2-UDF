# Contributing to Autoit-WebView2-UDF

Contributions are welcome when kept focused, verifiable, and clean.

## Workflow

1. **One issue = one small PR:** Open or reference an existing issue before starting larger changes, and keep each pull request focused on a single topic.
2. **Fork and branch:** Create a topic branch from the default branch.
3. **Sign off commits (DCO):** Every commit must include a Developer Certificate of Origin sign-off:
   ```bash
   git commit -s -m "fix: concise description"
   ```
4. **Verify before opening a PR:**
   - Include reproduction steps or test verification for bug fixes and new behavior.
   - Follow the existing code style and formatting in the touched files.
   - Run the repository hygiene and protocol checks before opening a PR:
     ```bash
     python scripts/run_checks.py
     node tests/run-tests.js
     ```
   - `check_protocol.py` compares the vtable indices, window message IDs, and `DllCall` signatures of `src/WebView2Helper.c` and the UDF against `WebView2.h` in `bin/webview2.nupkg`. If you modify `src/WebView2Helper.c`, rebuild the DLLs in `bin/` (`src\build_helper.bat`) and commit them together with the source change.

## Review Gate

All pull requests require maintainer review (`@Ralle1976`) and a passing CI hygiene check before merge.
