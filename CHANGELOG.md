# Changelog

All notable changes to the WebView2 UDF are documented here.

## [Unreleased]

### Added

- `_WebView2_WaitForNavigation($vWebView2 [, $iTimeout])`: wait synchronously
  until the current navigation completes. Returns the navigation success flag;
  pumps messages so COM events fire on the UI thread.
- `_WebView2_NavigateAndWait($vWebView2, $sUrl [, $iTimeout])`: navigate to a
  URL and block until the navigation completed (forwards @error/@extended from
  both steps).
- AutoIt-native `ICoreWebView2NavigationCompletedEventHandler` registered via
  `add_NavigationCompleted` (direct vtable call, index 15) — navigation
  completion detection now works without the helper DLL.
- `docs/wiki/Troubleshooting.md`: entry for controller creation failing with
  HRESULT 0x802A000C when the helper DLL is missing.

### Fixed

- `_WebView2_SetNavigationCallback` now actually works: it previously passed
  the AutoIt function name as an HWND to the helper DLL (could never succeed);
  it now registers the AutoIt-native navigation event handler and returns
  False with @error only on real registration failures.
- The navigation-completed handler invokes the user callback reliably: the
  previous-style numeric guard (`<> 0`) silently skipped string callback
  names because AutoIt coerces non-numeric strings to 0 in numeric
  comparisons (found and fixed through a live navigation test).
- Navigation completion flags are reset in `_WebView2_Navigate` /
  `_WebView2_NavigateToString` (the operation initiators), so
  `_WebView2_WaitForNavigation` can no longer miss an event that fired
  between the navigation call and the wait.

### Changed

- `Examples/Example_CapturePreview.au3` now waits for the demo page to finish
  loading before reporting "rendered", closing the race where a fast click on
  "Capture PNG" captured the previous/blank page.
