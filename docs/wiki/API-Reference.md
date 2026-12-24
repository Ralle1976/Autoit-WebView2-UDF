# API Reference

Complete documentation of all WebView2 UDF functions.

Every function names the control it works on the same way: with the array returned
by `_WebView2_Create()` or with the raw interface pointer. An array that is too short or
two-dimensional is refused with `@error = 1` before anything is called. A value that is
neither is not checked by every function: pass a pointer.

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

**Parameters:**
- `$sPath` (Optional) - Path to `WebView2Loader.dll`. A relative path counts from the folder of the script, never from the working directory.

**Return Value:**
- `True` - DLL loaded successfully
- `False` - DLL not found (put it in the script directory or in a `bin/` or `Include/` folder next to it or above it - the UDF looks nowhere else, not in the system directory and not in the profile of the user)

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
| $sUserDataFolder | String | (Optional) User data folder for cookies, storage and sessions. Default: a folder named `WebView2UDF` under `@AppDataDir` (`@AppDataDir & "\WebView2UDF"`). Every program of the same user profile that uses this UDF without its own folder shares it, and it roams with the profile. Pass an own folder under `@LocalAppDataDir` for confidential state |
| $bCheckRuntime | Boolean | (Optional) Check runtime on create. Default: True |

**Return Value:**
- Success: Array with WebView2 handles
  - `$aWebView[0]` = Environment handle
  - `$aWebView[1]` = Controller handle
  - `$aWebView[2]` = WebView handle
- Failure: 0 and sets @error
  - 1 = WebView2Loader.dll not found
  - 2 = Runtime not installed
  - 3 = Environment creation failed
  - 4 = Controller creation failed
  - 5 = Failed to get the WebView2 interface
  - 6 = Called again from inside a WebView2 callback while a creation was waiting
  - 7 = The user data folder is a file or lies below one
- `@extended` of error 3 and 4: `2` = the step did not answer within 60 seconds; any
  other value = the HRESULT of the runtime (a refused creation answers at once)
- `@extended = 0x800700AA` of error 4: the browser process of the user data folder from
  an earlier host is still alive and refuses new creations. Wait and create again; see
  "Error 3 or 4" in [Troubleshooting](Troubleshooting.md)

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
- For several WebView2 instances: the completion flag belongs to the instance that is
  passed, so two instances can navigate at the same time and each waits for its own
  navigation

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

Executes JavaScript and waits for the result (synchronous). Defined in
`WebView2_Execute.au3`, which `WebView2_Native.au3` includes.

```autoit
Local $sResult = _WebView2_ExecuteScript($aWebView, $sScript [, $iTimeout = 5000])
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sScript | String | JavaScript code to execute |
| $iTimeout | Integer | (Optional) Maximum wait in ms for the result. Default: 5000 |

**Return Value:**
- Success: the result as JSON text (a string including the quotes; `null` when the script
  returns `undefined` or throws)
- Failure: empty string with @error:
  - 1 = No WebView2 pointer
  - 2 = Completion handler could not be created
  - 3 = ExecuteScript failed (@extended = HRESULT)
  - 4 = No result: the timeout ran out (@extended = 0), the completion reported a
    failure (@extended = the HRESULT it reported), or the call came from inside a
    callback of the UDF and was refused at once (@extended = 0x80010001)

**Notes:**
- Result is JSON-encoded (strings include quotes). Decode a text result with
  `_WebView2_JsonUnquote`; use `Json_Decode()` (the JSON.au3 UDF) or another JSON parser
  for objects and arrays
- **A late answer:** a script that runs longer than $iTimeout keeps running in the page.
  Every call has its own completion handler and its own request in the queue of
  `WebView2_ScriptQueue.au3`, so the late answer ends in the request of the call that
  timed out and is dropped. It can never become the result of the next call
- **No waiting inside a callback:** no answer can arrive while a callback of the UDF is
  running (a message, navigation, policy, dialog or script callback). From inside one
  this function and the page functions of `WebView2_Dom.au3` answer @error = 4 at once,
  with @extended = 0x80010001 (`RPC_E_CALL_REJECTED`), and the process gets one console
  line. A callback takes what it needs from an event, or it starts an asynchronous call,
  whose answer arrives after the callback has returned
- A result is cut at 16 777 216 characters. A result holding an unpaired surrogate never
  arrives: the call ends with @error = 4
- For async operations, use `_WebView2_ExecuteScriptAsync()` with a callback or a polling
  pattern

**Examples:**
```autoit
; Get page title
Local $sTitle = _WebView2_ExecuteScript($aWebView, "document.title")
If Not @error Then $sTitle = _WebView2_JsonUnquote($sTitle)   ; My Page Title
ConsoleWrite("Title: " & $sTitle & @CRLF)

