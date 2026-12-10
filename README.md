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
- **Page Interaction**: Wait for an element, read its text, value, attribute or property, fill form fields and click — eight functions (`_WebView2_WaitForElement`, `_WebView2_SetElementValue`, `_WebView2_ClickElement`, …) that quote what they pass to the page and report what the page answers
- **New Windows**: Decide what a `window.open()` or `target="_blank"` request does - block it (default, as Playwright and Puppeteer do), let the runtime decide, open a web address in the system browser, or decide per request in an AutoIt function (`_WebView2_SetNewWindowPolicy`)
- **Script Dialogs**: Answer `alert`, `confirm` and `prompt` without a human click — dismiss them (the default, as Playwright and Puppeteer do), accept them, or decide per dialog in an AutoIt function (`_WebView2_SetScriptDialogCallback`)
- **Navigation Policy**: Decide what the top-level document's navigation does - block every navigation (default), let the runtime decide, keep an allow-list of origins, or decide per navigation in an AutoIt function (`_WebView2_SetNavigationPolicy`)
- **Frame Navigation Policy**: The same four policies for the frames of the page - an iframe navigates its own rectangle and never reaches the policy of the top-level document; a callback gets the name of the frame as a fourth argument (`_WebView2_SetFrameNavigationPolicy`)
- **Content Capture**: Screenshot of the rendered page via `_WebView2_CapturePreview` (PNG/JPEG)
- **Developer Tools**: Chrome DevTools (F12) for debugging
- **GPU Acceleration**: Hardware-accelerated rendering
- **Multiple Instances**: Two or more WebView2 controls in one window and one process, with every navigation, message and dialog reaching AutoIt exactly once ([Example_TwoInstances.au3](Examples/Example_TwoInstances.au3), 82 checks with `/proof`)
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
├── Include/                       ; Core UDF files; including WebView2_Native.au3 includes all of them
│   ├── WebView2_Native.au3          ; Native COM implementation
│   ├── WebView2_Runtime.au3         ; Runtime detection/installation
│   ├── WebView2_Callbacks.au3       ; COM callback handlers
│   ├── WebView2_Events.au3          ; Registers the shared navigation event once per instance
│   ├── WebView2_WebMessage.au3      ; The message event: the queue and the callback of each instance, and the source of a message
│   ├── WebView2_CreateHandlers.au3  ; Completed handlers for creating the environment and controller
│   ├── WebView2_Notify.au3          ; The window of the helper DLL, and the waits for the end of a creation
│   ├── WebView2_UserDataFolder.au3  ; The look at the user data folder before a creation starts the runtime
│   ├── WebView2_COM.au3             ; COM interface definitions
│   ├── WebView2_Execute.au3         ; Script execution
│   ├── WebView2_ScriptQueue.au3     ; One completion handler per script call and the queue of their answers
│   ├── WebView2_Json.au3            ; JSON string literals for script arguments and results
│   ├── WebView2_Dom.au3             ; Page interaction: wait for, read, fill and click elements
│   ├── WebView2_DomScripts.au3      ; The script templates WebView2_Dom.au3 sends to the page
│   ├── WebView2_Dialog.au3          ; Answer JavaScript dialogs (alert, confirm, prompt)
│   ├── WebView2_NewWindow.au3       ; Decide what a page's window.open() request does
│   ├── WebView2_Navigation.au3      ; Decide what the top-level document's navigation does
│   ├── WebView2_FrameNavigation.au3 ; Decide what the navigation of a frame does
│   ├── WebView2_Frames.au3          ; The events and the table of the instances behind the frame policy
│   ├── WebView2_Reentrancy.au3      ; Counts the handlers that run user code; refuses a waiting script call from inside one
│   ├── WebView2_Capture.au3         ; PNG/JPEG capture of rendered content
│   └── WebView2_Script.au3          ; Script injection into every document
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
├── scripts/                      ; Repository tooling
│   ├── check_public_hygiene.py   ; Zero-leak scan for public releases
│   ├── check_protocol.py         ; VTable/struct/DllCall check against WebView2 SDK
│   ├── check_udf_rules.py        ; Rules of the UDF that a reading of the code keeps
│   ├── run_checks.py             ; Hygiene, protocol, UDF rules, JS syntax, Au3Check and self-tests
│   └── webview2_sdk.py           ; WebView2.h parser for SDK nupkg
│
├── docs/                         ; Manual, wiki and the milestone documents
│
├── tests/                        ; Offline test suite (Node.js, no dependencies) and AutoIt self-tests
│   ├── run-tests.js              ; Entry point
│   ├── au3/                      ; Self-tests of the UDF internals (need AutoIt3.exe)
│   └── lib/                      ; One file per test group
│
└── Examples/                     ; Basic examples
    ├── Example_NativeWebView2_Basic.au3
    ├── Example_LiveSmoke.au3       ; Non-interactive proof of the installation
    ├── Example_CreationMessage.au3 ; A second process forges the messages of a creation
    ├── Example_PageInteraction.au3 ; Wait for, read, fill and click page elements
    ├── Example_ScriptDialogs.au3   ; Answer alert, confirm and prompt without a human
    ├── Example_NavigationPolicy.au3 ; Decide what the top-level document's navigation does
    ├── Example_FrameNavigation.au3  ; Decide what the navigation of a frame does
    ├── Example_NewWindow.au3        ; Decide what a page's window.open() request does
    ├── Example_TwoInstances.au3    ; Two controls in one window, each with its own callbacks
    ├── Example_CapturePreview.au3
    ├── Example_ScriptInjection.au3 ; Read values from a page that never calls postMessage
    ├── Example_WebMessage.au3       ; Messages from JavaScript by callback and by poll, with the source of each
    ├── Example_ScriptQueue.au3      ; Script calls with and without a callback, one answer each
    ├── Example_RuntimeCheck.au3
    └── includes/                 ; Support files of the examples
        ├── CreationMessage_Forger.au3   ; The second process of the forged creation message example
        ├── PageInteraction_Page.au3        ; The demo page of the page interaction example
        ├── PageInteraction_Proof.au3       ; Its checks: reading and writing
        ├── PageInteraction_ProofEdges.au3  ; Its checks: refusals, late answers, a blocked page
        ├── PageInteraction_ProofKit.au3    ; Counting and comparing
        ├── ScriptDialogs_Page.au3          ; The demo page of the script dialog example
        ├── ScriptDialogs_Proof.au3         ; Its checks: policies, callback, dialog during a wait
        ├── FrameNavigation_Page.au3        ; The pages of the frame navigation example
        ├── FrameNavigation_Proof.au3       ; Its checks behind the /proof switch
        ├── FrameNavigation_Memory.au3      ; Its memory check and the checks behind the /soak switch
        ├── NavigationPolicy_Page.au3       ; The demo page and the allowed page of the navigation example
        ├── NavigationPolicy_Proof.au3      ; Its checks behind the /proof switch
        ├── NewWindow_Page.au3              ; The pages of the new window example
        ├── NewWindow_Proof.au3             ; Its checks behind the /proof switch
        ├── TwoInstances_Live.au3           ; The interactive path of the two-instance example
        ├── TwoInstances_Actions.au3        ; What the left control does and what the host received
        ├── TwoInstances_OwnCallbacks.au3   ; The same round with a callback of its own per control
        ├── TwoInstances_Page.au3           ; Its two demo pages and the rows of the readout
        ├── TwoInstances_Proof.au3          ; Its checks behind the /proof switch
        ├── TwoInstances_Picture.au3        ; Its picture: both controls, joined side by side
        ├── ScriptQueue_Proof.au3           ; Its checks behind the /proof switch
        ├── ScriptQueue_Soak.au3            ; Its checks behind the /soak switch
        └── WebMessage_Proof.au3            ; The frames page of the web message example, and what arrived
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

