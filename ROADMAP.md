# Roadmap

## Current Scope

- Native COM WebView2 integration for AutoIt3 (`Include/WebView2_*.au3`)
- C helper DLL (`src/WebView2Helper.c`) with x86/x64 build scripts
- Optional extensions (`WV2_Chart`, `WV2_Animation`, `WV2React`) and `SQLiteManager` example

## Near-Term Priorities

- Maintain compatibility with current Microsoft Edge WebView2 Runtime releases and AutoIt 3.3.16+
- Keep x86/x64 helper build scripts and callback examples reproducible
- Fix reported COM/event-loop bugs with minimal reproduction scripts

## Maintenance & Quality

- Automated zero-leak repository hygiene checks in CI
- Keep API documentation and examples aligned with `Include/`

## Non-Goals

- Adding ActiveX wrappers or third-party browser engines
- Bundling heavy external runtime dependencies into the core UDF
