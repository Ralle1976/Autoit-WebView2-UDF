# API Reference

Complete documentation of all WebView2 UDF functions.

---

## Runtime Functions (WebView2_Runtime.au3)

Functions for detecting and installing the WebView2 Runtime.

### _WebView2Runtime_GetVersion

Returns the installed WebView2 Runtime version.

```autoit
#include "Include\WebView2_Runtime.au3"
Local $sVersion = _WebView2Runtime_GetVersion()
```

**Parameters:** None

**Return Value:**
- Success: Version string (e.g., "119.0.2151.72")
- Failure: Empty string ""

**Example:**
```autoit
Local $sVersion = _WebView2Runtime_GetVersion()
If $sVersion <> "" Then
    ConsoleWrite("WebView2 Runtime: v" & $sVersion & @CRLF)
Else
    ConsoleWrite("Runtime not installed" & @CRLF)
EndIf
```

---

### _WebView2Runtime_IsInstalled

Checks if WebView2 Runtime is installed.

```autoit
Local $bInstalled = _WebView2Runtime_IsInstalled()
```

**Parameters:** None

**Return Value:**
- `True` - Runtime is installed
- `False` - Runtime is not installed

**Example:**
```autoit
If _WebView2Runtime_IsInstalled() Then
    ; Proceed with WebView2
Else
    ; Handle missing runtime
EndIf
```

---

### _WebView2Runtime_CheckAndPromptInstall

Checks for Runtime and prompts user to install if missing.

```autoit
Local $bSuccess = _WebView2Runtime_CheckAndPromptInstall()
```

**Parameters:** None

**Return Value:**
- `True` - Runtime is available (was installed or already present)
- `False` - User cancelled or installation failed

**Behavior:**
1. Checks if Runtime is installed
2. If missing, shows confirmation dialog
3. Downloads Evergreen Bootstrapper
4. Runs installer silently
5. Waits for completion

**Example:**
```autoit
If Not _WebView2Runtime_IsInstalled() Then
    If Not _WebView2Runtime_CheckAndPromptInstall() Then
        MsgBox(16, "Error", "WebView2 Runtime required!")
        Exit
    EndIf
EndIf
```

---

### _WebView2Runtime_DownloadAndInstall

Downloads and installs the WebView2 Runtime.

```autoit
Local $bOk = _WebView2Runtime_DownloadAndInstall([$bSilent [, $bUseBootstrapper]])
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $bSilent | Boolean | (Optional) Install silently without UI. Default: False |
| $bUseBootstrapper | Boolean | (Optional) Use the small bootstrapper (~2 MB, requires internet) instead of the standalone installer (~150 MB, works offline). Default: True |

**Return Value:**
- `True` - Installation succeeded
- `False` - Download or installation failed

---

### _WebView2Runtime_GetBootstrapperURL

Returns the download URL of the Evergreen Bootstrapper installer (~2 MB, requires internet).

```autoit
Local $sURL = _WebView2Runtime_GetBootstrapperURL()
```

**Parameters:** None

**Return Value:** Download URL string

---

### _WebView2Runtime_GetStandaloneURL

Returns the download URL of the Evergreen Standalone installer (~150 MB, works offline).

```autoit
Local $sURL = _WebView2Runtime_GetStandaloneURL()
```

**Parameters:** None

**Return Value:** Download URL string

---

## Core Functions (WebView2_Native.au3)

Main functions for creating and controlling WebView2 instances.

### _WebView2_IsRuntimeInstalled

Checks if the WebView2 Runtime is installed.

```autoit
Local $bInstalled = _WebView2_IsRuntimeInstalled()
```

**Parameters:** None

**Return Value:**
- `True` - Runtime is installed
- `False` - Runtime is missing

---

### _WebView2_GetLoaderDll

Finds and loads WebView2Loader.dll, automatically selecting the x86 or x64
variant based on the AutoIt architecture.

```autoit
Local $bOk = _WebView2_GetLoaderDll()
```

**Parameters:** None

**Return Value:**
- `True` - DLL loaded successfully
- `False` - DLL not found (put it in the script directory or in a `bin/` or `Include/` folder)

---

### _WebView2_Create

Creates a new WebView2 control in a GUI window.

```autoit
Local $aWebView = _WebView2_Create($hWnd, $iX, $iY, $iWidth, $iHeight [, $sUserDataFolder [, $bCheckRuntime]])
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $hWnd | Handle | Parent window handle |
| $iX | Integer | X position in pixels |
| $iY | Integer | Y position in pixels |
| $iWidth | Integer | Width in pixels |
| $iHeight | Integer | Height in pixels |
| $sUserDataFolder | String | (Optional) Custom user data folder. Default: @LocalAppDataDir |
| $bCheckRuntime | Boolean | (Optional) Check runtime on create. Default: True |