; Get element value
Local $sValue = _WebView2_ExecuteScript($aWebView, "document.getElementById('myInput').value")
If Not @error Then $sValue = _WebView2_JsonUnquote($sValue)

; Call JavaScript function
_WebView2_ExecuteScript($aWebView, "showAlert('Hello from AutoIt!')")

; Get complex data
Local $sData = _WebView2_ExecuteScript($aWebView, "JSON.stringify({name: 'Test', value: 42})")
```

---

### _WebView2_ExecuteScriptAsync

Hands JavaScript to the page and returns at once. Without a callback the answer is
dropped as soon as it arrives (fire-and-forget). Defined in `WebView2_Execute.au3`,
which `WebView2_Native.au3` includes.

```autoit
_WebView2_ExecuteScriptAsync($aWebView, $sScript [, $fCallback = 0])
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sScript | String | JavaScript code to execute |
| $fCallback | String/Func | (Optional) The function that gets the answer: `YourFunc($sResult, $bSuccess)`. 0 (default) collects no answer |

**Return Value:**
- Success: `True`, the script was handed to the WebView2
- Failure: `False` with @error:
  - 1 = No WebView2 pointer
  - 2 = Completion handler could not be created
  - 3 = ExecuteScript failed (@extended = HRESULT)
  - 4 = $fCallback is neither 0 nor a function

**Notes:**
- The answer arrives without the script doing anything: AutoIt dispatches the messages
  in `Sleep()` and between its statements. It does not arrive while the script stays
  inside a native call, and not for a control that closes before the answer
- The callback runs on the UI thread inside the completion handler: keep it short and do
  not make a waiting call inside it - `_WebView2_ExecuteScript()` and the page functions
  are refused there (see above). This function itself is not: the script is handed over,
  and its answer arrives after the callback has returned
- `$sResult` is the JSON text the page returned (`null` when the script returns `undefined`
  or throws); `$bSuccess` is False when the completion reported a failure
- A call without a callback keeps the behavior of earlier versions: nothing is collected
- `_WebView2_ScriptQueuePending()` tells how many calls, over every control of the script,
  are still waiting for an answer

**Example:**
```autoit
Func _OnAnswer($sResult, $bSuccess)
    If $bSuccess Then ConsoleWrite("page answered: " & $sResult & @CRLF)
EndFunc

_WebView2_ExecuteScriptAsync($aWebView, "document.title", "_OnAnswer")
Sleep(100)   ; the answer arrives while the script sleeps
```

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

### _WebView2_ScriptQueuePending

Counts the script calls that have not answered yet, over every WebView2 of the script.
Defined in `WebView2_ScriptQueue.au3`, which `WebView2_Native.au3` includes.

```autoit
Local $iOpen = _WebView2_ScriptQueuePending()
```

**Parameters:** None

**Return Value:**
- The number of requests without an answer; sets `@error = 0` and `@extended = 0`

**Notes:**
- A request is open from `_WebView2_ExecuteScript()` or `_WebView2_ExecuteScriptAsync()`
  until the page has run the script - also when the call itself ran out of time long
  before. The count shows that a late answer is still on its way
- Closing a control answers its open requests. A script that never answers - an endless
  loop in the page, for example - stays counted until the control is closed

