# JavaScript Communication

This guide explains how to communicate between AutoIt and JavaScript in WebView2 applications.

---

## Overview

JavaScript and AutoIt communicate over two channels:

1. **AutoIt → JavaScript:** `_WebView2_ExecuteScript()` calls a JS function
   directly (synchronous, with return value).
2. **JavaScript → AutoIt:** the page posts messages with
   `window.chrome.webview.postMessage(...)`; AutoIt receives them through
   `_WebView2_SetMessageCallback()` (push) or `_WebView2_PollWebMessage()`
   (pull). Both are AutoIt-native — no helper DLL required. A callback gets the
   message and the source of the top-level document that raised the event.

```
┌─────────────────┐                    ┌─────────────────┐
│     AutoIt      │                    │   JavaScript    │
│    (Backend)    │                    │   (Frontend)    │
├─────────────────┤                    ├─────────────────┤
│                 │  ExecuteScript()   │                 │
│  Call JS ───────┼───────────────────►│  Function runs  │
│                 │                    │                 │
│                 │  postMessage()     │                 │
│  Callback/ ◄────┼────────────────────┤  Send message   │
│  Poll           │  WebMessage event  │                 │
└─────────────────┘                    └─────────────────┘
```

---

## AutoIt → JavaScript

### Direct Function Calls

Use `_WebView2_ExecuteScript()` to call JavaScript functions:

```autoit
; Call a simple function
_WebView2_ExecuteScript($aWebView, "showMessage('Hello from AutoIt!')")

; Pass data as JSON
Local $sJSON = '{"name": "Test", "value": 42}'
_WebView2_ExecuteScript($aWebView, "processData(" & $sJSON & ")")

; Get return values
Local $sResult = _WebView2_ExecuteScript($aWebView, "calculateSum(10, 20)")
ConsoleWrite("Result: " & $sResult & @CRLF)  ; Output: 30
```

### Passing Complex Data

```autoit
; Build JSON data
Local $sData = '{"users": ['
$sData &= '{"id": 1, "name": "Max"},'
$sData &= '{"id": 2, "name": "Anna"}'
$sData &= ']}'

; Send to JavaScript
_WebView2_ExecuteScript($aWebView, "loadUsers(" & $sData & ")")
```

### Escaping Strings

Never concatenate a string of your own into a script. `_WebView2_JsonQuote()` turns
AutoIt text into a JavaScript string and takes care of backslashes, quotes, control
characters and the line separators U+2028/U+2029:

```autoit
; Usage
Local $sUserInput = 'Line 1' & @CRLF & 'Line 2 with "quotes"'
_WebView2_ExecuteScript($aWebView, 'setText(' & _WebView2_JsonQuote($sUserInput) & ')')
```

A hand-made escape made of a few `StringReplace` calls misses the NUL character, the
other control characters and the two line separators that end a JavaScript string
literal — each of them breaks the script or lets text become code (see
[SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md)).

### Reading a Text Result

A text result comes back as a JSON string literal, quotes included. Decode it with
`_WebView2_JsonUnquote()` instead of trimming the quotes by hand:

```autoit
Local $sTitle = _WebView2_ExecuteScript($aWebView, "document.title")
If Not @error Then $sTitle = _WebView2_JsonUnquote($sTitle)
```

**A late answer.** `_WebView2_ExecuteScript()` returns empty and sets `@error = 4` when a
script takes longer than its timeout, but the script keeps running. Its result arrives in
the request of the call that timed out and is dropped there: every call has a request of
its own, so a late answer can never become the result of the next call.
`_WebView2_ScriptQueuePending()` counts the calls whose answer has not arrived yet.

**No waiting inside a callback.** The answer of a script can only arrive after the
callback it was called from has returned. `_WebView2_ExecuteScript()` and the page
interaction functions therefore refuse a call from inside a callback of the UDF at once:
`@error = 4`, `@extended = 0x80010001`, and one console line per process. A callback that
needs something from the page starts an asynchronous call instead and takes the answer
in its own callback.