**Return Value:**
- Success: Array with WebView2 handles
  - `$aWebView[0]` = Environment handle
  - `$aWebView[1]` = Controller handle
  - `$aWebView[2]` = WebView handle
- Failure: Sets @error
  - 1 = WebView2Loader.dll not found
  - 2 = Runtime not installed
  - 3 = Environment creation failed
  - 4 = Controller creation timeout

**Example:**
```autoit
Local $hGUI = GUICreate("Browser", 1024, 768)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 0, 1024, 768)
If @error Then
    MsgBox(16, "Error", "WebView2 creation failed: " & @error)
    Exit
EndIf
```

---

### _WebView2_Navigate

Navigates to a URL.

```autoit
_WebView2_Navigate($aWebView, $sURL)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array from _WebView2_Create |
| $sURL | String | URL to navigate to |

**Return Value:** None

**Example:**
```autoit
_WebView2_Navigate($aWebView, "https://www.google.com")
_WebView2_Navigate($aWebView, "file:///C:/myapp/index.html")
```

---

### _WebView2_NavigateToString

Loads HTML content from a string.

```autoit
_WebView2_NavigateToString($aWebView, $sHTML)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sHTML | String | HTML content to display |

**Return Value:** None

**Example:**
```autoit
Local $sHTML = '<!DOCTYPE html><html><body><h1>Hello World!</h1></body></html>'
_WebView2_NavigateToString($aWebView, $sHTML)
; Block until the page finished loading (see _WebView2_WaitForNavigation)
_WebView2_WaitForNavigation($aWebView)
```

---

### _WebView2_WaitForNavigation

Waits synchronously until the current or next navigation completes, while keeping the UI responsive (Windows messages are pumped). Use it after `_WebView2_Navigate` / `_WebView2_NavigateToString` or together with `_WebView2_CapturePreview` so a screenshot reliably shows the fully rendered page.

```autoit
_WebView2_Navigate($aWebView, "https://github.com")
If _WebView2_WaitForNavigation($aWebView, 30000) Then
    ConsoleWrite("Page loaded" & @CRLF)
Else
    ConsoleWrite("Load failed (error " & @error & ")" & @CRLF)
EndIf
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array (or raw ICoreWebView2 pointer) |
| $iTimeout | Number | Maximum wait time in ms (default 30000) |

**Return Value:**
- `True` - Navigation finished successfully
- `False` and `@error`:
  - 1 - Invalid WebView2 input
  - 2 - Navigation event handler could not be registered
  - 3 - Timeout waiting for the navigation to complete
  - 4 - Navigation completed with a failure (e.g. bad URL)

**Notes:**
- Requires no helper DLL - the handler is AutoIt-native, same technique as `_WebView2_CapturePreview`
- Requires AutoIt 3.3.16.1+ (uses `IsPtr`)
- For multiple WebView2 instances, the completion state is shared (last completed navigation wins)

---

### _WebView2_NavigateAndWait

Navigates to a URL and blocks until the page finished loading - the synchronous one-call version of `_WebView2_Navigate` + `_WebView2_WaitForNavigation`. Ideal before `_WebView2_CapturePreview`.

```autoit
If _WebView2_NavigateAndWait($aWebView, "https://github.com") Then
    _WebView2_CapturePreview($aWebView, @ScriptDir & "\page.png")
