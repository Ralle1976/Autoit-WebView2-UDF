# WebView2 UDF for AutoIt3

Native Microsoft Edge WebView2 integration for AutoIt3 applications using direct COM interface.

[![WebView2](https://img.shields.io/badge/WebView2-Native%20COM-blue?style=flat-square&logo=microsoft-edge)](https://developer.microsoft.com/microsoft-edge/webview2/)
[![AutoIt](https://img.shields.io/badge/AutoIt-3.3.16+-green?style=flat-square)](https://www.autoitscript.com/)
[![License](https://img.shields.io/badge/License-MIT-yellow?style=flat-square)](LICENSE)

## Overview

This UDF enables embedding modern web content into AutoIt3 GUI applications using the Microsoft Edge WebView2 control (Chromium engine). The implementation uses direct COM interface to WebView2Loader.dll without third-party ActiveX dependencies.

## Features

- **Native COM Implementation**: Direct interface to WebView2 via WebView2Loader.dll
- **Chromium Engine**: Full HTML5, CSS3, ES6+ support
- **Modern Framework Support**: React, Vue, Angular compatible
- **JavaScript Integration**: Polling-based bidirectional communication
- **Script Injection**: Inject JavaScript into every document via `_WebView2_AddScriptToExecuteOnDocumentCreated` — read values from pages that never call `postMessage`
- **Content Capture**: Screenshot of the rendered page via `_WebView2_CapturePreview` (PNG/JPEG)
- **Developer Tools**: Chrome DevTools (F12) for debugging
- **GPU Acceleration**: Hardware-accelerated rendering
- **Multiple Instances**: Support for multiple WebView2 controls
- **No Third-Party Dependencies**: No ActiveX controls required

---

## Extensions

### WV2React Framework (27 UI Components)

A powerful extension providing **29 ready-to-use UI components** with **Dual-Mode Rendering**:

| Render Mode | Description | Overhead |
|-------------|-------------|----------|
| **DOM** (Default) | Vanilla JavaScript with DOM API | 0 KB |
| **React** | React 18 with Virtual DOM | ~130 KB |

**Component Categories:**
- **Basic Input (7)**: Button, Input, Textarea, Checkbox, Radio, Switch, Select
- **Extended (5)**: DatePicker, TimePicker, ColorPicker, Slider, FileUpload
- **Navigation (4)**: Tabs, Breadcrumb, Pagination, Stepper
- **Feedback (5)**: Alert, Progress, Spinner, Toast, Modal
- **Display (8)**: Badge, Avatar, Tag, Divider, StatCard, Accordion, Chart, TreeView

**Quick Example:**
```autoit
#include "ReactFramework\Include\WV2React_Core.au3"

; Initialize with DOM mode (0 KB overhead)
$oWebView = _WV2React_Init($hGUI, 0, 0, 800, 600, "light", "#3B82F6", "dom")

; Or use React mode (Virtual DOM)
$oWebView = _WV2React_Init($hGUI, 0, 0, 800, 600, "light", "#3B82F6", "react")

; Create a button
Local $aOptions[2] = ["text", "Click me!"]
_WV2React_CreateComponent("button", "btn1", $aOptions)
```

See [ReactFramework/README.md](ReactFramework/README.md) for full documentation.

### SQLiteManager (Showcase Application)

Full-featured SQLite database manager demonstrating advanced WebView2 usage with:
- Modern web UI with Tailwind CSS
- ERD visualization
- Query execution and result display
- Table management

See [SQLiteManager/](SQLiteManager/) for details.

### WV2_Chart (Chart.js Integration)

Data visualization with Chart.js:
- Line, Bar, Pie, Doughnut, Radar, Polar Area Charts
- Real-time data updates
- Light/Dark theme support
- Click event callbacks

```autoit
#include "Extensions\WV2_Chart\Include\WV2_Chart.au3"

$aWebView = _WV2Chart_Init($hGUI, 0, 0, 800, 600)
_WV2Chart_Create("chart1", $WV2CHART_TYPE_LINE, $aLabels, $aDatasets)
```

See [Extensions/WV2_Chart/](Extensions/WV2_Chart/) for details.

### WV2_Animation (Anime.js Integration)

Powerful animations with Anime.js:
- Property animations (translate, rotate, scale, opacity)
- Timeline system for sequences
- Stagger effects for multiple elements
- SVG path drawing and morphing
- 30+ easing functions

```autoit
#include "Extensions\WV2_Animation\Include\WV2_Animation.au3"

$aWebView = _WV2Anim_Init($hGUI, 0, 0, 800, 600)

Local $aProps[2] = ["translateX", 250]
_WV2Anim_Animate(".box", $aProps, 1000, $WV2ANIM_EASE_OUTELASTIC)
```

See [Extensions/WV2_Animation/](Extensions/WV2_Animation/) for details.

---

## Requirements

**System:**
- Windows 10/11 recommended (Microsoft has ended WebView2 Runtime support for Windows 7/8)
- AutoIt v3.3.16.1 or higher

**WebView2 Runtime:**
- Usually pre-installed on Windows 10/11
- Download: https://developer.microsoft.com/microsoft-edge/webview2/
- Auto-check via `_WebView2Runtime_CheckAndPromptInstall()`

## Installation

See [INSTALL.md](INSTALL.md) for detailed instructions.

**Quick Steps:**
1. Install WebView2 Runtime (if not present)
2. Copy Include folder to your project
3. Copy the DLLs from `bin/` into that `Include/` folder (a `bin/` folder or the script directory works as well)
4. Test with example scripts

## File Structure

```
WebView2-UDF/
├── Include/                      ; Core UDF files
│   ├── WebView2_Native.au3       ; Native COM implementation
│   ├── WebView2_Runtime.au3      ; Runtime detection/installation
│   ├── WebView2_Callbacks.au3    ; COM callback handlers
│   ├── WebView2_Capture.au3      ; PNG/JPEG capture of rendered content
│   ├── WebView2_Script.au3       ; Script injection into every document
│   └── WebView2_COM.au3          ; COM interface definitions
│
├── src/                          ; C source of the helper DLL
│   ├── WebView2Helper.c          ; COM handler implementation
│   ├── WebView2Helper.def        ; Exported symbols
│   ├── CMakeLists.txt
│   ├── build_helper.bat
│   └── compile_helper.bat
│
├── bin/                          ; All DLLs (central location)
│   ├── WebView2Loader.dll        ; Microsoft loader (default)
│   ├── WebView2Loader_x64.dll    ; Microsoft loader (64-bit)
│   ├── WebView2Loader_x86.dll    ; Microsoft loader (32-bit)
│   ├── WebView2Helper.dll        ; Helper DLL (default)
│   ├── WebView2Helper_x64.dll    ; Helper DLL (64-bit)
│   ├── WebView2Helper_x86.dll    ; Helper DLL (32-bit)
│   ├── extract_dll.bat
│   └── webview2.nupkg
│
├── ReactFramework/               ; WV2React UI Framework
│   ├── Include/
│   │   ├── WV2React_Core.au3     ; Core with Dual-Mode
│   │   ├── WV2React_Grid.au3     ; Data Grid component
│   │   ├── WV2React_Map.au3      ; Leaflet.js maps
│   │   ├── WV2React_UI.au3       ; UI components
│   │   └── js/
│   │       ├── all-components.js
│   │       ├── components/       ; Component implementations
│   │       ├── dom/              ; DOM API components
│   │       └── react/            ; React components
│   └── Examples/
│       ├── ReactFramework_Showcase.au3
│       ├── StandortManager.au3
│       └── showcase.js
│
├── SQLiteManager/                ; SQLite Manager showcase
│   ├── SQLiteManager.au3         ; AutoIt front-end
│   ├── ui/                       ; Web UI (HTML/CSS/JS)
│   ├── HANDBUCH.md
│   └── sqlite3_x64.dll
│
├── Extensions/                   ; Additional Extensions
│   ├── WV2_Chart/                ; Chart.js integration
│   │   ├── Include/WV2_Chart.au3
│   │   └── Examples/
│   └── WV2_Animation/            ; Anime.js integration
│       ├── Include/WV2_Animation.au3
│       └── Examples/
│
├── tests/                        ; Offline test suite (Node.js)
│   ├── run-tests.js              ; Entry point
│   └── lib/
│
├── scripts/                      ; Repository tooling
│   ├── check_public_hygiene.py   ; Zero-leak scan for public releases
│   ├── check_protocol.py         ; VTable/struct/DllCall check against WebView2 SDK
│   ├── run_checks.py             ; Combined hygiene, protocol, JS and Au3Check runner
│   └── webview2_sdk.py           ; WebView2.h parser for SDK nupkg
│
├── docs/                         ; Manual and wiki
│
└── Examples/                     ; Basic examples
    ├── Example_NativeWebView2_Basic.au3
    ├── Example_CapturePreview.au3
    ├── Example_ScriptInjection.au3 ; Read values from a page that never calls postMessage
    ├── Example_WebMessage.au3
    └── Example_RuntimeCheck.au3
```

## Quick Start

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"
#include "Include\WebView2_Runtime.au3"

; Check runtime
If Not _WebView2Runtime_IsInstalled() Then
    _WebView2Runtime_CheckAndPromptInstall()
    Exit
EndIf

; Create GUI
Local $hGUI = GUICreate("WebView2 Browser", 1024, 768)
GUISetState(@SW_SHOW)

; Create WebView2
Local $aWebView = _WebView2_Create($hGUI, 0, 0, 1024, 768)
If @error Then Exit MsgBox(16, "Error", "Failed to create WebView2")

; Navigate
_WebView2_Navigate($aWebView, "https://github.com")

; Event loop
While GUIGetMsg() <> -3
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
```

## Verify Your Installation

Run the non-interactive live smoke test — it renders a demo page with the real
WebView2 Runtime, proves the JavaScript bridge in both directions, checks
`_WebView2_SetFocus` (via `document.hasFocus()`) and `_WebView2_GetVersion`,
and writes `report.txt`, `smoke-render.png` and `smoke-render.jpg` into an
output directory. `Exit 0` only when every check passed:

```bash
AutoIt3_x64.exe Examples\Example_LiveSmoke.au3 C:\my-smoke-output
```

Rendered proof from an actual run (Runtime 158.0.4370.61):

![Live smoke proof](docs/assets/livesmoke-proof.png)

## API Reference

### Runtime Detection (WebView2_Runtime.au3)

| Function | Description |
|----------|-------------|
| `_WebView2Runtime_GetVersion()` | Get installed Runtime version |
| `_WebView2Runtime_IsInstalled()` | Check if Runtime is installed |
| `_WebView2Runtime_CheckAndPromptInstall()` | Check and prompt for installation |
| `_WebView2Runtime_DownloadAndInstall()` | Download and install the Runtime (bootstrapper ~2 MB, online / standalone ~150 MB, offline) |
| `_WebView2Runtime_GetBootstrapperURL()` | Get the Evergreen Bootstrapper download URL |
| `_WebView2Runtime_GetStandaloneURL()` | Get the Evergreen Standalone installer download URL |

### Core Functions (WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_GetLoaderDll()` | Find and load WebView2Loader.dll (x86/x64 aware) |
| `_WebView2_IsRuntimeInstalled()` | Check if the WebView2 Runtime is installed |
| `_WebView2_Create()` | Create WebView2 instance |
| `_WebView2_Navigate()` | Navigate to URL |
| `_WebView2_NavigateToString()` | Load HTML from string |
| `_WebView2_WaitForNavigation()` | Wait synchronously until the navigation completes |
| `_WebView2_NavigateAndWait()` | Navigate to URL and block until loaded |
| `_WebView2_ExecuteScript()` | Execute JavaScript (synchronous) |
| `_WebView2_ExecuteScriptAsync()` | Execute JavaScript (asynchronous) |
| `_WebView2_GetSource()` | Get current URL |
| `_WebView2_GetTitle()` | Get document title |
| `_WebView2_GetVersion()` | Get the browser version of the loaded WebView2 Runtime |
| `_WebView2_GoBack()` | Navigate back |
| `_WebView2_GoForward()` | Navigate forward |
| `_WebView2_Reload()` | Reload page |
| `_WebView2_Stop()` | Stop the current navigation |
| `_WebView2_OpenDevTools()` | Open Chrome DevTools |
| `_WebView2_PostMessage()` | Send a message to JavaScript (`window.chrome.webview.postMessage`) |
| `_WebView2_SetMessageCallback()` | Set AutoIt callback for web messages posted from JavaScript (no helper DLL) |
| `_WebView2_PollWebMessage()` | Return the next message posted from JavaScript (`window.chrome.webview.postMessage`) |
| `_WebView2_SetNavigationCallback()` | Set callback for navigation completed events |
| `_WebView2_SetZoomFactor()` | Set zoom level |
| `_WebView2_GetZoomFactor()` | Get the current zoom level |
| `_WebView2_SetFocus()` | Move the keyboard focus to the WebView2 control (`programmatic`/`next`/`previous`) |
| `_WebView2_SetBounds()` | Set control bounds |
| `_WebView2_Close()` | Close WebView2 instance |
| `_WebView2_JsonEscape()` | Escape text for a JS/JSON string literal |
| `_WebView2_JsonQuote()` | Escape and quote text as a JS/JSON string literal |

### Content Capture (WebView2_Capture.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_CapturePreview()` | Capture the rendered page into a PNG or JPEG image file |

### Script Injection (WebView2_Script.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_AddScriptToExecuteOnDocumentCreated()` | Inject JavaScript that runs in every document, before the page's own scripts |
| `_WebView2_RemoveScriptToExecuteOnDocumentCreated()` | Remove a script added with `_WebView2_AddScriptToExecuteOnDocumentCreated()` |
| `_WebView2_InjectValuePoller()` | Inject a poller that streams values from every document into AutoIt |

## JavaScript-AutoIt Communication

### From AutoIt to JavaScript

```autoit
; Execute JavaScript
_WebView2_ExecuteScript($aWebView, "showMessage('Hello from AutoIt')")

; Pass JSON data
Local $sJSON = '{"name":"Test","value":42}'
_WebView2_ExecuteScript($aWebView, "processData(" & $sJSON & ")")

; Dynamic values: always quote + escape, never interpolate raw text
Local $sUser = 'O''Brien "Admin"'
_WebView2_ExecuteScript($aWebView, "showMessage(" & _WebView2_JsonQuote($sUser) & ")")
```

`_WebView2_JsonQuote()` escapes backslashes, double quotes, control characters and the
JavaScript line separators U+2028/U+2029. Using raw string concatenation instead allows
script injection into the page (see [SECURITY.md](SECURITY.md)).

### From JavaScript to AutoIt

**Option A: WebMessage bridge (recommended):** JavaScript posts a message with
`window.chrome.webview.postMessage(...)`, AutoIt receives it either as a pushed
callback (`_WebView2_SetMessageCallback`) or by draining a queue
(`_WebView2_PollWebMessage`). Both modes are AutoIt-native — no helper DLL required.

```autoit
; JavaScript side: window.chrome.webview.postMessage({type:'save', name:'Max'})

; Push mode: register BEFORE navigating so early messages are not missed
_WebView2_SetMessageCallback($aWebView, "_OnWebMessage")

; Pull mode: drain the queue in the main loop (_WebView2_PollWebMessage pumps
; the message loop so the COM event fires)
Local $sMessage = _WebView2_PollWebMessage($aWebView)
If Not @error Then ConsoleWrite("Got: " & $sMessage & @CRLF)
```

A full streaming demo (telemetry JSON every 100 ms, both receive modes) lives in
[Examples/Example_WebMessage.au3](Examples/Example_WebMessage.au3); the pattern is
described in detail on the [JavaScript Communication](docs/wiki/JavaScript-Communication.md) wiki page.

**Option C: Reading values from a page you do not own:** the bridge above needs the
page to call `postMessage` itself. A third-party page never will, so inject a poller
that reads the values for you:

```autoit
; Inject BEFORE navigating - it only affects documents created afterwards
_WebView2_SetMessageCallback($aWebView, "_OnValues")
Local $aPaths = ["speed", "dist"]
Local $sId = _WebView2_InjectValuePoller($aWebView, $aPaths, 100)
_WebView2_Navigate($aWebView, "https://example.com/dashboard")

Func _OnValues($sJson)
    ConsoleWrite("values: " & $sJson & @CRLF)   ; {"speed":42,"dist":120}
EndFunc
```

The injected script runs in every document before the page's own scripts, so it works
on pages that know nothing about AutoIt. Only the top-level document reports, so a
page with frames does not send duplicates. See
[Examples/Example_ScriptInjection.au3](Examples/Example_ScriptInjection.au3) for a
runnable demo.

![Script injection proof](docs/assets/scriptinjection-proof.png)

*Rendered proof: the values above were read out of this page by the injected poller.
The page itself never calls `window.chrome.webview.postMessage`.*

**Option B: ExecuteScript polling (request/response alternative):**

**JavaScript side:**
```javascript
var pendingAction = null;

function requestFromAutoIt(action, data) {
    pendingAction = JSON.stringify({action: action, data: data});
}

function getPendingAction() {
    var action = pendingAction;
    pendingAction = null;
    return action;
}
```

**AutoIt side:**
```autoit
Func _CheckPendingAction()
    Local $sResult = _WebView2_ExecuteScript($aWebView, "getPendingAction()")
    If $sResult <> "null" And $sResult <> "" Then
        ; Parse or process $sResult
    EndIf
EndFunc
```

## Troubleshooting

| Problem | Solution |
|---------|----------|
| Runtime not installed | Use `_WebView2Runtime_CheckAndPromptInstall()` |
| WebView2Loader.dll not found | Put the DLLs in the script directory or in a `bin/` or `Include/` folder (see [INSTALL.md](INSTALL.md)) |
| Controller creation timeout | Ensure callback handles are global variables |
| JavaScript messages not received | Use the WebMessage bridge: register the callback before navigating and keep polling `_WebView2_PollWebMessage()` (see [Examples/Example_WebMessage.au3](Examples/Example_WebMessage.au3)) |
| Modern website doesn't render | Verify Runtime is installed and up-to-date |

## Quality Checks (offline)

The repository ships a deterministic, fully offline test suite (Node.js, no dependencies):

```bash
python scripts/run_checks.py
node tests/run-tests.js
```

It runs three gates:

1. **Public safety scan** - secrets, tokens, private keys, local user paths and build artefacts.
2. **AutoIt static analysis** - balanced blocks (`Func`/`If`/`While`/`For`/`Select`/`Switch`/`With`/`Do`),
   duplicate functions, resolvable `#include` targets and the script-escaping rules from SECURITY.md
   (SECURITY.md documents how far that enforcement actually reaches).
3. **JavaScript and bridge tests** - syntax check of every shipped `.js` file plus DOM-level
   regression tests that feed hostile database metadata into the SQLiteManager UI.

Add `--skip-git` to skip the git-based artefact checks (e.g. when running from a source archive).
See [tests/README.md](tests/README.md) for details.

## Security

The trust model of the AutoIt <-> JavaScript bridge and hardening guidance are documented in
[SECURITY.md](SECURITY.md). Please report vulnerabilities privately as described there.

## Deployment Checklist

- [ ] Include WebView2_Native.au3, WebView2_Runtime.au3
- [ ] Include WebView2Loader.dll and Helper DLLs (from `bin/`)
- [ ] Include WebView2_Callbacks.au3, WebView2_COM.au3
- [ ] Add Runtime check on application startup
- [ ] Test on target Windows versions
- [ ] Handle missing Runtime gracefully

## Resources

- **Microsoft WebView2**: https://developer.microsoft.com/microsoft-edge/webview2/
- **WebView2 Documentation**: https://learn.microsoft.com/microsoft-edge/webview2/
- **AutoIt Forums**: https://www.autoitscript.com/forum/
- **Wiki**: https://github.com/Ralle1976/Autoit-WebView2-UDF/wiki

## License

MIT License - See LICENSE file for details.
