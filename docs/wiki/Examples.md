# Examples

Practical code examples for common WebView2 use cases.

---

## Basic Examples

### Verify Your Installation (Live Smoke)

Non-interactive: checks that a data folder below a file is refused at once, that a
creation the runtime refuses answers with the HRESULT of the runtime at once, renders a
demo page, proves the JavaScript bridge in
both directions, checks `_WebView2_SetFocus` (via `document.hasFocus()`),
`_WebView2_GetVersion`, captures PNG/JPEG and writes `report.txt` plus
screenshots into an output directory. `Exit 0` only when every check passed.
It runs on the x86 interpreter too; `/nohelper` repeats every check without
`WebView2Helper.dll`.

```bash
AutoIt3_x64.exe Examples\Example_LiveSmoke.au3 C:\my-smoke-output
```

Rendered proof from an actual run (Runtime 158.0.4370.61, x64, helper DLL on):

![Live smoke proof](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/docs/wiki/assets/livesmoke-proof.png)

The page lists the twelve checks that ran before the capture; the console output and
`report.txt` list all 16, among them the four checks of the capture itself (PNG, JPEG
and their magic bytes).

---

### A Forged Creation Message

A creation step ends with a window message, and any process of the same user can post
that message. This example starts a second process that posts both messages of a
creation — with a pointer of its own (`0x1234`) and a result code of its own — while a
refused and a real creation run. A counting procedure in front of the procedure of the
UDF watches what arrives and what the UDF kept right after handling it: the creations
end with the result of the runtime, and the UDF keeps nothing of the forged numbers
(11 checks, `Exit 0` only when every check passed). It runs on the x86 interpreter
too; `/nohelper` repeats every check without `WebView2Helper.dll`, and `/variant N`
posts one of the four kinds of message alone.

```bash
AutoIt3_x64.exe Examples\Example_CreationMessage.au3 C:\my-creation-output
```

The second process is `Examples\includes\CreationMessage_Forger.au3`; the example
starts it itself, and `forger-report.txt` in the output directory lists what it posted.

---

### Minimal Browser

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"
#include "Include\WebView2_Runtime.au3"

If Not _WebView2Runtime_IsInstalled() Then
    _WebView2Runtime_CheckAndPromptInstall()
EndIf

Local $hGUI = GUICreate("Minimal Browser", 1024, 768)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 0, 1024, 768)
_WebView2_Navigate($aWebView, "https://www.autoitscript.com")

While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
```

---

### Display Local HTML

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"

Local $hGUI = GUICreate("Local HTML", 800, 600)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600)

; HTML as string
Local $sHTML = '<!DOCTYPE html>' & @CRLF
$sHTML &= '<html><head><style>'
$sHTML &= 'body { font-family: Arial; background: #1a1a2e; color: #eee; padding: 40px; }'
$sHTML &= 'h1 { color: #0f9; }'
$sHTML &= '</style></head><body>'
$sHTML &= '<h1>Hello from AutoIt!</h1>'
$sHTML &= '<p>This HTML was generated in AutoIt and displayed in WebView2.</p>'
$sHTML &= '</body></html>'

_WebView2_NavigateToString($aWebView, $sHTML)

While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
```

---

### Resizable WebView2

```autoit
#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include "Include\WebView2_Native.au3"

Global $g_aWebView, $g_hGUI

$g_hGUI = GUICreate("Resizable Browser", 1024, 768, -1, -1, BitOR($WS_SIZEBOX, $WS_MAXIMIZEBOX, $WS_MINIMIZEBOX))
GUISetState(@SW_SHOW)

$g_aWebView = _WebView2_Create($g_hGUI, 0, 0, 1024, 768)
_WebView2_Navigate($g_aWebView, "https://www.google.com")

GUIRegisterMsg($WM_SIZE, "_WM_SIZE")

While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($g_aWebView)

Func _WM_SIZE($hWnd, $iMsg, $wParam, $lParam)
    If $hWnd = $g_hGUI Then
        Local $iWidth = BitAND($lParam, 0xFFFF)
        Local $iHeight = BitShift($lParam, 16)
        _WebView2_SetBounds($g_aWebView, 0, 0, $iWidth, $iHeight)
    EndIf
    Return $GUI_RUNDEFMSG
EndFunc
```