Run the non-interactive live smoke test — it checks that a data folder below a file
is refused at once, that a creation the runtime refuses answers with the HRESULT of the
runtime at once, renders a demo page with the
real WebView2 Runtime, proves the JavaScript bridge in both directions, checks
`_WebView2_SetFocus` (via `document.hasFocus()`) and `_WebView2_GetVersion`,
and writes `report.txt`, `smoke-render.png` and `smoke-render.jpg` into an
output directory. `Exit 0` only when every check passed:

```bash
AutoIt3_x64.exe Examples\Example_LiveSmoke.au3 C:\my-smoke-output
```

It runs on the x86 interpreter too; `/nohelper` repeats every check without
`WebView2Helper.dll`.

Rendered proof from an actual run (Runtime 158.0.4370.61, x64, helper DLL on):

![Live smoke proof](docs/assets/livesmoke-proof.png)

The page lists the twelve checks that ran before the capture; the console output and
`report.txt` list all 16, among them the four checks of the capture itself (PNG, JPEG
and their magic bytes).

The page interaction example proves the rest of the new surface on a live form. It fills
a registration form, reads it back and runs 121 checks on one page — values, events,
refused values, a late answer, a blocked page. It runs with the x86 and the x64
interpreter and writes `report.txt` and `pageinteraction.png`; `Exit 0` only when every
check passed:

```bash
AutoIt3_x64.exe Examples\Example_PageInteraction.au3 /proof C:\my-page-output
```

The two-instance example proves that a second control changes nothing for the first:
every navigation, message and dialog reaches AutoIt exactly once. 82 checks, x86 and
x64; `/nohelper` repeats the round without `WebView2Helper.dll` and adds one check (83):

```bash
AutoIt3_x64.exe Examples\Example_TwoInstances.au3 /proof C:\my-two-output
```

![Two instances proof](docs/assets/twoinstances-proof.png)

It is taken before the two checks of the capture itself, so it counts 80 of the 82.

The navigation policy example proves the rest: every navigation the page starts - a
link, a script - is offered to AutoIt before it happens, and the policy cancels it or
lets it through. The page the policy lets through is offered by the host, because the
browser never raises `NavigationStarting` for a page-driven data: navigation - the page
cannot even ask for that address:

```bash
AutoIt3_x64.exe Examples\Example_NavigationPolicy.au3 /proof C:\my-nav-output
```

![Navigation policy proof](docs/assets/navigationproof.png)

It is taken before the two checks of the capture itself, so it counts 46 of the 48.

## API Reference

Every function names the control it works on the same way: with the array that
`_WebView2_Create()` returned or with the raw interface pointer. An array that is too
short or two-dimensional is refused with `@error = 1` before anything is called. A value
that is neither is not checked by every function: pass a pointer.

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
| `_WebView2_ScriptQueuePending()` | Count the script calls that have not answered yet |
| `_WebView2_GetSource()` | Get current URL |
| `_WebView2_GetTitle()` | Get document title |
| `_WebView2_GetVersion()` | Get the browser version of the loaded WebView2 Runtime |
| `_WebView2_GoBack()` | Navigate back |
| `_WebView2_GoForward()` | Navigate forward |
| `_WebView2_Reload()` | Reload page |
| `_WebView2_Stop()` | Stop the current navigation |
| `_WebView2_OpenDevTools()` | Open Chrome DevTools |
| `_WebView2_PostMessage()` | Send a message to JavaScript (`window.chrome.webview.postMessage`) |
| `_WebView2_SetMessageCallback()` | Set AutoIt callback for web messages posted from JavaScript; the callback gets the message and its source (no helper DLL) |
| `_WebView2_PollWebMessage()` | Return the next message posted from JavaScript (`window.chrome.webview.postMessage`) |
| `_WebView2_SetNavigationCallback()` | Set callback for navigation completed events |
| `_WebView2_SetZoomFactor()` | Set zoom level |
| `_WebView2_GetZoomFactor()` | Get the current zoom level |
| `_WebView2_SetFocus()` | Move the keyboard focus to the WebView2 control (`programmatic`/`next`/`previous`) |
| `_WebView2_SetBounds()` | Set control bounds |
| `_WebView2_Close()` | Close WebView2 instance |