**Example:**
```autoit
_WebView2_ExecuteScriptAsync($aWebView, "document.title", "_OnAnswer")
ConsoleWrite("Open requests: " & _WebView2_ScriptQueuePending() & @CRLF)   ; 1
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

Func _OnWebMessage($sMessage, $sSource)
    ConsoleWrite($sMessage & " from " & $sSource & @CRLF)
EndFunc
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $aWebView | Array | WebView2 handle array |
| $sFunction | String | Name of the AutoIt callback function or a function reference; the callback receives the message and its source |

**Return Value:**
- `True` - Callback registered
- `False` - Registration failed

**Notes:**
- AutoIt-native `ICoreWebView2WebMessageReceivedEventHandler` (direct vtable
  call, `add_WebMessageReceived` at index 34) — no helper DLL required
- The callback gets `($sMessage, $sSource)`. The message is what the page posted (a
  string verbatim, an object as its JSON text). The source is the address of the
  top-level document that raised the event; a page set with
  `_WebView2_NavigateToString()` reports `about:blank`
- The source names the document the control shows, not the script that ran. A callback
  that acts on a message compares the source with the address it expects and validates
  the message, which is untrusted — see [SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md)
- A callback with one parameter, from before the source existed, still runs
- Only the top-level document reaches the callback (measured on Runtime 158): a frame
  that posts with its own `window.chrome.webview` is not delivered. A frame of the
  page's own origin can post through `parent.chrome.webview`, and its message arrives
  with the source of the page
- The callback belongs to the instance it is set on: a second instance gets its own
  and is called only for the messages of its own page
- The callback is passed by name or as a function reference; `False` or `""` removes
  it, `True` is refused with error 1
- Register the callback before navigating so early messages are not missed
- Every message is also queued for its instance, so polling with
  `_WebView2_PollWebMessage` works without a callback — register a callback **or**
  poll, doing both receives each message twice. The queue holds the message alone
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
- The queue holds the message alone; the source of a message goes to a callback
  (`_WebView2_SetMessageCallback`)
- Register a callback (`_WebView2_SetMessageCallback`) OR poll — doing both
  receives each message twice
- See [Examples/Example_WebMessage.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_WebMessage.au3)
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

**Notes:**
- The callback belongs to the instance it is set on: it runs for the navigations of
  this instance only, and a second instance can call a function of its own
- The callback is passed by name or as a function reference; `False` or `""` removes
  it, `True` is refused with error 1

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
- Values from the page are **untrusted** input - see [SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md)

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

## JSON String Literals (WebView2_Json.au3)

A JSON string literal is the one shape both directions of the script bridge agree on:
`_WebView2_JsonQuote` turns AutoIt text into a JavaScript string, `_WebView2_JsonUnquote`
turns the text that `_WebView2_ExecuteScript` returns back into AutoIt text. Only string
literals are handled; for objects and arrays use a JSON parser. The file is included by
`WebView2_Native.au3`, so including the native UDF is enough.

### _WebView2_JsonEscape

Escapes a string for use inside a JSON or JavaScript string literal, without the quotes.

```autoit
Local $sEscaped = _WebView2_JsonEscape($sText)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $sValue | String | Text to escape |

**Return Value:** Escaped text: backslash, double quote, control characters (NUL as `\u0000`)
and the JavaScript line separators U+2028/U+2029

**Security:** Never interpolate raw text into scripts - see [SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md).

---

### _WebView2_JsonQuote

Escapes a string and wraps it in double quotes (JSON string literal).

```autoit
Local $sQuoted = _WebView2_JsonQuote($sText)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $sValue | String | Text to escape and quote |

**Return Value:** Quoted JSON string literal, ready for concatenation into a script

**Example:**
```autoit
Local $sUser = 'O''Brien "Admin"'
_WebView2_ExecuteScript($aWebView, "showMessage(" & _WebView2_JsonQuote($sUser) & ")")
```

---

### _WebView2_JsonUnquote

Decodes a JSON string literal, such as the result of `_WebView2_ExecuteScript`.

```autoit
Local $sTitle = _WebView2_ExecuteScript($aWebView, "document.title")
If Not @error Then $sTitle = _WebView2_JsonUnquote($sTitle)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $sJson | String | JSON string literal including the surrounding double quotes |

**Return Value:**
- Success: the decoded text (may be empty)
- Failure: empty string with @error = 1 and @extended = the 1-based position of the first
  defect in $sJson

**Notes:**
- Decodes `\"`, `\\`, `\/`, `\b`, `\f`, `\n`, `\r`, `\t` and `\uXXXX`
- A result that is not text (`null`, a number, `true` or `false`) is rejected with @error = 1
- Do not strip the quotes with `StringReplace` or `StringTrimLeft`/`StringTrimRight`: an
  escaped quote or a line feed inside the text stays escaped

**Example:**
```autoit
Local $sResult = _WebView2_ExecuteScript($aWebView, "document.querySelector('#name').value")
If Not @error Then
    Local $sName = _WebView2_JsonUnquote($sResult)
    If @error Then ConsoleWrite("not a text result, defect at position " & @extended & @CRLF)
EndIf
```

---

## Page Interaction (WebView2_Dom.au3)

Functions that wait for, read, fill and click page elements, the way IE.au3 once drove the
Internet Explorer. Each call runs one short JavaScript snippet in the page, so the page
needs no knowledge of AutoIt. The file is included by `WebView2_Native.au3`, so including
the native UDF is enough.

Every function takes the array from `_WebView2_Create` (or the raw ICoreWebView2 pointer)
and a CSS selector; `document.querySelector` alone decides what a valid selector is. All
of them report through the same codes:

| @error | @extended | Meaning |
|--------|-----------|---------|
| 1 | 1 | No valid WebView2 pointer |
| 1 | 2 | Selector missing or not text |
| 1 | 3 | Timeout is not a number or is negative (`_WebView2_WaitForElement`) |
| 1 | 4 | Name missing or not text |
| 1 | 5 | Value is neither text nor a number |
| 2 | 1 | The page rejected the selector (a line on the console) |
| 2 | 2 | The page did not answer until the wait ran out |
| 2 | 3 | Unexpected result (a line on the console) |
| 2 | 4 | The page threw an exception (a line on the console) |
| 3 | 0 | `_WebView2_WaitForElement`: the element did not appear in time |
| 4 | 0 | No element matches the selector |
| 4 | 0x80010001 | The call came from inside a callback of the UDF and was refused at once (see `_WebView2_ExecuteScript`) |
| 5 | 1–8 | The element cannot give or take what was asked (see the function) |