---

## JavaScript Integration

### Execute JavaScript and Get Results

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"

Local $hGUI = GUICreate("JS Examples", 800, 600)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600)
_WebView2_Navigate($aWebView, "https://www.example.com")

Sleep(2000)  ; Wait for page to load

; Get document title
Local $sTitle = _WebView2_ExecuteScript($aWebView, "document.title")
If Not @error Then $sTitle = _WebView2_JsonUnquote($sTitle)   ; text arrives as a string literal
ConsoleWrite("Title: " & $sTitle & @CRLF)

; Get current URL
Local $sURL = _WebView2_ExecuteScript($aWebView, "window.location.href")
If Not @error Then $sURL = _WebView2_JsonUnquote($sURL)
ConsoleWrite("URL: " & $sURL & @CRLF)

; Count all links (a number needs no decoding)
Local $sLinkCount = _WebView2_ExecuteScript($aWebView, "document.querySelectorAll('a').length")
ConsoleWrite("Links: " & $sLinkCount & @CRLF)

; Get all link texts
Local $sLinks = _WebView2_ExecuteScript($aWebView, _
    "Array.from(document.querySelectorAll('a')).map(a => a.textContent).join(', ')")
If Not @error Then $sLinks = _WebView2_JsonUnquote($sLinks)
ConsoleWrite("Link texts: " & $sLinks & @CRLF)

While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
```

---

### Manipulate DOM

```autoit
; After page loads...

; Change background color
_WebView2_ExecuteScript($aWebView, "document.body.style.backgroundColor = '#333'")

; Add custom CSS
Local $sCSS = "* { font-family: 'Comic Sans MS' !important; }"
_WebView2_ExecuteScript($aWebView, _
    "var style = document.createElement('style');" & _
    "style.textContent = '" & $sCSS & "';" & _
    "document.head.appendChild(style)")

; Hide all images
_WebView2_ExecuteScript($aWebView, _
    "document.querySelectorAll('img').forEach(i => i.style.display = 'none')")

; Add a banner at the top
_WebView2_ExecuteScript($aWebView, _
    "var banner = document.createElement('div');" & _
    "banner.style = 'background: red; color: white; padding: 10px; text-align: center';" & _
    "banner.textContent = 'Added by AutoIt!';" & _
    "document.body.insertBefore(banner, document.body.firstChild)")
```

---

## Forms and User Input

### Fill and Read a Form (Page Interaction)

The page needs no script of its own: `WebView2_Dom.au3` waits for an element, sets its
value the way typing does, clicks and reads back.

```autoit
; $aWebView created as above, the page loading

; Wait for the form, fill it, send it
_WebView2_WaitForElement($aWebView, "#username", 10000)
_WebView2_SetElementValue($aWebView, "#username", 'O"Brien \ Admin')
_WebView2_SetElementValue($aWebView, "#country", "DE")
_WebView2_ClickElement($aWebView, "#newsletter")       ; tick a checkbox: click it
_WebView2_ClickElement($aWebView, "button[onclick='submitForm()']")