EndIf
```

**Parameters:**

| Parameter | Type | Description |
|-----------|---|---------|
| $aWebView | Array | WebView2 handle array (or raw ICoreWebView2 pointer) |
| $sUrl | String | URL to navigate to |
| $iTimeout | Number | Maximum wait time in ms (default 30000) |

**Return Value:**
- `True` - Page loaded successfully
- `False` and `@error` (codes of `_WebView2_Navigate` and `_WebView2_WaitForNavigation`)

---

### _WebView2_ExecuteScript

Executes JavaScript and returns the result (synchronous).

```autoit
Local $sResult = _WebView2_ExecuteScript($aWebView, $sScript)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sScript | String | JavaScript code to execute |

**Return Value:**
- Success: JSON-encoded result string
- Failure: Empty string or "null"

**Notes:**
- Result is JSON-encoded (strings include quotes)
- Use `Json_Decode()` for complex objects
- For async operations, use polling pattern

**Examples:**
```autoit
; Get page title
Local $sTitle = _WebView2_ExecuteScript($aWebView, "document.title")
ConsoleWrite("Title: " & $sTitle & @CRLF)  ; Output: "My Page Title"

; Get element value
Local $sValue = _WebView2_ExecuteScript($aWebView, "document.getElementById('myInput').value")

; Call JavaScript function
_WebView2_ExecuteScript($aWebView, "showAlert('Hello from AutoIt!')")

; Get complex data
Local $sData = _WebView2_ExecuteScript($aWebView, "JSON.stringify({name: 'Test', value: 42})")
```

---

### _WebView2_ExecuteScriptAsync

Executes JavaScript asynchronously (fire-and-forget).