Limits, by design: a call keeps the AutoIt script waiting for at most its timeout (Windows
messages are pumped meanwhile, so the window stays responsive and web messages still
arrive); a scripted click is untrusted (`isTrusted = false`), so some sites ignore it; only
the top-level document is searched - no child frames, no shadow DOM. Use one WebView2 at a
time: a second call while one waits is not supported. And none of them waits inside a
callback of the UDF: there it answers @error = 4 with @extended = 0x80010001 at once.

Everything read from a page is **untrusted** input - see [SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md).
A runnable demo is [Examples/Example_PageInteraction.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_PageInteraction.au3).

### _WebView2_WaitForElement

Waits until an element matching a CSS selector exists.

```autoit
_WebView2_WaitForElement($aWebView, $sSelector [, $iTimeout = 30000])
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |
| $iTimeout | Integer | (Optional) Maximum wait in ms. Default: 30000. 0 checks once |

**Return Value:**
- Success: `True`, the element exists
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector, 3 timeout is not a number or is negative)
  - 2 = Script failed (@extended: 1 selector rejected by the page, 2 the page did not answer until the wait ran out, 3 unexpected result, 4 the page threw an exception)
  - 3 = Timeout: the page kept answering that there is no such element
  - 4 = The call came from inside a callback of the UDF and was refused at once
    (@extended = 0x80010001)

**Notes:**
- Checks immediately, then every 50 ms. A rejected selector ends the wait at once instead
  of waiting for the timeout
- What counts as invalid is decided by the page: `#` is rejected, while `[unclosed` is
  accepted and matches nothing, which ends in a timeout
- A busy page (a long script, a script dialog) lets one check after the other run out of
  time; the wait keeps asking while time is left and ends like its last check: @error 3
  if the page said "not there", 2/2 if the page did not answer

**Example:**
```autoit
#include "Include\WebView2_Native.au3"

_WebView2_Navigate($aWebView, "https://example.com/login")
If Not _WebView2_WaitForElement($aWebView, "#username", 10000) Then
    MsgBox(16, "Error", "The login form did not appear (error " & @error & ")")
EndIf
```

---

### _WebView2_ElementExists

Checks whether an element matching a CSS selector exists.

```autoit
Local $bExists = _WebView2_ElementExists($aWebView, "#cookie-banner")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |

**Return Value:**
- `True` - the element exists
- `False` and @error = 0 - there is no such element
- `False` and @error: 1 invalid input or 2 script failed, codes as for `_WebView2_WaitForElement`; 4 with @extended = 0x80010001 when the call was refused inside a callback

**Notes:**
- Tell "not there" from "the call failed" by @error, not by the return value
- Checks once and answers at once; to wait for an element, use `_WebView2_WaitForElement`

**Example:**
```autoit
If _WebView2_ElementExists($aWebView, "#cookie-banner") Then
    _WebView2_ClickElement($aWebView, "#accept")
EndIf
```

---

### _WebView2_GetElementText

Gets the text of an element as displayed.

```autoit
Local $sText = _WebView2_GetElementText($aWebView, "#status")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |

**Return Value:**
- Success: the text as displayed; empty if the element has none. An element that is not
  displayed (hidden, or in a collapsed section such as a closed `<details>`) is read like
  `textContent`
- Failure: empty string with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector)
  - 2 = Script failed (@extended 1 to 4, as for `_WebView2_WaitForElement`)
  - 4 = No element matches the selector (@extended = 0), or the call was refused inside a
    callback (@extended = 0x80010001)

**Notes:**
- A displayed element gives its `innerText`: script and style content and hidden children
  are left out, block elements are separated by a line feed, inline elements are joined
  without a separator
- The browser returns an empty `innerText` for everything inside a collapsed section, so
  the function reads `textContent` there, as the browser itself does for a hidden element.
  Such text is not formatted: no line feeds, hidden children included
- The text is untrusted input: never use it in `Execute()`, `Run()`, `ShellExecute()`,
  `IniWrite()` or a script string without `_WebView2_JsonQuote()`

**Example:**
```autoit
Local $sStatus = _WebView2_GetElementText($aWebView, "#status")
If Not @error Then ConsoleWrite("Page says: " & $sStatus & @CRLF)
```

---

### _WebView2_GetElementValue

Gets the current value of a form element.