; Read what the page holds
Local $sEmail = _WebView2_GetElementValue($aWebView, "#email")
Local $bTicked = (_WebView2_GetElementProperty($aWebView, "#newsletter", "checked") = "true")
```

A call that fails says why: `@error = 4` when no element matches the selector, `@error = 5`
when the element refuses (disabled, a file input, a value the browser does not take as
given). See the [API Reference](API-Reference.md#page-interaction-webview2_domau3).

A complete runnable demo with its own proof is
[Examples/Example_PageInteraction.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_PageInteraction.au3):

```bash
AutoIt3_x64.exe Examples\Example_PageInteraction.au3 /proof C:\my-page-output
```

It fills a registration form, reads it back and runs 121 checks — value, events, refused
values, a late answer, a blocked page, two on the picture — and writes `report.txt` and
`pageinteraction.png`. `Exit 0` only when every check passed.

---

### Answer Page Dialogs

A page that calls `confirm()` before it submits waits for an answer. The runtime shows its
own dialog by default, so an automation hangs. Install the policy after `_WebView2_Create()`
and before the first navigation:

```autoit
$aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
_WebView2_SetScriptDialogCallback($aWebView)          ; dismiss every dialog
; _WebView2_SetScriptDialogCallback($aWebView, True)  ; or accept every dialog
_WebView2_Navigate($aWebView, "https://example.com/order")
```

To decide per dialog, name a function. It receives kind, message, address and default text
and returns `True` (accept), `False` (dismiss) or a text (accept as the prompt result):

```autoit
Func _OnDialog($sKind, $sMessage, $sUri, $sDefaultText)
    If $sKind = "prompt" Then Return "Ada"
    If $sKind = "confirm" And $sMessage = "Place order?" Then Return True
    Return False
EndFunc

_WebView2_SetScriptDialogCallback($aWebView, "_OnDialog")
```

The runnable demo shows all three policies:

```bash
AutoIt3_x64.exe Examples\Example_ScriptDialogs.au3 /proof C:\my-dialog-output
```

It writes `report.txt` and `scriptdialogs.png` and runs 51 live checks — dismiss, accept,
per-dialog decision, a hostile message, a dialog during a wait. `Exit 0` only when every
check passed.

![Script dialogs proof](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/docs/wiki/assets/scriptdialogs-proof.png)

It is taken before the two checks of the capture itself, so it counts 49 of the 51.

---

### Form Data Extraction

HTML file (`form.html`):
```html
<!DOCTYPE html>
<html>
<head><title>Form Example</title></head>
<body>
    <h1>Registration Form</h1>
    <form id="regForm">
        <input type="text" id="username" placeholder="Username"><br><br>
        <input type="email" id="email" placeholder="Email"><br><br>
        <select id="country">
            <option value="DE">Germany</option>
            <option value="AT">Austria</option>
            <option value="CH">Switzerland</option>
        </select><br><br>
        <input type="checkbox" id="newsletter"> Subscribe to newsletter<br><br>
        <button type="button" onclick="submitForm()">Submit</button>
    </form>
    <script>
        var pendingAction = null;

        function submitForm() {
            var data = {
                username: document.getElementById('username').value,
                email: document.getElementById('email').value,
                country: document.getElementById('country').value,
                newsletter: document.getElementById('newsletter').checked
            };
            pendingAction = JSON.stringify({action: 'submit', data: data});
        }

        function getPendingAction() {
            var a = pendingAction;
            pendingAction = null;
            return a;
        }

        function showResult(msg) {
            alert(msg);
        }
    </script>
</body>
</html>
```

AutoIt:
```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"

Global $g_aWebView, $g_iLastPoll

Local $hGUI = GUICreate("Form Example", 600, 500)
GUISetState(@SW_SHOW)

$g_aWebView = _WebView2_Create($hGUI, 0, 0, 600, 500)
_WebView2_Navigate($g_aWebView, "file:///" & @ScriptDir & "/form.html")

$g_iLastPoll = TimerInit()

While GUIGetMsg() <> $GUI_EVENT_CLOSE
    If TimerDiff($g_iLastPoll) > 100 Then
        $g_iLastPoll = TimerInit()
        _CheckAction()
    EndIf
    Sleep(10)
WEnd

_WebView2_Close($g_aWebView)

