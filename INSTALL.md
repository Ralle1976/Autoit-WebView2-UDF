# WebView2 UDF - Installation Guide

This guide covers the setup of the WebView2 UDF for AutoIt3 using the native COM implementation.

## System Requirements

**Operating System:**
- Windows 10/11 recommended (WebView2 Runtime pre-installed; Microsoft has ended
  WebView2 Runtime support for Windows 7/8/8.1 and Windows Server 2008 R2)
- Windows Server 2016 or later

**AutoIt:**
- AutoIt v3.3.16.1 or higher
- Download: https://www.autoitscript.com/

**Disk Space:**
- ~150 MB for WebView2 Runtime (Evergreen)
- ~5 MB for UDF files and DLLs

## Installation Steps

### Step 1: Install WebView2 Runtime

**Automatic Installation (Recommended):**

```autoit
#include "Include\WebView2_Runtime.au3"

If Not _WebView2Runtime_IsInstalled() Then
    If Not _WebView2Runtime_CheckAndPromptInstall() Then
        MsgBox(16, "Error", "WebView2 Runtime is required!")
        Exit
    EndIf
EndIf
```

**Manual Installation:**

1. Check if already installed (Windows 10/11 usually have it pre-installed)
2. Download Evergreen Bootstrapper from: https://developer.microsoft.com/microsoft-edge/webview2/
3. Install silently:
   ```batch
   MicrosoftEdgeWebview2Setup.exe /silent /install
   ```

### Step 2: Copy UDF Files

Copy the `Include/` and `bin/` folders to your project:

```
Include/
    WebView2_Native.au3          ; Native COM implementation (includes the other UDF files)
    WebView2_Runtime.au3         ; Runtime detection/installation
    WebView2_Callbacks.au3       ; COM callback handlers
    WebView2_Events.au3          ; Registers the shared navigation event once per instance
    WebView2_WebMessage.au3      ; The message event: the queue and the callback of each instance, and the source of a message
    WebView2_CreateHandlers.au3  ; Completed handlers for creating the environment and controller
    WebView2_Notify.au3          ; The window of the helper DLL, and the waits for the end of a creation
    WebView2_UserDataFolder.au3  ; The look at the user data folder before a creation starts the runtime
    WebView2_COM.au3             ; COM interface definitions
    WebView2_Execute.au3         ; Script execution
    WebView2_ScriptQueue.au3     ; One completion handler per script call and the queue of their answers
    WebView2_Json.au3            ; JSON string literals for script arguments and results
    WebView2_Dom.au3             ; Page interaction: wait for, read, fill and click elements
    WebView2_DomScripts.au3      ; The script templates WebView2_Dom.au3 sends to the page
    WebView2_Dialog.au3          ; Answer JavaScript dialogs (alert, confirm, prompt)
    WebView2_NewWindow.au3       ; Decide what a page's window.open() request does
    WebView2_Navigation.au3      ; Decide what the top-level document's navigation does
    WebView2_FrameNavigation.au3 ; Decide what the navigation of a frame does
    WebView2_Frames.au3          ; The events and the table of the instances behind the frame policy
    WebView2_Reentrancy.au3      ; Counts the handlers that run user code; refuses a waiting script call from inside one
    WebView2_Script.au3          ; Script injection into every document
    WebView2_Capture.au3         ; PNG/JPEG capture of rendered content

bin/
    WebView2Helper.dll        ; Helper DLL (default)
    WebView2Helper_x64.dll    ; Helper DLL (64-bit)
    WebView2Helper_x86.dll    ; Helper DLL (32-bit)
    WebView2Loader.dll        ; Microsoft loader (default)
    WebView2Loader_x64.dll    ; Microsoft loader (64-bit)
    WebView2Loader_x86.dll    ; Microsoft loader (32-bit)
```

**Include files:** copy the whole `Include/` folder. `WebView2_Native.au3` includes the other UDF files by relative path, so `#include "Include\WebView2_Native.au3"` is all a script needs.

**Important:** The correct architecture DLL (x86 or x64) is automatically selected based on your AutoIt version.

The UDF looks for the DLLs in the script directory, in a `bin` folder next to the script or up to three levels above it, and in an `Include` folder next to the script or one level above it - and nowhere else: not in the system directory and not in the profile of the user, where every program of the same user could put a DLL. Files without the `_x86`/`_x64` suffix are accepted as a fallback. A relative path that a script gives to `_WebView2_GetLoaderDll()` counts from the script directory, never from the working directory.