`_WebView2_ExecuteScript()` and `_WebView2_ExecuteScriptAsync()` are defined in
`WebView2_Execute.au3` and `_WebView2_ScriptQueuePending()` in `WebView2_ScriptQueue.au3`;
`WebView2_Native.au3` includes both.

### JSON String Literals (WebView2_Json.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_JsonEscape()` | Escape text for a JS/JSON string literal, without the quotes |
| `_WebView2_JsonQuote()` | Escape and quote text as a JS/JSON string literal — for script arguments |
| `_WebView2_JsonUnquote()` | Decode a JSON string literal — for the text `_WebView2_ExecuteScript()` returns |

### Page Interaction (WebView2_Dom.au3, included by WebView2_Native.au3)

Every function takes the array from `_WebView2_Create()` and a CSS selector, and reports
failures through `@error`/`@extended` (see [Working with page elements](#working-with-page-elements)).

| Function | Description |
|----------|-------------|
| `_WebView2_WaitForElement()` | Wait until an element exists (checks every 50 ms, 30 s by default) |
| `_WebView2_ElementExists()` | Check whether an element exists |
| `_WebView2_GetElementText()` | Get the text of an element as displayed |
| `_WebView2_GetElementValue()` | Get the current value of a form element |
| `_WebView2_GetElementAttribute()` | Get an attribute as written in the markup |
| `_WebView2_GetElementProperty()` | Get the current value of a JavaScript property, such as `checked` |
| `_WebView2_SetElementValue()` | Set the value of a form element and fire `input` and `change` |
| `_WebView2_ClickElement()` | Click an element |

### Script Dialogs (WebView2_Dialog.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_SetScriptDialogCallback()` | Answer `alert`, `confirm`, `prompt` and `beforeunload`: dismiss (default), accept, or decide per dialog in an AutoIt function |

### New Windows (WebView2_NewWindow.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_SetNewWindowPolicy()` | Decide what a page's `window.open()` / `target="_blank"` request does: block (default), let the runtime decide, open web addresses in the system browser, or decide per request in an AutoIt function |

### Navigation Policy (WebView2_Navigation.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_SetNavigationPolicy()` | Decide what the top-level document's navigation does: block every navigation (default), let the runtime decide, keep an allow-list of origins, or decide per navigation in an AutoIt function |

### Frame Navigation Policy (WebView2_FrameNavigation.au3, WebView2_Frames.au3, included by WebView2_Native.au3)

| Function | Description |
|----------|-------------|
| `_WebView2_SetFrameNavigationPolicy()` | Decide what the navigation of a frame does: block every frame navigation (default), let the runtime decide, keep an allow-list of origins, or decide per navigation in an AutoIt function that gets the name of the frame |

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

A text result comes back as a JSON string literal, quotes included. `_WebView2_JsonUnquote()`
turns it into AutoIt text; stripping the quotes by hand breaks as soon as the text holds
an escaped quote or a line feed:

```autoit
Local $sTitle = _WebView2_ExecuteScript($aWebView, "document.title")
If Not @error Then $sTitle = _WebView2_JsonUnquote($sTitle)
```

A script that is still running when `_WebView2_ExecuteScript()` gives up answers later -
into its own request, which nobody reads any more. Every call has its own completion
handler, so a late answer can never be mistaken for the result of the next script.
`_WebView2_ExecuteScriptAsync()` hands the answer to a callback of your choice
(`YourFunc($sResult, $bSuccess)`) instead of waiting for it.

No script call waits inside a callback of the UDF (a message, navigation, policy,
dialog or script callback): no answer can arrive there. `_WebView2_ExecuteScript()`
and the page interaction functions answer `@error = 4` with `@extended = 0x80010001`
at once. A callback takes what it needs from its arguments, or it starts an
asynchronous call and reads the answer in its own callback.

### From JavaScript to AutoIt

**Option A: WebMessage bridge (recommended):** JavaScript posts a message with
`window.chrome.webview.postMessage(...)`, AutoIt receives it either as a pushed
callback (`_WebView2_SetMessageCallback`) or by draining a queue
(`_WebView2_PollWebMessage`). Both modes are AutoIt-native — no helper DLL required.
Callback and queue belong to the control: a second control gets its own, and a poll
returns the messages of the control it is given. Register a callback **or** poll —
doing both delivers every message twice.

```autoit
; JavaScript side: window.chrome.webview.postMessage({type:'save', name:'Max'})

; Push mode: register BEFORE navigating so early messages are not missed
_WebView2_SetMessageCallback($aWebView, "_OnWebMessage")

; Pull mode instead of the callback: drain the queue in the main loop
; (_WebView2_PollWebMessage pumps the message loop so the COM event fires)
Local $sMessage = _WebView2_PollWebMessage($aWebView)
If Not @error Then ConsoleWrite("Got: " & $sMessage & @CRLF)
```

The callback gets the message and the source of the document that raised the event,
`Func _OnWebMessage($sMessage, $sSource)`. The source is the address of the top-level
document: a page set with `_WebView2_NavigateToString()` reports `about:blank`, so a
callback that acts on a message compares the source with the address it expects. A
callback with one parameter still runs, and the queue holds the message alone. Only the
top-level document reaches the callback (measured on Runtime 158): a frame that posts
with its own `window.chrome.webview` is not delivered.

A full streaming demo (telemetry JSON every 100 ms; it registers the callback and polls
the same control on purpose, so every message arrives twice) lives in
[Examples/Example_WebMessage.au3](Examples/Example_WebMessage.au3); the pattern is
described in detail on the [JavaScript Communication](docs/wiki/JavaScript-Communication.md) wiki page.
`/proof` runs it without a person: it reports the counts of both paths, the source of
every message and what a post from a frame reaches.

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
runnable demo. `/proof <directory>` runs it without a person, writes
`scriptinjection.png` and exits 0 only when values arrived and the picture was written.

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
    If $sResult = "null" Or $sResult = "" Then Return

    ; The page returns a JSON text, so the result is a string literal: decode it
    $sResult = _WebView2_JsonUnquote($sResult)
    If @error Then Return

    ; Parse or process $sResult
EndFunc
```

### Working with page elements

The eight functions of `WebView2_Dom.au3` take care of quoting, waiting and error codes
for one element. The page needs no knowledge of AutoIt:

```autoit
#include "Include\WebView2_Native.au3"

; Wait for the form (error 4: not there within 10 seconds), fill it, send it
_WebView2_WaitForElement($aWebView, "#name", 10000)
_WebView2_SetElementValue($aWebView, "#name", 'O"Brien \ Admin')
_WebView2_ClickElement($aWebView, "#send")

; Read what the page answers
Local $sStatus = _WebView2_GetElementText($aWebView, "#status")
```

Each call sends one short script and keeps the AutoIt message loop running while it waits.
A call ends with `@error`:

| `@error` | `@extended` | Meaning |
|----------|-------------|---------|
| 1 | 1–5 | Invalid arguments: no WebView2, empty selector, … |
| 2 | 1–4 | The page rejected the selector, did not answer, or threw |
| 3 | 0 | `_WebView2_WaitForElement()`: the element did not appear in time |
| 4 | 0 | No element matches the selector |
| 5 | 1–8 | The element cannot give or take what was asked: no value, attribute not set, disabled, … |

The current state is a property, not an attribute: `_WebView2_GetElementProperty($aWebView, "#ok", "checked")`
returns the text `true` or `false`. Three limits are by design: a file input cannot be
filled, a scripted click is untrusted (`isTrusted = false`) so some sites ignore it, and
only the top-level document is searched — no frames, no shadow DOM.

Text read from a page is untrusted input. Never use it in `Execute()`, `Run()`,
`ShellExecute()` or `IniWrite()` without checking it, and put it into a script only with
`_WebView2_JsonQuote()`. Before filling in a password, confirm that the page is the one
you meant: a redirect can lead to another site that uses the same selector (see
[SECURITY.md](SECURITY.md)).

[Examples/Example_PageInteraction.au3](Examples/Example_PageInteraction.au3) fills a
registration form and reads it back. Run it with `/proof <directory>` and it writes
`report.txt` and `pageinteraction.png` instead of waiting for you.

### Answering page dialogs

A page that calls `confirm()` before it submits stops its own script until the dialog is
answered. In an automation nobody clicks, so every call runs into its timeout. One line
answers the dialogs — install it after `_WebView2_Create()` and **before the first
navigation**:

```autoit
#include "Include\WebView2_Native.au3"

$aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
_WebView2_SetScriptDialogCallback($aWebView)                    ; dismiss every dialog
; _WebView2_SetScriptDialogCallback($aWebView, True)            ; accept every dialog
_WebView2_Navigate($aWebView, "https://example.com/order")
```

The default dismisses, as Playwright and Puppeteer do without a handler: `confirm()`
returns `false`, `prompt()` returns `null`, the page runs on. `True` accepts everything;
`prompt()` then returns its default text. To decide per dialog, name an AutoIt function:

```autoit
Func _OnDialog($sKind, $sMessage, $sUri, $sDefaultText)
    ; $sKind is "alert", "confirm", "prompt", "beforeunload" or "unknown"
    If $sKind = "prompt" Then Return "Ada"   ; accept, and answer the prompt with this text
    If $sKind = "confirm" And $sMessage = "Place order?" Then Return True
    Return False                             ; dismiss
EndFunc
```

```autoit
_WebView2_SetScriptDialogCallback($aWebView, "_OnDialog")
```

The callback runs on the UI thread while the page waits for its answer. It must not call a
WebView2 function — decide and return. A dialog that opens while `_WebView2_WaitForElement()`
pumps messages is answered too, so the wait ends with its normal timeout instead of a
blocked page. The setting is read when a document is created: a page that is already
loaded keeps its own dialogs, every later navigation is covered. Errors are `1/1` (no
WebView2), `1/2` (the callback is neither `True`/`False` nor a defined function), `2/1`
(settings did not change) and `2/2` (the event could not be registered).

[Examples/Example_ScriptDialogs.au3](Examples/Example_ScriptDialogs.au3) shows all three
policies on one page. `/proof <directory>` writes `report.txt` and
`scriptdialogs.png`.

![Script dialogs proof](docs/assets/scriptdialogs-proof.png)

It is taken before the two checks of the capture itself, so it counts 49 of the 51.

### Deciding about new windows

A page that calls `window.open()` or carries a link with `target="_blank"` asks the runtime
for a new window. Without a handler the runtime opens it wherever it decides - outside
your GUI, outside your control. One line decides — install it after `_WebView2_Create()`:

```autoit
_WebView2_SetNewWindowPolicy($aWebView)                          ; block every new window
; _WebView2_SetNewWindowPolicy($aWebView, "allow")               ; let the runtime decide
; _WebView2_SetNewWindowPolicy($aWebView, "browser")             ; web addresses go to the system browser
```

The default blocks: no window is created, `window.open()` returns `null` to the page. The
`browser` policy opens an address the page asked for in the system browser instead - but
only http and https, and only when the address carries no quotes, whitespace or control
characters: a page controls this text, and the browser would follow it anywhere. To decide
per request, name an AutoIt function:

```autoit
Func _OnNewWindow($sUri, $bUserInitiated)
    ; $bUserInitiated is True when a click asked for the window, not a script timer
    If $sUri = "https://example.com/signup" Then Return True   ; let this one open
    Return False                                               ; block
EndFunc

_WebView2_SetNewWindowPolicy($aWebView, "_OnNewWindow")
```

The callback runs on the UI thread while the page waits. It must not call a WebView2
function - decide and return. Unlike the dialog policy this works on a document that is
already loaded: the runtime asks for every new window. Errors are `1/1` (no WebView2),
`1/2` (not a policy) and `2/1` (the event could not be registered).

[Examples/Example_NewWindow.au3](Examples/Example_NewWindow.au3) shows the policies on one
page. `/proof <directory>` writes `report.txt` and `newwindow.png`.

### Deciding whether a page may leave

A page leaves on its own: a link, a form, a script that sets `location.href`. Without a
policy the runtime follows it wherever the page wants - outside your control. One line
decides - install it after `_WebView2_Create()`:

```autoit
_WebView2_SetNavigationPolicy($aWebView)                             ; block every navigation
; _WebView2_SetNavigationPolicy($aWebView, "allow")                  ; let the runtime decide
; _WebView2_SetNavigationPolicy($aWebView, ["https://example.org"])  ; this origin only
```

The default blocks: the page stays where it is. A list entry is an origin - scheme and
host compare without their case and the default port (80, 443) is left out of both sides,
a path is not part of an origin and is ignored. An entry without `//` is a scheme rule:
`"data"` lets every data: address through, which is what a page loaded with
`_WebView2_NavigateToString()` travels as - a list without that rule refuses its own
page. To decide per navigation, name an AutoIt function:

```autoit
Func _OnNavigation($sUri, $bUserInitiated, $bIsRedirected)
    ; $bUserInitiated is True when a click asked for the navigation, not a script timer
    If StringLeft($sUri, 5) = "data:" Then Return True   ; the host's own pages travel as data:
    Return False                                         ; everything else stays
EndFunc

_WebView2_SetNavigationPolicy($aWebView, "_OnNavigation")
```

The callback runs on the UI thread while the page waits. It must not call a WebView2
function - decide and return. Like the new window policy this works on a document that
is already loaded: the runtime asks for every navigation of the top-level document. Only
the top-level document: a frame inside the page navigates its own rectangle, the policy
never sees it (see [SECURITY.md](SECURITY.md)). Errors are `1/1` (no WebView2), `1/2`
(not a policy) and `2/1` (the event could not be registered).

[Examples/Example_NavigationPolicy.au3](Examples/Example_NavigationPolicy.au3) shows the
policies on one page. `/proof <directory>` writes `report.txt` and `navigation.png` -
48 checks, x86 and x64.

## Troubleshooting

| Problem | Solution |
|---------|----------|
| Runtime not installed | Use `_WebView2Runtime_CheckAndPromptInstall()` |
| Page hangs on `alert()` or `confirm()` | Install `_WebView2_SetScriptDialogCallback()` after `_WebView2_Create()` and before the first navigation; a page that is already loaded keeps its dialogs |
| Popups open outside the window | Install `_WebView2_SetNewWindowPolicy()` - the default blocks every `window.open()` request, `"browser"` sends web addresses to the system browser |
| The origin list refuses the page that `NavigateToString()` loaded | `NavigateToString()` travels as a `data:` address, which has no origin; add the scheme rule `"data"` to the list, or decide per navigation in the callback |
| WebView2Loader.dll not found | Put the DLLs in the script directory or in a `bin/` or `Include/` folder next to it or above it - the UDF looks nowhere else, not in the system directory and not in the profile (see [INSTALL.md](INSTALL.md)) |
| Console: `is not there (a relative path counts from the folder of the script)` | A path was given to `_WebView2_GetLoaderDll()` and leads nowhere. A relative path counts from the folder of the script, not from the working directory: write it that way or give a full path |
| `_WebView2_Create()` answers error 7 | The user data folder is a file or lies below one. Use a folder the user can write to |
| `_WebView2_Create()` answers error 3 or 4 with `@extended = 2` | Each step waited 60 seconds; a machine under full load needs up to 21 seconds for one (measured), so close what keeps the processor busy. A refused creation answers its HRESULT at once, with and without the helper DLL |
| `_WebView2_Create()` answers error 4 with `@extended = 0x800700AA` | The browser process of the user data folder from an earlier host is still alive and refuses new creations; after a crash this can last up to a minute (measured on Runtime 158). The call answers at once: wait and create again (see [Troubleshooting](docs/wiki/Troubleshooting.md)) |
| JavaScript messages not received | Use the WebMessage bridge and register the callback before navigating, or drain the queue with `_WebView2_PollWebMessage()` — not both, each message would arrive twice (see [Examples/Example_WebMessage.au3](Examples/Example_WebMessage.au3)) |
| A `postMessage()` from a frame does not arrive | Only the top-level document reaches the callback (measured on Runtime 158). A frame of the page's own origin can post through `parent.chrome.webview`, and the message then names the page as its source; a frame of another origin cannot reach that object. Let the page pass the message up |
| Modern website doesn't render | Verify Runtime is installed and up-to-date |
| `_WebView2_ExecuteScript()` ends with error 4 | No result arrived: the timeout ran out (`@extended` = 0) or the completion reported a failure (`@extended` = the HRESULT). A script that ran out of time keeps running in the page; its late answer goes into its own request and is dropped. `@extended` = 0x80010001: the call came from inside a callback of the UDF, where no answer can arrive - start an asynchronous call instead |
| `@error = 5` from `_WebView2_SetElementValue()` | The element refused the value. `@extended`: 4 disabled, 5 file input, 6 checkbox or radio (click it instead), 7 no such option, 8 the browser changed the value (a line break in a single-line input, text in a number field) |
| `_WebView2_GetElementText()` returns text without its line breaks | The element is not displayed (hidden, or inside a collapsed `<details>`). Such an element is read as written, not as displayed |

## Quality Checks (offline)

The repository ships a deterministic, fully offline test suite (Node.js and Python, no
dependencies):

```bash
python scripts/run_checks.py --au3check <Au3Check.exe> --autoit3 <AutoIt3.exe>
node tests/run-tests.js
```

A missing tool is reported as `SKIPPED` and the exit code stays 0, so CI without AutoIt
runs unchanged. `--au3check` adds the syntax check of every `.au3` file, `--autoit3` the
self-tests of the UDF internals in `tests/au3/`. Together the two commands run:

1. **Public safety scan** - secrets, tokens, private keys, local user paths and build artefacts.
2. **AutoIt static analysis** - balanced blocks (`Func`/`If`/`While`/`For`/`Select`/`Switch`/`With`/`Do`),
   duplicate functions, resolvable `#include` targets and the script-escaping rules from SECURITY.md
   (SECURITY.md documents how far that enforcement actually reaches).
3. **Protocol check** - VTable, struct and `DllCall` against the WebView2 SDK header.
4. **JavaScript and bridge tests** - syntax check of every shipped `.js` file plus DOM-level
   regression tests that feed hostile database metadata into the SQLiteManager UI.
5. **Script injection and page interaction tests** - the scripts the UDF sends to a page run
   against a model of a page (plain objects, no browser): quoting, events, refusals, and the
   text rule for hidden and collapsed elements.
6. **Extension and surface checks** - the CSP of every extension, and that every public
   function has its line in this README and its section in the wiki.

Add `--skip-git` to skip the git-based artefact checks (e.g. when running from a source archive).
See [tests/README.md](tests/README.md) for details.

## Security

The trust model of the AutoIt <-> JavaScript bridge and hardening guidance are documented in
[SECURITY.md](SECURITY.md). Please report vulnerabilities privately as described there.

## Deployment Checklist

- [ ] Include WebView2_Native.au3 (it includes the other UDF files by relative path) and WebView2_Runtime.au3
- [ ] Include WebView2Loader.dll and Helper DLLs (from `bin/`)
- [ ] Copy the whole `Include/` folder: the UDF files include each other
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