Func _CheckAction()
    Local $sResult = _WebView2_ExecuteScript($g_aWebView, "getPendingAction()")
    If $sResult = "null" Or $sResult = "" Then Return

    ; The page returns a JSON text, which arrives as a string literal: decode it
    $sResult = _WebView2_JsonUnquote($sResult)
    If @error Then Return

    ; Parse JSON (simplified)
    If StringInStr($sResult, '"action":"submit"') Then
        Local $sUsername = StringRegExpReplace($sResult, '.*"username":"([^"]*)".*', '$1')
        Local $sEmail = StringRegExpReplace($sResult, '.*"email":"([^"]*)".*', '$1')

        ConsoleWrite("Registration: " & $sUsername & " / " & $sEmail & @CRLF)

        ; Save to file
        FileWrite(@ScriptDir & "\registrations.txt", $sUsername & "|" & $sEmail & @CRLF)

        ; Confirm to user
        _WebView2_ExecuteScript($g_aWebView, "showResult('Registration successful!')")
    EndIf
EndFunc
```

---

## DevTools Integration

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"

Local $hGUI = GUICreate("DevTools Demo", 1200, 800)
Local $btnDevTools = GUICtrlCreateButton("Open DevTools (F12)", 10, 10, 150, 30)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 50, 1200, 750)
_WebView2_Navigate($aWebView, "https://www.example.com")

Local $hAccel = _CreateAccelerators()
GUISetAccelerators($hAccel)

While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop
        Case $btnDevTools
            _WebView2_OpenDevTools($aWebView)
    EndSwitch
    Sleep(10)
WEnd

_WebView2_Close($aWebView)

Func _CreateAccelerators()
    Local $aAccel[1][2] = [ ["{F12}", $btnDevTools] ]
    Return $aAccel
EndFunc
```

---

## Multiple WebView2 Instances

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Native.au3"

; Create main window with two panes
Local $hGUI = GUICreate("Dual Browser", 1400, 700)
GUISetState(@SW_SHOW)

; Left WebView2 (separate user data folder)
Local $aWebView1 = _WebView2_Create($hGUI, 0, 0, 695, 700, @TempDir & "\WebView2_Left")
_WebView2_Navigate($aWebView1, "https://www.google.com")

; Right WebView2 (separate user data folder)
Local $aWebView2 = _WebView2_Create($hGUI, 705, 0, 695, 700, @TempDir & "\WebView2_Right")
_WebView2_Navigate($aWebView2, "https://www.bing.com")

While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($aWebView1)
_WebView2_Close($aWebView2)
```

Each `_WebView2_Create()` returns its own array, and the UDF keeps its events, callbacks
and queues per instance — switching between the two does not make a callback fire twice:

| Belongs to the instance | Consequence |
|-------------------------|-------------|
| The navigation callback and the completion flag of a navigation | `_WebView2_WaitForNavigation()` waits for the instance it is given; each instance can call a function of its own |
| The message callback and the message queue | `_WebView2_PollWebMessage()` returns the messages of the instance it is given; each instance can call a function of its own |
| The script dialog event | A dialog of one control reaches the host exactly once |

One thing belongs to the whole process: the dialog policy of
`_WebView2_SetScriptDialogCallback()`. The last policy set wins for every instance, and
its callback receives the kind, message, address and default text of a dialog — not the
instance that showed it.

A runnable round with both controls — navigate, post a message from each, open a dialog
from each, navigate again — is [Examples/Example_TwoInstances.au3](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/Examples/Example_TwoInstances.au3).
It loads one page into each control and counts what the host received:

```bash
AutoIt3_x64.exe Examples\Example_TwoInstances.au3 /proof C:\my-two-output
```

It writes `report.txt` and `twoinstances.png` and runs 82 live checks on the x86 and the
x64 interpreter; `/nohelper` repeats the round without `WebView2Helper.dll` and adds one
check (83). `Exit 0` only when every check passed.

![Two instances proof](https://raw.githubusercontent.com/Ralle1976/Autoit-WebView2-UDF/main/docs/wiki/assets/twoinstances-proof.png)

It is taken before the two checks of the capture itself, so it counts 80 of the 82.

---

## See Also

- [Quick Start](Quick-Start.md) - Getting started guide
- [API Reference](API-Reference.md) - Complete function list
- [JavaScript Communication](JavaScript-Communication.md) - JS ↔ AutoIt patterns
- [SQLiteManager](SQLiteManager.md) - Full application example