```autoit
_WebView2_ExecuteScriptAsync($aWebView, $sScript)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sScript | String | JavaScript code to execute |

**Return Value:** None

**Use Cases:**
- UI updates that don't need a return value
- Event triggers
- DOM manipulation

**Example:**
```autoit
; Change page content (no return needed)
_WebView2_ExecuteScriptAsync($aWebView, "document.body.style.backgroundColor = 'red'")
```

---

### _WebView2_GetSource

Gets the current URL.

```autoit
Local $sURL = _WebView2_GetSource($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** Current URL string

**Example:**
```autoit
Local $sCurrentURL = _WebView2_GetSource($aWebView)
ConsoleWrite("Current URL: " & $sCurrentURL & @CRLF)
```

---

### _WebView2_GetTitle

Gets the document title.

```autoit
Local $sTitle = _WebView2_GetTitle($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** Document title string

---

### _WebView2_GetVersion

Returns the browser version of the runtime actually loaded by the WebView2 environment
(may differ from the registry-detected version while an Evergreen update rolls out).

```autoit
Local $sVersion = _WebView2_GetVersion($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array (environment is read from index [0]) |

**Return Value:** Version string (e.g. `123.0.2420.65`), empty string on failure

---

### _WebView2_GoBack

Navigates back in history.

```autoit
_WebView2_GoBack($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** None

---

### _WebView2_GoForward

Navigates forward in history.

```autoit
_WebView2_GoForward($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** None

---

### _WebView2_Reload

Reloads the current page.

```autoit
_WebView2_Reload($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** None

---

### _WebView2_Stop

Stops loading the current page.

```autoit
_WebView2_Stop($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** None

---

### _WebView2_OpenDevTools

Opens Chrome DevTools for debugging.

```autoit
_WebView2_OpenDevTools($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** None

**Notes:**
- Opens DevTools in a separate window
- Useful for debugging JavaScript
- Shows Console, Elements, Network, etc.

---

### _WebView2_PostMessage

Sends a message to JavaScript via `window.chrome.webview.postMessage`.

```autoit
_WebView2_PostMessage($aWebView, $sMessage)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sMessage | String | Message to send (JSON string for structured data) |

**Return Value:** None

**JavaScript side:**
```javascript
window.chrome.webview.addEventListener('messagereceived', function (event) {
    alert(event.data);
});
```

---

### _WebView2_SetMessageCallback

Sets an AutoIt callback registration for web messages sent from JavaScript via
`window.chrome.webview.postMessage`.

```autoit
Local $bOk = _WebView2_SetMessageCallback($aWebView, "_OnWebMessage")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sFunction | String | Name of the AutoIt callback function; receives the message as parameter |

**Return Value:**
- `True` - Callback registered
- `False` - Registration failed

**Notes:**
- AutoIt-native `ICoreWebView2WebMessageReceivedEventHandler` (direct vtable
  call, `add_WebMessageReceived` at index 34) — no helper DLL required
- Register the callback before navigating so early messages are not missed
- Incoming messages are also stored in an internal queue, so polling with
  `_WebView2_PollWebMessage` works independently of the callback
- See the JavaScript Communication page for the full pattern

---

### _WebView2_PollWebMessage

Returns the next message posted from JavaScript via
`window.chrome.webview.postMessage` (pull mode of the WebMessage bridge).

```autoit
Local $sMessage = _WebView2_PollWebMessage($aWebView)
If Not @error Then ConsoleWrite("Got: " & $sMessage & @CRLF)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array (or raw ICoreWebView2 pointer) |

**Return Value:** The message as a string (strings arrive verbatim, JSON
objects arrive as their JSON text). Sets @error:
- 1 - invalid input or no message queued
- 2 - the WebMessageReceived event could not be registered

**Notes:**
- AutoIt-native `ICoreWebView2WebMessageReceivedEventHandler` — no helper DLL
  required (`add_WebMessageReceived` at index 34)
- Pumps Windows messages (`PeekMessage`/`TranslateMessage`/`DispatchMessage`)
  so the COM event fires on the UI thread without a GUI message loop
- Incoming messages are buffered in a 64-entry FIFO queue; when the queue is
  full, the oldest message is dropped
- Register a callback (`_WebView2_SetMessageCallback`) OR poll — doing both
  receives each message twice
- See [Examples/Example_WebMessage.au3](../../Examples/Example_WebMessage.au3)
  for a working streaming demo

---

### _WebView2_SetNavigationCallback

Registers an AutoIt callback for navigation completed events (AutoIt-native handler, no helper DLL required). The callback fires on every completed navigation and receives the success flag.

```autoit
_WebView2_SetNavigationCallback($aWebView, "_OnNavigationCompleted")

Func _OnNavigationCompleted($bSuccess)
    If $bSuccess Then ConsoleWrite("Navigation completed" & @CRLF)
EndFunc
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array (or raw ICoreWebView2 pointer) |
| $sFunction | String | Name of the AutoIt callback function; receives a success flag (boolean) |

**Return Value:**
- `True` - Callback registered and event handler attached
- `False` - Registration failed (@error 1 invalid input, 2 handler registration failed)

---

### _WebView2_SetZoomFactor

Sets the zoom level.

```autoit
_WebView2_SetZoomFactor($aWebView, $fZoom)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $fZoom | Float | Zoom factor (1.0 = 100%) |

**Return Value:** None

**Example:**
```autoit
_WebView2_SetZoomFactor($aWebView, 1.5)  ; 150% zoom
_WebView2_SetZoomFactor($aWebView, 0.75) ; 75% zoom
```

---

### _WebView2_GetZoomFactor

Returns the current zoom level.

```autoit
Local $fZoom = _WebView2_GetZoomFactor($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** Zoom factor as float (1.0 = 100%)

---

### _WebView2_SetFocus

Moves the keyboard focus to the WebView2 control. A WebView2 control never receives
keyboard input (typing into web forms, in-page Tab navigation) until it has focus,
so call this after GUI switches or when the user activates the control from AutoIt.

```autoit
_WebView2_SetFocus($aWebView, "programmatic")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sReason | String | `"programmatic"` (default), `"next"`, `"previous"` |

**Return Value:** True on success, False + @error on failure

---

### _WebView2_SetBounds

Sets the position and size of the WebView2 control.

```autoit
_WebView2_SetBounds($aWebView, $iX, $iY, $iWidth, $iHeight)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $iX | Integer | X position |
| $iY | Integer | Y position |
| $iWidth | Integer | Width |
| $iHeight | Integer | Height |

**Return Value:** None

**Use Case:** Resize WebView2 when parent window is resized.

**Example:**
```autoit
; Handle window resize
Case $GUI_EVENT_RESIZED
    Local $aPos = WinGetClientSize($hGUI)
    _WebView2_SetBounds($aWebView, 0, 0, $aPos[0], $aPos[1])
```

---

### _WebView2_Close

Closes and cleans up a WebView2 instance.

```autoit
_WebView2_Close($aWebView)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |

**Return Value:** None

**Important:** Always call this before closing your application to properly release resources.

**Example:**
```autoit
While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
GUIDelete($hGUI)
```

---

## Content Capture (WebView2_Capture.au3)

Functions for capturing the rendered page content. The file is included by
`WebView2_Native.au3`, so including the native UDF is enough.

### _WebView2_CapturePreview

Captures the currently rendered web content into an image file.

```autoit
#include "Include\WebView2_Native.au3"
Local $bOk = _WebView2_CapturePreview($aWebView, "screenshot.png")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sFilePath | String | Target image file (.png / .jpg as chosen by $iFormat) |
| $iFormat | Integer | (Optional) `$COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG` (default) or `$COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG` |
| $iTimeout | Integer | (Optional) Maximum wait in ms for the capture to complete. Default: 10000 |

**Return Value:**
- Success: `True`, the file contains the image
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 unknown format, 2 empty path, 3 no WebView2 pointer)
  - 2 = Capture handler could not be created
  - 3 = COM/OLE call failed (@extended: 2 stream creation, 3 HGLOBAL lookup)
  - 4 = Capture did not complete within $iTimeout
  - 5 = Capture completed with an error HRESULT (@extended = HRESULT)
  - 6 = Captured image data is empty or corrupt
  - 7 = Target file could not be written

**Notes:**
- Only one capture can run at a time (shared handler singleton)
- The capture shows exactly what the control currently renders
- Requires the WebView2 Runtime; no helper DLL is needed

**Example:**
```autoit
; PNG (default)
_WebView2_CapturePreview($aWebView, @ScriptDir & "\page.png")

; JPEG with 5 s timeout
_WebView2_CapturePreview($aWebView, @ScriptDir & "\page.jpg", _
    $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG, 5000)
```

---

## Script Injection (WebView2_Script.au3)

Functions that inject JavaScript into the documents the WebView2 loads. The file is
included by `WebView2_Native.au3`, so including the native UDF is enough.

Use these when the page does not cooperate - for example when you want to read values
out of a third-party page that knows nothing about `window.chrome.webview`.

### _WebView2_AddScriptToExecuteOnDocumentCreated

Adds JavaScript to the list of scripts that run in every document, before the page's own
scripts are executed.

```autoit
Local $sId = _WebView2_AddScriptToExecuteOnDocumentCreated($aWebView, "window.myFlag = 1;")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sJavaScript | String | The script to inject |
| $iTimeout | Integer | (Optional) Maximum wait in ms for the completion handler. Default: 5000 |

**Return Value:**
- Success: the id of the injected script (a string)
- Failure: empty string with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty script)
  - 2 = Handler could not be created
  - 3 = COM call failed (@extended = HRESULT)
  - 4 = The completion handler did not arrive within $iTimeout
  - 5 = The runtime rejected the script (@extended = HRESULT)

**Notes:**
- Call it **before** navigating - it only affects documents created afterwards
- The script runs after the global object exists but before the HTML document is parsed
- It is injected into every top-level document and every child frame
- A page that runs in a sandbox or under a restrictive Content-Security-Policy can limit
  what the injected script is allowed to do
- No helper DLL is needed - the completion handler is AutoIt-native

**Example:**
```autoit
; Prepare every page before it loads
_WebView2_AddScriptToExecuteOnDocumentCreated($aWebView, _
    "window.__ready = true;")

_WebView2_Navigate($aWebView, "https://example.com")
```

---

### _WebView2_RemoveScriptToExecuteOnDocumentCreated

Removes a script that was added with `_WebView2_AddScriptToExecuteOnDocumentCreated`.

```autoit
Local $bOk = _WebView2_RemoveScriptToExecuteOnDocumentCreated($aWebView, $sId)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sScriptId | String | The id returned by `_WebView2_AddScriptToExecuteOnDocumentCreated` |

**Return Value:**
- Success: `True`
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty id)
  - 2 = COM call failed (@extended = HRESULT)

**Example:**
```autoit
Local $sId = _WebView2_AddScriptToExecuteOnDocumentCreated($aWebView, $sScript)
; ... later
_WebView2_RemoveScriptToExecuteOnDocumentCreated($aWebView, $sId)
```

---

### _WebView2_InjectValuePoller

Injects a poller that reads values from every document the WebView2 loads and posts them
to AutoIt over the WebMessage bridge. This is the shortest way to read values out of a
page you do not own.

```autoit
Local $aPaths = ["speed", "dist"]
Local $sId = _WebView2_InjectValuePoller($aWebView, $aPaths, 100)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $aPaths | Array | Property paths relative to the page window, e.g. `"speed"`, `"dist"`, `"telemetry.speed"` |
| $iIntervalMs | Integer | (Optional) Poll interval in milliseconds. Default: 100, clamped to 10..60000 |

**Return Value:**
- Success: the id of the injected script (a string)
- Failure: empty string with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 no paths, 3 invalid path, 4 invalid interval)
  - 2 = The script could not be added (@extended = error of `_WebView2_AddScriptToExecuteOnDocumentCreated`)

**Notes:**
- Call it **before** navigating
- Each tick posts one JSON object, e.g. `{"speed":42,"dist":120}`
- Receive it with `_WebView2_SetMessageCallback` or `_WebView2_PollWebMessage`
- Only the top-level document reports, so a page with frames does not send duplicates
- A path must consist of identifier and array-index parts only; anything else is rejected
- Values from the page are **untrusted** input - see [SECURITY.md](../../SECURITY.md)

**Example:**
```autoit
#include "Include\WebView2_Native.au3"

_WebView2_SetMessageCallback($aWebView, "_OnValues")
_WebView2_InjectValuePoller($aWebView, ["speed", "dist"], 100)
_WebView2_Navigate($aWebView, "https://example.com/dashboard")

Func _OnValues($sJson)
    ConsoleWrite("values: " & $sJson & @CRLF)
EndFunc
```

---

### _WebView2_JsonEscape

Escapes a string for use inside a JSON or JavaScript string literal.

```autoit
Local $sEscaped = _WebView2_JsonEscape($sText)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $sText | String | Text to escape |

**Return Value:** Escaped string (backslashes, double quotes, control characters and the JavaScript line separators U+2028/U+2029)

**Security:** Never interpolate raw text into scripts - see [SECURITY.md](../../SECURITY.md).

---

### _WebView2_JsonQuote

Escapes a string and wraps it in double quotes (JSON string literal).

```autoit
Local $sQuoted = _WebView2_JsonQuote($sText)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $sText | String | Text to escape and quote |

**Return Value:** Quoted JSON string literal, ready for concatenation into a script

**Example:**
```autoit
Local $sUser = 'O''Brien "Admin"'
_WebView2_ExecuteScript($aWebView, "showMessage(" & _WebView2_JsonQuote($sUser) & ")")
```

---

## Error Codes Summary

| Code | Constant | Description |
|------|----------|-------------|
| 1 | ERR_DLL_NOT_FOUND | WebView2Loader.dll not found |
| 2 | ERR_RUNTIME_NOT_INSTALLED | WebView2 Runtime not installed |
| 3 | ERR_ENVIRONMENT_FAILED | Environment creation failed |
| 4 | ERR_CONTROLLER_TIMEOUT | Controller creation timeout |

---

## See Also

- [JavaScript Communication](JavaScript-Communication.md) - Communication patterns
- [Examples](Examples.md) - Code examples
- [Troubleshooting](Troubleshooting.md) - Common issues