```autoit
Local $sValue = _WebView2_GetElementValue($aWebView, "#name")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |

**Return Value:**
- Success: the value as text; empty if the element has none
- Failure: empty string with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector)
  - 2 = Script failed (@extended 1 to 4, as for `_WebView2_WaitForElement`)
  - 4 = No element matches the selector (@extended = 0), or the call was refused inside a
    callback (@extended = 0x80010001)
  - 5 = The element has no value property (@extended 1)

**Notes:**
- Checkboxes and radios return the value they submit, not whether they are ticked; read
  the property `checked` with `_WebView2_GetElementProperty` instead
- The value is untrusted input: never use it in `Execute()`, `Run()`, `ShellExecute()`,
  `IniWrite()` or a script string without `_WebView2_JsonQuote()`

---

### _WebView2_GetElementAttribute

Gets an attribute of an element as written in the markup.

```autoit
_WebView2_GetElementAttribute($aWebView, $sSelector, $sName)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |
| $sName | String | Attribute name |

**Return Value:**
- Success: the attribute value as text
- Failure: empty string with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector, 4 empty attribute name)
  - 2 = Script failed (@extended 1 to 4, as for `_WebView2_WaitForElement`)
  - 4 = No element matches the selector (@extended = 0), or the call was refused inside a
    callback (@extended = 0x80010001)
  - 5 = The attribute is not set (@extended 1)

**Notes:**
- The attribute is not the current state: `checked`, `disabled` and `value` change without
  the attribute. After filling a field, `value` is still not set as an attribute when the
  markup had none. Read the current state with `_WebView2_GetElementValue` or
  `_WebView2_GetElementProperty`
- The attribute value is untrusted input: never use it in `Execute()`, `Run()`,
  `ShellExecute()`, `IniWrite()` or a script string without `_WebView2_JsonQuote()`

**Example:**
```autoit
Local $sTarget = _WebView2_GetElementAttribute($aWebView, "#send", "type")
If @error = 5 Then ConsoleWrite("the button has no type attribute" & @CRLF)
```

---

### _WebView2_GetElementProperty

Gets the current value of a JavaScript property of an element.

```autoit
_WebView2_GetElementProperty($aWebView, $sSelector, $sName)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |
| $sName | String | Property name, for example `"checked"`, `"disabled"` or `"selectedIndex"` |

**Return Value:**
- Success: the property value as text, as JavaScript writes it (`true`, `false`, `3`, ...)
- Failure: empty string with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector, 4 empty property name)
  - 2 = Script failed (@extended 1 to 4, as for `_WebView2_WaitForElement`)
  - 4 = No element matches the selector (@extended = 0), or the call was refused inside a
    callback (@extended = 0x80010001)
  - 5 = The element has no such property (@extended 1)

**Notes:**
- This is the current state, unlike `_WebView2_GetElementAttribute`
- An object comes back as its JavaScript text (`[object Object]`), not as JSON: read one
  value at a time
- The value is untrusted input: never use it in `Execute()`, `Run()`, `ShellExecute()`,
  `IniWrite()` or a script string without `_WebView2_JsonQuote()`

**Example:**
```autoit
Local $sChecked = _WebView2_GetElementProperty($aWebView, "#ok", "checked")   ; "true" or "false"
Local $sIndex = _WebView2_GetElementProperty($aWebView, "#choice", "selectedIndex")
```

---

### _WebView2_SetElementValue

Sets the value of a form element and fires `input` and `change` events.

```autoit
_WebView2_SetElementValue($aWebView, $sSelector, $sValue)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |
| $sValue | String/Number | New value: text or a number |

**Return Value:**
- Success: `True`, the element holds the value
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector, 5 value is neither text nor a number)
  - 2 = Script failed (@extended 1 to 4, as for `_WebView2_WaitForElement`)
  - 4 = No element matches the selector (@extended = 0), or the call was refused inside a
    callback (@extended = 0x80010001)
  - 5 = The value cannot be set (@extended: 1 element has no value property, 2 value has no setter, 4 element is disabled, 5 file input, 6 checkbox or radio, 7 select element without an option of that value, 8 the browser did not take the value as it was given)

**Notes:**
- The value goes through the setter on the prototype chain and is followed by an `input`
  and a `change` event, so frameworks such as React take notice. No other event is fired:
  a page that reacts to key events or on blur alone does not see the change
- `True` means the element holds the value character for character. The browser does not
  take every value as given: a single-line input drops line breaks, a textarea turns CRLF
  into LF, a number input refuses text. That is reported as @error 5/8 (the element may
  hold a changed value); remove line breaks or CR first. Readonly elements are set
- A number is set as AutoIt writes it; a computed large number can come in exponent form,
  so pass text when the page expects plain digits
- Quotes, backslashes and line breaks in the value need no escaping
- To tick a checkbox or choose a radio button, click it with `_WebView2_ClickElement`
- After a navigation, confirm the page before filling in secrets: a redirect can lead to
  another site that uses the same selector (see [SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md))