### Step 3: Verification

Run this test script:

```autoit
#include "Include\WebView2_Runtime.au3"
#include "Include\WebView2_Native.au3"
#include <GUIConstantsEx.au3>

; Check Runtime
Local $sVersion = _WebView2Runtime_GetVersion()
If $sVersion <> "" Then
    ConsoleWrite("Runtime installed: v" & $sVersion & @CRLF)
Else
    ConsoleWrite("Runtime NOT installed!" & @CRLF)
    Exit
EndIf

; Test WebView2 creation
Local $hGUI = GUICreate("WebView2 Test", 800, 600)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600)
If @error Then
    MsgBox(16, "Error", "Failed to create WebView2: " & @error)
    Exit
Else
    ConsoleWrite("WebView2 created successfully!" & @CRLF)
    _WebView2_Navigate($aWebView, "https://www.autoitscript.com")
EndIf

While GUIGetMsg() <> -3
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
```

For a check that proves itself, run one of the self-verifying examples (exit code 0 only when every check passed; see "Verify Your Installation" in the README):

```batch
AutoIt3_x64.exe Examples\Example_LiveSmoke.au3 C:\my-smoke-output
AutoIt3_x64.exe Examples\Example_PageInteraction.au3 /proof C:\my-page-output
```

## Troubleshooting

### WebView2 Runtime not installed

**Symptom:** Error 2 when calling `_WebView2_Create()`

**Solution:**
```autoit
_WebView2Runtime_CheckAndPromptInstall()
```

Or download manually from Microsoft: https://developer.microsoft.com/microsoft-edge/webview2/

### WebView2Loader.dll not found

**Symptom:** Error 1 when calling `_WebView2_Create()`

**Solution:**
- Verify WebView2Loader_x64.dll or WebView2Loader_x86.dll exists in one of the search locations from Step 2 (`bin/`, `Include/`, or script directory)
- Check that the architecture matches your AutoIt version (x86 or x64)
- Copy the correct DLL to your script directory, `Include/`, or `bin/` folder

### WebView2Helper.dll not found

**Symptom:** Console shows `WebView2Helper.dll not found, using fallback mode`, or it names a file and says `is older than this UDF, the handlers of AutoIt take over`; `_WebView2_Create()` can fail with `@error = 4` and the debug line `CreateCoreWebView2Controller failed: 0x802A000C`. Callbacks, script execution, navigation waits, capture and page interaction work without the helper DLL.

**Solution:**
- Verify `WebView2Helper_x64.dll` or `WebView2Helper_x86.dll` is in one of the search locations from Step 2
- Check that the architecture matches your AutoIt version (x86 or x64)
- An older helper DLL is not used: update `bin/` together with the `Include` folder
- The helper DLL depends on the Visual C++ 2015-2022 Redistributable (`VCRUNTIME140.dll`); install the variant matching your DLL architecture

### Error 3 or 4 from `_WebView2_Create()`

**Symptom:** `@error = 3` (environment) or `4` (controller). `@extended = 2` means the
step did not answer within 60 seconds; a small number (1, 3, 4, 5) names a step of the
UDF that failed; anything else is the HRESULT of the runtime

**Solutions:**
- A user data folder that is a file or lies below one is refused with `@error = 7`
  before the runtime starts — use a folder the user can write to. Any other folder the
  runtime cannot use answers its HRESULT at once
- On a machine under full load the runtime needs up to 21 seconds for one step
  (measured); each step waits 60 seconds
- Use the helper DLL from `bin/` of this version, matching your AutoIt version (x86
  or x64). The UDF does not use an older one: the console says `is older than this
  UDF, the handlers of AutoIt take over`
- `@error = 6`: do not call `_WebView2_Create()` from inside a WebView2 callback
  while another creation is waiting — create instances one after the other
- `@error = 4` with `@extended = 0x800700AA`: the browser process of the user data
  folder from an earlier host is still alive and refuses new creations, for up to a
  minute after a crash. The call answers at once — wait and create again (see
  [Troubleshooting](docs/wiki/Troubleshooting.md))

### JavaScript communication fails

**Symptom:** `_WebView2_ExecuteScript()` returns empty or null

**Solution:** Use polling-based pattern:

**JavaScript:**
```javascript
var pendingAction = null;

function getPendingAction() {
    var action = pendingAction;
    pendingAction = null;
    return action;
}
```

**AutoIt:**
```autoit
; In event loop
Local $sResult = _WebView2_ExecuteScript($aWebView, "getPendingAction()")
If $sResult <> "null" And $sResult <> "" Then
    ; The page returned a JSON text, which arrived as a string literal: decode it
    $sResult = _WebView2_JsonUnquote($sResult)
    If Not @error Then
        ; Process result
    EndIf
EndIf
```

A result that is text arrives as a JSON string literal, quotes included; decode it with `_WebView2_JsonUnquote()`. To read, fill or click a single element, use the page interaction functions (`_WebView2_WaitForElement`, `_WebView2_GetElementText`, `_WebView2_SetElementValue`) instead of a page script. See "Working with page elements" in the README.

### Modern website doesn't render

**Symptom:** Website shows compatibility errors or blank page

**Solution:**
- Verify WebView2 Runtime is up-to-date
- Check if website requires specific browser features
- Enable DevTools to inspect console errors: `_WebView2_OpenDevTools($aWebView)`

### Environment creation fails

**Symptom:** Error 3 from `_WebView2_Create()`

**Possible causes:**
- User data folder permissions
- Corrupted WebView2 installation

**Solution:**
```autoit
; Specify custom user data folder with write permissions
Local $sUserDataFolder = @TempDir & "\WebView2Data"
DirCreate($sUserDataFolder)
Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600, $sUserDataFolder)
```

## Deployment Checklist

When distributing your application:

- [ ] Include WebView2_Native.au3 (it includes the other UDF files by relative path) and WebView2_Runtime.au3
- [ ] Include WebView2Loader_x64.dll and WebView2Loader_x86.dll
- [ ] Include WebView2Helper_x64.dll and WebView2Helper_x86.dll
- [ ] Visual C++ 2015-2022 Redistributable installed on target machine (the helper DLLs need `VCRUNTIME140.dll`)
- [ ] Add Runtime check on application startup
- [ ] Test on Windows 10 and 11
- [ ] Handle missing Runtime gracefully
- [ ] Verify user data folder has write permissions

## Advanced Configuration

### Custom User Data Folder

```autoit
; Use custom folder for browser data (cookies, cache, etc.)
Local $sUserDataFolder = @AppDataDir & "\MyApp\WebView2"
Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600, $sUserDataFolder)
```

### Multiple WebView2 Instances

```autoit
; Create multiple instances with separate user data
Local $aWebView1 = _WebView2_Create($hGUI1, 0, 0, 800, 600, @AppDataDir & "\App1")
Local $aWebView2 = _WebView2_Create($hGUI2, 0, 0, 800, 600, @AppDataDir & "\App2")
```

### Disable Runtime Check

```autoit
; Skip runtime check (for controlled environments)
Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600, Default, False)
```

### Rebuilding the Helper DLL

The prebuilt `WebView2Helper_x86.dll` and `WebView2Helper_x64.dll` in `bin/` are built from `src\WebView2Helper.c`. Rebuilding requires Visual Studio 2019 or 2022 with C++ build tools and CMake:

```batch
src\build_helper.bat
```

The script writes both DLLs to `bin\` (and copies them to `Include\` and `Examples\`; only `bin\` copies are tracked by git). `src\compile_helper.bat` builds a single architecture from a Visual Studio Developer Command Prompt instead. When modifying `src\WebView2Helper.c`, commit the rebuilt DLLs in `bin\` together with it.

## Resources

**Microsoft:**
- WebView2 Homepage: https://developer.microsoft.com/microsoft-edge/webview2/
- Documentation: https://learn.microsoft.com/microsoft-edge/webview2/
- Release Notes: https://developer.microsoft.com/microsoft-edge/webview2/releasenotes

**AutoIt Community:**
- Forums: https://www.autoitscript.com/forum/
- Documentation: https://www.autoitscript.com/autoit3/docs/

## Version Compatibility

| Component | Version | Notes |
|-----------|---------|-------|
| AutoIt | 3.3.16.1+ | Required |
| WebView2 Runtime | Latest Evergreen | Auto-updates, backward compatible |
| Windows | 10 and 11 | No WebView2 Runtime support for Windows 7/8/8.1 and Server 2008 R2 |
| WebView2Loader.dll | From Microsoft WebView2 SDK | Included in package |