---

## JavaScript → AutoIt (WebMessage Bridge)

JavaScript cannot call AutoIt functions directly. The page posts a message
with `window.chrome.webview.postMessage(...)`, and AutoIt receives it through
the `WebMessageReceived` COM event — either as a pushed callback or by
polling a queue. Both modes are AutoIt-native; no helper DLL is required.

### JavaScript Side

```javascript
// Strings arrive verbatim ...
window.chrome.webview.postMessage("Hello from JavaScript");

// ... and objects arrive as JSON text
window.chrome.webview.postMessage({action: "save", name: "Max"});
```

### AutoIt Side: Push Mode (Callback)

```autoit
; Register BEFORE navigating so messages sent while the page loads are not missed
_WebView2_SetMessageCallback($aWebView, "_OnWebMessage")

Func _OnWebMessage($sMessage, $sSource)
    ; $sMessage is exactly what the page posted (objects arrive as JSON text)
    ; $sSource is the address of the top-level document
    If $sSource <> "https://example.com/app.html" Then Return   ; another page is showing
    If StringInStr($sMessage, '"save"') Then
        Local $sName = _ExtractJSONValue($sMessage, "name")
        _DoSave($sName)
    EndIf
EndFunc
```

The callback fires on the UI thread for every posted message; keep it short
so the message loop stays responsive. It cannot wait for the page: a script call made
inside it is refused (`@error = 4`, `@extended = 0x80010001` - see "No waiting inside a
callback" above).

**The source.** The second argument is the address of the top-level document that
raised the event. It tells the callback which page the control shows, not which script
ran. The page can change while a callback is set, so a callback that acts on the
messages of one page compares the source with the address it expects, and validates
the message as before. A page set with `_WebView2_NavigateToString()` reports
`about:blank`. A callback written with one parameter, from before the source existed,
runs as before.

**Posts from a frame.** Only the top-level document reaches the callback (measured
on Runtime 158). A frame that posts with its own `window.chrome.webview` runs the call
without an error, and nothing arrives. A frame of the page's own origin can post
through the object of the page, `parent.chrome.webview.postMessage(...)`; the message
then arrives with the source of the page, so the callback cannot tell it from a post
of the page. A frame of another origin cannot reach that object (the browser answers
with a `SecurityError`). A page that wants the posts of its frames passes them up to
its top-level document. The runtime does not promise any of this:
`Examples/Example_WebMessage.au3 /proof` prints what arrived from five frames, so a
runtime that changes it stands out.

### AutoIt Side: Pull Mode (Poll)

If you prefer to own the control flow, drain the message queue in your main
loop instead of registering a callback:

```autoit
Global $g_hPollTimer = TimerInit()

While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop
    EndSwitch

    ; Drain the queue every 100 ms
    If TimerDiff($g_hPollTimer) >= 100 Then
        $g_hPollTimer = TimerInit()
        While True
            Local $sMessage = _WebView2_PollWebMessage($aWebView)
            If @error Then ExitLoop ; queue empty
            _HandleWebMessage($sMessage)
        WEnd
    EndIf
WEnd
```

**Notes:**
- `_WebView2_PollWebMessage` pumps Windows messages, so the COM event fires
  even while your script is busy in its own loop.
- The queue holds up to 64 messages; when full, the oldest message is dropped.
- The queue holds the message alone; the source of a message goes to a callback.
- The queue belongs to the instance: `_WebView2_PollWebMessage($aWebView)` returns
  the messages of that control only, and so does a callback set on it.
- Register a callback OR poll — doing both receives each message twice.

---

## Reading Values From a Page You Do Not Own

The bridge above needs the page to call `window.chrome.webview.postMessage(...)`.
A third-party page does not know about it — there is no way to make it cooperate.

`_WebView2_InjectValuePoller()` solves that: it injects a script into **every**
document the WebView2 loads, before the page's own scripts run. The injected
script reads the values you name and posts them to AutoIt over the same bridge.

```autoit
#include "Include\WebView2_Native.au3"

; Register the receiver and inject the poller BEFORE navigating
_WebView2_SetMessageCallback($aWebView, "_OnValues")

Local $aPaths = ["speed", "dist"]
Local $sId = _WebView2_InjectValuePoller($aWebView, $aPaths, 100)

_WebView2_Navigate($aWebView, "https://example.com/dashboard")

Func _OnValues($sJson)
    ; {"speed":42,"dist":120}
    ConsoleWrite("values: " & $sJson & @CRLF)
EndFunc
```

**How it works**

| Step | What happens |
|------|--------------|
| Injection | The script runs after the page's global object exists, before the HTML is parsed |
| Polling | Every 100 ms it reads the named paths and posts one JSON object |
| Frames | Only the top-level document reports, so a page with frames does not send duplicates |
| Cleanup | `_WebView2_RemoveScriptToExecuteOnDocumentCreated($aWebView, $sId)` removes it again |

**Path syntax**

A path is a dot-separated chain relative to the page window: `speed`,
`telemetry.speed`, `items.0.name`. Only identifier and array-index parts are
accepted; anything else is rejected, so a path can never inject code. A value
that does not exist is reported as `null` instead of failing the whole tick.

**Caveats**
- The injection only affects documents created **after** the call — inject before navigating.
- A page that runs in a sandbox or under a restrictive Content-Security-Policy can
  limit what the injected script is allowed to do.
- Values read from a page are **untrusted** input — see [SECURITY.md](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/SECURITY.md).
- `_WebView2_ExecuteScript()` still needs the page to cooperate; use the poller
  when it does not. To read single elements when you need them, use the page
  interaction functions (next section): they need no cooperation either.

A runnable demo is in
[Examples/Example_ScriptInjection.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_ScriptInjection.au3).

### On Demand: Page Elements

To read one element when you need it — not on a timer — the page interaction functions of
`WebView2_Dom.au3` run one short script and report the answer with an error code. They
fill and click as well:

```autoit
; Wait for the form, fill it, send it
_WebView2_WaitForElement($aWebView, "#username", 10000)
_WebView2_SetElementValue($aWebView, "#username", 'O"Brien \ Admin')
_WebView2_SetElementValue($aWebView, "#country", "DE")
_WebView2_ClickElement($aWebView, "#newsletter")       ; tick a checkbox: click it

; Read what the page holds
Local $sEmail = _WebView2_GetElementValue($aWebView, "#email")
Local $sStatus = _WebView2_GetElementText($aWebView, "#status")
Local $bTicked = (_WebView2_GetElementProperty($aWebView, "#newsletter", "checked") = "true")
```

`_WebView2_SetElementValue()` fires `input` and `change`, the events a page listens for
when a user types, so form frameworks take notice. A missing element ends with `@error = 4`,
one that refuses the value with `@error = 5`. The codes are listed in the
[API Reference](API-Reference.md#page-interaction-webview2_domau3); a runnable demo is
[Examples/Example_PageInteraction.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_PageInteraction.au3).

### Alternative: ExecuteScript Polling (Request/Response)

Without the message bridge, AutoIt can ask the page for state via
`_WebView2_ExecuteScript`: the page stores a pending action in a variable and
returns it when asked.

**JavaScript side:**

```javascript
// Global variable to store pending actions
var pendingAction = null;

// Function to queue an action for AutoIt
function sendToAutoIt(action, data) {
    pendingAction = JSON.stringify({
        action: action,
        data: data
    });
}

// Function called by AutoIt to check for pending actions
function getPendingAction() {
    var action = pendingAction;
    pendingAction = null;  // Clear after reading
    return action;
}

// Example: Button click sends action to AutoIt
function onSaveClick() {
    var formData = {
        name: document.getElementById('name').value,
        email: document.getElementById('email').value
    };
    sendToAutoIt('save', formData);
}
```

**AutoIt side:**

```autoit
Func _CheckPendingAction()
    Local $sResult = _WebView2_ExecuteScript($g_aWebView, "getPendingAction()")

    ; Skip if no action pending
    If $sResult = "null" Or $sResult = "" Then Return

    ; The page returns a JSON text, so the result is a string literal: decode it
    $sResult = _WebView2_JsonUnquote($sResult)
    If @error Then Return

    ; Decode JSON (using simple parsing or JSON UDF)
    Local $oData = Json_Decode($sResult)
    Local $sAction = Json_Get($oData, '.action')
    Local $vData = Json_Get($oData, '.data')

    ; Handle actions
    Switch $sAction
        Case "save"
            _DoSave($vData)
        Case "exit"
            _DoExit()
        Case "refresh"
            _DoRefresh()
    EndSwitch
EndFunc
```

This works, but costs one `ExecuteScript` round-trip per poll and can miss
rapid messages between polls — prefer the WebMessage bridge for streaming
values. A complete streaming demo lives in
[Examples/Example_WebMessage.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_WebMessage.au3).

---

## Complete Example

This complete contact-form example uses the ExecuteScript polling pattern
(the WebMessage bridge above is the recommended streaming alternative;
`Examples/Example_WebMessage.au3` is a complete bridge demo).

### HTML/JavaScript (ui/app.html)

```html
<!DOCTYPE html>
<html>
<head>
    <title>AutoIt-JS Bridge</title>
    <style>
        body { font-family: Arial, sans-serif; padding: 20px; }
        .form-group { margin-bottom: 15px; }
        label { display: block; margin-bottom: 5px; }
        input { width: 200px; padding: 8px; }
        button { padding: 10px 20px; margin-right: 10px; }
    </style>
</head>
<body>
    <h1>Contact Form</h1>

    <div class="form-group">
        <label>Name:</label>
        <input type="text" id="name">
    </div>

    <div class="form-group">
        <label>Email:</label>
        <input type="email" id="email">
    </div>

    <button onclick="doSave()">Save</button>
    <button onclick="doCancel()">Cancel</button>

    <div id="status"></div>

    <script>
        var pendingAction = null;

        function sendToAutoIt(action, data) {
            pendingAction = JSON.stringify({action: action, data: data});
        }

        function getPendingAction() {
            var action = pendingAction;
            pendingAction = null;
            return action;
        }

        function doSave() {
            var data = {
                name: document.getElementById('name').value,
                email: document.getElementById('email').value
            };
            sendToAutoIt('save', data);
        }

        function doCancel() {
            sendToAutoIt('cancel', null);
        }

        // Called from AutoIt
        function showStatus(message) {
            document.getElementById('status').innerHTML = message;
        }

        function setFormData(data) {
            document.getElementById('name').value = data.name || '';
            document.getElementById('email').value = data.email || '';
        }
    </script>
</body>
</html>
```

### AutoIt

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"
#include "Include\WebView2_Runtime.au3"

Global $g_aWebView
Global $g_iLastPoll

; Create GUI
Local $hGUI = GUICreate("Contact Manager", 400, 300)
GUISetState(@SW_SHOW)

; Create WebView2
$g_aWebView = _WebView2_Create($hGUI, 0, 0, 400, 300)
If @error Then Exit MsgBox(16, "Error", "WebView2 failed")

; Load HTML
_WebView2_Navigate($g_aWebView, "file:///" & @ScriptDir & "/ui/app.html")

; Pre-fill form (after page loads)
Sleep(1000)
_WebView2_ExecuteScript($g_aWebView, 'setFormData({name: "Max Mustermann", email: "max@example.com"})')

$g_iLastPoll = TimerInit()

; Main loop
While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop
    EndSwitch

    ; Poll every 100ms
    If TimerDiff($g_iLastPoll) > 100 Then
        $g_iLastPoll = TimerInit()
        _CheckPendingAction()
    EndIf

    Sleep(10)
WEnd

_WebView2_Close($g_aWebView)
Exit

Func _CheckPendingAction()
    Local $sResult = _WebView2_ExecuteScript($g_aWebView, "getPendingAction()")
    If $sResult = "null" Or $sResult = "" Then Return

    ; The page returns a JSON text, which arrives as a string literal: decode it
    $sResult = _WebView2_JsonUnquote($sResult)
    If @error Then Return

    ; Simple JSON parsing
    If StringInStr($sResult, '"action":"save"') Then
        ; Extract name and email
        Local $sName = _ExtractJSONValue($sResult, "name")
        Local $sEmail = _ExtractJSONValue($sResult, "email")

        ; Save to file
        FileWrite(@ScriptDir & "\contacts.txt", $sName & "|" & $sEmail & @CRLF)

        ; Notify user
        _WebView2_ExecuteScript($g_aWebView, 'showStatus("<span style=color:green>Saved successfully!</span>")')

    ElseIf StringInStr($sResult, '"action":"cancel"') Then
        Exit
    EndIf
EndFunc

Func _ExtractJSONValue($sJSON, $sKey)
    Local $aMatch = StringRegExp($sJSON, '"' & $sKey & '":"([^"]*)"', 1)
    If IsArray($aMatch) Then Return $aMatch[0]
    Return ""
EndFunc
```

---

## Best Practices

### 1. Use Consistent Action Names

```javascript
// Good - clear, consistent naming
sendToAutoIt('file_save', data);
sendToAutoIt('file_open', data);
sendToAutoIt('edit_copy', data);

// Avoid - inconsistent
sendToAutoIt('SAVE', data);
sendToAutoIt('openFile', data);
```

### 2. Always Include Action Type

```javascript
// Good - clear structure
sendToAutoIt('update', {field: 'name', value: 'John'});

// Avoid - unclear what to do
sendToAutoIt(null, 'John');
```

### 3. Handle Errors Gracefully

```autoit
Func _CheckPendingAction()
    Local $sResult = _WebView2_ExecuteScript($g_aWebView, "getPendingAction()")

    ; Validate result
    If $sResult = "null" Or $sResult = "" Then Return

    ; Decode the string literal; a defect names its position in @extended
    $sResult = _WebView2_JsonUnquote($sResult)
    If @error Then Return

    ; Parse and handle...
EndFunc
```

### 4. Debounce Rapid Events

```javascript
var debounceTimer = null;

function onInputChange(value) {
    // Cancel previous timer
    if (debounceTimer) clearTimeout(debounceTimer);

    // Wait 300ms before sending
    debounceTimer = setTimeout(function() {
        sendToAutoIt('search', {query: value});
    }, 300);
}
```

---

## Dialogs are not messages

`alert()`, `confirm()` and `prompt()` are not a communication channel: they block the
page's script until the dialog is answered, and `window.chrome.webview.postMessage` never
fires while it waits. The runtime shows its own dialog by default, which an automation
cannot click. Answer the dialogs from AutoIt instead — one line, installed after
`_WebView2_Create()` and before the first navigation:

```autoit
_WebView2_SetScriptDialogCallback($aWebView)   ; dismiss: confirm() false, prompt() null
```

See [Script Dialogs](API-Reference.md#script-dialogs-webview2_dialogau3) for the accept
policy and the per-dialog callback.

## See Also

- [API Reference](API-Reference.md) - Function documentation
- [Examples](Examples.md) - More code examples
- [Example_WebMessage.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_WebMessage.au3) - Working JavaScript → AutoIt streaming demo
- [SQLiteManager](SQLiteManager.md) - Real-world example