**Example:**
```autoit
#include "Include\WebView2_Native.au3"

_WebView2_WaitForElement($aWebView, "#name", 10000)
_WebView2_SetElementValue($aWebView, "#name", 'O"Brien \ Admin')
_WebView2_SetElementValue($aWebView, "#choice", "b")     ; the value of the <option> element
_WebView2_ClickElement($aWebView, "#send")
```

---

### _WebView2_ClickElement

Clicks an element.

```autoit
_WebView2_ClickElement($aWebView, "#send")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $sSelector | String | CSS selector |

**Return Value:**
- Success: `True`
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector)
  - 2 = Script failed (@extended 1 to 4, as for `_WebView2_WaitForElement`)
  - 4 = No element matches the selector (@extended = 0), or the call was refused inside a
    callback (@extended = 0x80010001)
  - 5 = Not clickable (@extended: 3 element has no click method, 4 element is disabled)

**Notes:**
- A scripted click is untrusted (`isTrusted = false`); some sites ignore it
- `True` means the click was dispatched, not that the page reacted to it
- Use it to tick a checkbox or choose a radio button: `_WebView2_SetElementValue` refuses those

**Example:**
```autoit
_WebView2_ClickElement($aWebView, "#send")
ConsoleWrite(_WebView2_GetElementText($aWebView, "#status") & @CRLF)
```

---

## Script Dialogs (WebView2_Dialog.au3)

A page that calls `alert()`, `confirm()`, `prompt()` or raises `beforeunload` stops its own
script until the dialog is answered. The runtime shows its own dialog by default, so in an
automation nobody answers it and every call runs into its timeout. The function in this
file answers the dialogs from AutoIt. The file is included by `WebView2_Native.au3`, so
including the native UDF is enough.

Install the policy after `_WebView2_Create` and **before the first navigation**: the
runtime reads the setting when it creates a document, so a page that is already loaded
keeps its own dialogs. Every later navigation of the instance is covered, and the policy
itself can be changed at any time.

| Policy | dismiss (default) | accept | callback |
|--------|-------------------|--------|----------|
| `confirm()` returns | `false` | `true` | your decision |
| `prompt()` returns | `null` | its default text | the text your callback returns |
| `beforeunload` | keeps the page | lets the navigation continue | your decision |

The callback runs on the UI thread while the page waits. It must not call a WebView2
function - decide and return. Message, address and default text are untrusted page
content. No dialog writes a line to the console.

### _WebView2_SetScriptDialogCallback

Answers the JavaScript dialogs of the instance.

```autoit
#include "Include\WebView2_Native.au3"

$aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
_WebView2_SetScriptDialogCallback($aWebView)                    ; dismiss every dialog
_WebView2_Navigate($aWebView, "https://example.com/order")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $vCallback | Bool/String | Optional. `False` (default) dismisses every dialog, `True` accepts every dialog, a function name decides per dialog (see below) |

**Return Value:**
- Success: `True`
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 the callback is neither True/False nor a defined function)
  - 2 = The dialog event could not be set up (@extended: 1 the settings did not change, 2 the event could not be registered)

**Notes:**
- Call it before the first navigation. A document that already exists keeps the dialogs it was created with (measured on Runtime 158.0.4370.61).
- A second call changes the policy only; the event stays registered once and the callback does not fire twice.
- A function name is called as `YourFunc($sKind, $sMessage, $sUri, $sDefaultText)`. `$sKind` is `"alert"`, `"confirm"`, `"prompt"`, `"beforeunload"` or `"unknown"`. Return `True` to accept, `False` (or nothing) to dismiss, or a text to accept and use it as the result of `prompt`. Any other return value dismisses.
- The callback runs while the page waits: it must not call a WebView2 function.
- One policy per process; each instance keeps its own event, the last policy set wins.

**Example:**
```autoit
Func _OnDialog($sKind, $sMessage, $sUri, $sDefaultText)
    If $sKind = "prompt" Then Return "Ada"
    If $sKind = "confirm" And $sMessage = "Place order?" Then Return True
    Return False
EndFunc

_WebView2_SetScriptDialogCallback($aWebView, "_OnDialog")
_WebView2_ClickElement($aWebView, "#order")
ConsoleWrite(_WebView2_GetElementText($aWebView, "#confirm-out") & @CRLF)   ; true
```

A runnable demo with all three policies is
[Examples/Example_ScriptDialogs.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_ScriptDialogs.au3); `/proof`
writes a report and a screenshot.

---

### _WebView2_SetNewWindowPolicy

Decides what happens when the page asks for a new window - `window.open()` or a link
with `target="_blank"`.

