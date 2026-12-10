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
   - Run the repository checks (public hygiene, WebView2 protocol, rules of the UDF, JavaScript syntax) before opening a PR:
     ```bash
     python scripts/run_checks.py
     node tests/run-tests.js
     ```
     With AutoIt installed in its default location, or pointed to via `--au3check <path>`, the AutoIt syntax of every `.au3` file is checked as well; `--autoit3 <path>` adds the AutoIt self-tests in `tests/au3/`.
   - When you modify `src/WebView2Helper.c`, rebuild the DLLs in `bin/` (`src\build_helper.bat`) and commit them together with the source change. The UDF loads the prebuilt DLLs, so a source-only change never reaches users.

## Checks in detail

- `check_public_hygiene.py` scans for leaked secrets, private addresses, local paths and AI artifacts.
- `check_protocol.py` compares the vtable indices, window message IDs, and `DllCall` signatures of `src/WebView2Helper.c` and the UDF against `WebView2.h` in `bin/webview2.nupkg`. Every vtable access needs a `<method> is at index <n>` comment (UDF) or `<method> is at VTable index <n>` comment (helper) directly above it, and methods that take a struct by value such as `put_Bounds` need an `@AutoItX64` branch.
- `check_udf_rules.py` reads the code of `Include/` and fails on what no test on one machine can see: code that reads `wParam` or `lParam` of a window message. Any process of the user can post the messages of a creation, so `_WV2CB_NotifyProc` only hands both on to `CallWindowProcW`, and a wait asks the handler of the helper DLL instead. The second rule: no function of the UDF that opens a DLL names the system folder or the profile of the user, because every program of the user can put a DLL there. The search knows the folder of the script and its `bin` and `Include` folders.

## Review Gate

All pull requests require maintainer review (`@Ralle1976`) and a passing CI hygiene check before merge.