```autoit
#include "Include\WebView2_Native.au3"

$aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
_WebView2_SetNewWindowPolicy($aWebView)                         ; block every new window
_WebView2_Navigate($aWebView, "https://example.com/order")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $vPolicy | String | Optional. `"deny"` (default) blocks the window, `"allow"` lets the runtime decide, `"browser"` opens a web address in the system browser, a function name decides per request (see below) |

**Return Value:**
- Success: `True`
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 not one of the three texts and not a defined function)
  - 2 = The event could not be registered (@extended: 1)

**Notes:**
- The default blocks: no window is created, `window.open()` returns `null` to the page.
- The `browser` policy opens only http and https addresses, and only when the address carries no quotes, whitespace or control characters - a page controls this text, and the browser would follow it anywhere. Any other address is just blocked.
- A function name is called as `YourFunc($sUri, $bUserInitiated)`. `$bUserInitiated` is True when a user click asked for the window, not a script timer. Return `True` to let the window open, `False` (or anything else) to block it.
- The callback runs while the page waits: it must not call a WebView2 function.
- Unlike the dialog policy this works on a document that is already loaded: the runtime asks for every new window.
- A second call changes the policy only; the event stays registered once and the callback does not fire twice.
- One policy per process; each instance keeps its own event, the last policy set wins.
- Deliberately not provided: put_NewWindow (hosting the window yourself) and a deferral (deciding later than this call) - a callback that needs those has no place in this synchronous API.

**Example:**
```autoit
Func _OnNewWindow($sUri, $bUserInitiated)
    If $sUri = "https://example.com/signup" Then Return True
    Return False
EndFunc

_WebView2_SetNewWindowPolicy($aWebView, "_OnNewWindow")
```

A runnable demo with the policies is
[Examples/Example_NewWindow.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_NewWindow.au3); `/proof`
writes a report and a screenshot.

---

### _WebView2_SetNavigationPolicy

Decides whether the top-level document may navigate: a link, a form, a script that
sets `location.href`.

```autoit
#include "Include\WebView2_Native.au3"

$aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
_WebView2_SetNavigationPolicy($aWebView)                        ; block every navigation
_WebView2_Navigate($aWebView, "https://example.com/order")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $vPolicy | String/Array | Optional. `"deny"` (default) cancels every navigation of the top-level document, `"allow"` lets the runtime decide, an array of origins keeps an allow-list, a function name decides per navigation (see below) |

**Return Value:**
- Success: `True`
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 not a policy - not one of the two texts, not an array of origins and not a defined function)
  - 2 = The event could not be registered (@extended: 1)

**Notes:**
- The default blocks: the page stays where it is, and `_WebView2_WaitForNavigation()` answers `@error = 4` for a navigation the policy canceled (the navigation still completes, with a failed result).
- A list entry is an origin: `"https://example.org"`, `"https://example.org:8443"`. Scheme and host compare without their case and the default port (80, 443) is left out of both sides; a path is not part of an origin and is ignored. An entry without `//` is a scheme rule: `"data"` lets every data: address through - that is what `_WebView2_NavigateToString()` travels as, so a list that should keep its own `NavigateToString` page working holds `"data"`. Addresses without an origin (`about:`, `data:`, `file:`) never match an origin and is ignored; only a scheme rule matches them, and a callback sees their full address and decides.
- A function name is called as `YourFunc($sUri, $bUserInitiated, $bIsRedirected)`. Return `True` to let the navigation happen, `False` (or anything else) to cancel it. `$bUserInitiated` is True when a click asked for the navigation, not a script timer; `$bIsRedirected` is True when it was redirected from one the policy already answered.
- The callback runs while the page waits: it must not call a WebView2 function.
- Like the new window policy this works on a document that is already loaded: the runtime asks for every navigation of the top-level document.
- Only the top-level document: a frame inside the page navigates its own rectangle and this policy never sees it. `_WebView2_SetFrameNavigationPolicy()` is the policy for frames; the two are separate values.
- A page cannot navigate to a data: address on its own: the browser never raises `NavigationStarting` for a page-driven data: navigation - the page cannot even ask for the address (measured on Runtime 158.0.4370.61). The host offers such a page itself with `_WebView2_NavigateToString()`.
- A second call changes the policy only; the event stays registered once and the callback does not fire twice.
- One policy per process; each instance keeps its own event, the last policy set wins.
- Deliberately not provided: GetDeferral (deciding later than this call) - a callback that needs it has no place in this synchronous API.

**Example:**
```autoit
Func _OnNavigation($sUri, $bUserInitiated, $bIsRedirected)
    Return StringLeft($sUri, 5) = "data:"   ; the host's own pages travel as data:
EndFunc

_WebView2_SetNavigationPolicy($aWebView, "_OnNavigation")
```

### _WebView2_SetFrameNavigationPolicy

Decides whether a frame of the document may navigate: a link inside an iframe, a form
in it, a script that sets the location of the frame. The policy of the top-level
document never sees these - a frame is its own rectangle.

```autoit
#include "Include\WebView2_Native.au3"

$aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
_WebView2_SetFrameNavigationPolicy($aWebView)                   ; block every frame navigation
_WebView2_Navigate($aWebView, "https://example.com/order")
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| $vWebView2 | Array/Ptr | WebView2 handle array from _WebView2_Create, or the raw ICoreWebView2 pointer |
| $vPolicy | String/Array | Optional. `"deny"` (default) cancels every navigation of a frame, `"allow"` lets the runtime decide, an array of origins keeps an allow-list, a function name decides per navigation and gets the name of the frame (see below) |

**Return Value:**
- Success: `True`
- Failure: `False` with @error:
  - 1 = Invalid input (@extended: 1 no WebView2 pointer, 2 not a policy - not one of the two texts, not an array of origins and not a defined function)
  - 2 = The events could not be registered (@extended: 1 the runtime refused one - what was taken stays registered; 2 the runtime has no `ICoreWebView2_4`, from 1.0.902.49 on - nothing is registered)

**Notes:**
- A script that never calls the function keeps the behavior of the runtime: the two events of the instance are registered by the first call, once per instance.
- The rules of a policy are the rules of `_WebView2_SetNavigationPolicy()`: an origin entry compares scheme and host without their case and without the default port, an entry without `//` is a scheme rule.
- A frame that a page creates and leaves empty navigates to `about:blank`. A `"deny"` policy cancels that as well, so a page that builds its frames with scripts needs the scheme rule `"about"` or an `"allow"` policy.
- A function name is called as `YourFunc($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)`: the three values the policy of the top-level document gets, and as the fourth the name of the frame. Return `True` to let the navigation happen; anything else cancels it. The name is page content and no identity: two frames may carry the same name, a frame without one hands over `""`, and the UDF stores it nowhere.
- A function with three parameters stays valid: it is called without the name and decides, and the instance writes one console line that says so. The callback of the top-level document keeps its three arguments.
- Call the function before the first navigation. Every frame created afterwards gets an event of its own, and there the callback decides. A frame that existed before the call is decided by an event that hands over no frame and no name: `"deny"`, `"allow"` and an array decide it there, a callback cannot - the frame is canceled and the instance writes one console line that says so. A reload creates the frames after the call. The same is true for every frame on a runtime from before `ICoreWebView2Frame2` (1.0.1108.44).
- The callback runs while the frame waits: it must not call a WebView2 function.
- A canceled frame navigation ends in the frame alone; the top-level document is not touched and `_WebView2_WaitForNavigation()` does not report it.
- One policy per process; each instance keeps its own event, the last policy set wins. The policy of the top-level document and this policy are two values: setting one leaves the other alone.

**Example:**
```autoit
Func _OnFrameNavigation($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    Return $sFrameName = "help" And StringLeft($sUri, 20) = "https://example.com/"
EndFunc

_WebView2_SetFrameNavigationPolicy($aWebView, "_OnFrameNavigation")
```

Only the frame called `help` may navigate, and only inside `https://example.com/`; every
other frame stays as it is.

A runnable demo with the policies is
[Examples/Example_FrameNavigation.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_FrameNavigation.au3); `/proof <directory>`
writes a report and a screenshot (27 checks, on x86 and x64), and `/soak` creates and
removes 300 frames and runs 50 cycles of creating and closing a control.

---

## Error Codes Summary

| Code | Description |
|------|-------------|
| 1 | WebView2Loader.dll not found |
| 2 | WebView2 Runtime not installed |
| 3 | Environment creation failed |
| 4 | Controller creation failed |
| 5 | Failed to get the WebView2 interface |
| 6 | Called again from inside a WebView2 callback while a creation was waiting |
| 7 | The user data folder is a file or lies below one (refused before the runtime is started) |

For error 3 and 4, `@extended = 2` means the step did not answer within 60 seconds; any
other value is the HRESULT of the runtime.

`@extended = 0x800700AA` of error 4 means that the browser process of the user data folder
from an earlier host is still alive and refuses new creations; after a crash this can last
up to a minute. The call answers at once; wait and create again.

These are the codes of `_WebView2_Create`. The page interaction functions use their own
scheme - see the table at the top of [Page Interaction](#page-interaction-webview2_domau3) -
and the script dialog function has its own two pairs (1/1, 1/2, 2/1, 2/2) - see
[Script Dialogs](#script-dialogs-webview2_dialogau3).

---

## See Also

- [JavaScript Communication](JavaScript-Communication.md) - Communication patterns
- [Examples](Examples.md) - Code examples
- [Troubleshooting](Troubleshooting.md) - Common issues
