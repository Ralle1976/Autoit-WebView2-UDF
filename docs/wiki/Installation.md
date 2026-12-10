# Installation Guide

This guide covers the complete setup of the WebView2 UDF for AutoIt3.

---

## System Requirements

### Operating System

| OS | Support | Notes |
|----|---------|-------|
| Windows 11 | ✅ Full | WebView2 pre-installed |
| Windows 10 | ✅ Full | WebView2 usually pre-installed |
| Windows 8.1 | ⚠️ Runtime support ended by Microsoft | No updates or security fixes |
| Windows 7 SP1 | ⚠️ Runtime support ended by Microsoft | No updates or security fixes |
| Windows Server 2019+ | ✅ Supported | Manual Runtime install may be required |

### Software Requirements

| Component | Minimum Version | Download |
|-----------|-----------------|----------|
| AutoIt | 3.3.16.1 | [autoitscript.com](https://www.autoitscript.com/) |
| WebView2 Runtime | Latest Evergreen | [Microsoft](https://developer.microsoft.com/microsoft-edge/webview2/) |

### Disk Space

| Component | Size |
|-----------|------|
| WebView2 Runtime | ~150 MB |
| UDF Files + DLLs | ~5 MB |

---

## Step 1: Install WebView2 Runtime

### Check if Already Installed

**Windows 10/11** usually have WebView2 pre-installed. Check via:

1. Settings → Apps → Installed Apps
2. Search for "WebView2"

Or use this AutoIt code:
```autoit
#include "Include\WebView2_Runtime.au3"

If _WebView2Runtime_IsInstalled() Then
    MsgBox(64, "Info", "WebView2 Runtime v" & _WebView2Runtime_GetVersion() & " installed")
Else
    MsgBox(48, "Warning", "WebView2 Runtime not found!")
EndIf
```

### Automatic Installation (Recommended)

Use the built-in installation helper:

```autoit
#include "Include\WebView2_Runtime.au3"

If Not _WebView2Runtime_IsInstalled() Then
    If Not _WebView2Runtime_CheckAndPromptInstall() Then
        MsgBox(16, "Error", "WebView2 Runtime is required!")
        Exit
    EndIf
EndIf
```

This will:
1. Detect missing Runtime
2. Show a dialog asking to install
3. Download and run the Evergreen Bootstrapper
4. Wait for installation to complete

### Manual Installation

1. Download the Evergreen Bootstrapper:
   https://developer.microsoft.com/microsoft-edge/webview2/

2. Run with administrator privileges:
   ```batch
   MicrosoftEdgeWebview2Setup.exe /silent /install
   ```

3. Verify installation in Apps settings

---

## Step 2: Download UDF Files

### Option A: Clone Repository

```bash
git clone https://github.com/Ralle1976/Autoit-WebView2-UDF.git
```

### Option B: Download ZIP

1. Go to [Releases](https://github.com/Ralle1976/Autoit-WebView2-UDF/releases)
2. Download the latest release ZIP
3. Extract to your project folder

---

## Step 3: Copy Include Files

Copy the `Include` folder to your project:

```
YourProject/
├── Include/
│   ├── WebView2_Native.au3       # Core functions (includes the other UDF files)
│   ├── WebView2_Runtime.au3      # Runtime detection
│   ├── WebView2_Callbacks.au3    # COM callbacks
│   ├── WebView2_Events.au3       # The navigation event, registered once per instance
│   ├── WebView2_WebMessage.au3   # The message event: the queue and the callback of each instance
│   ├── WebView2_CreateHandlers.au3 # Completed handlers for creating the environment and controller
│   ├── WebView2_Notify.au3        # The window of the helper DLL, and the waits for the end of a creation
│   ├── WebView2_UserDataFolder.au3 # The look at the user data folder before a creation starts the runtime
│   ├── WebView2_COM.au3          # COM interfaces
│   ├── WebView2_Execute.au3       # Script execution
│   ├── WebView2_ScriptQueue.au3   # One completion handler per script call and the queue of their answers
│   ├── WebView2_Json.au3          # JSON string literals for script arguments and results
│   ├── WebView2_Dom.au3           # Page interaction: wait for, read, fill and click elements
│   ├── WebView2_DomScripts.au3    # The script templates WebView2_Dom.au3 sends to the page
│   ├── WebView2_Dialog.au3        # Answer JavaScript dialogs (alert, confirm, prompt)
│   ├── WebView2_NewWindow.au3     # Decide what a page's window.open() request does
│   ├── WebView2_Navigation.au3    # Decide what the top-level document's navigation does
│   ├── WebView2_FrameNavigation.au3 # Decide what the navigation of a frame does
│   ├── WebView2_Frames.au3        # The events and the table of the instances behind the frame policy
│   ├── WebView2_Reentrancy.au3    # Counts the handlers that run user code; refuses a waiting script call from inside one
│   ├── WebView2_Capture.au3       # PNG/JPEG capture of rendered content
│   ├── WebView2_Script.au3        # Script injection into every document
│   ├── WebView2Helper_x64.dll    # 64-bit helper
│   ├── WebView2Helper_x86.dll    # 32-bit helper
│   ├── WebView2Loader_x64.dll    # 64-bit loader
│   └── WebView2Loader_x86.dll    # 32-bit loader
└── YourScript.au3
```

**Important:** The correct architecture DLL is automatically selected based on your AutoIt version.
Copy the whole `Include` folder: `WebView2_Native.au3` includes the other UDF files.

The helper DLL is optional. Without it the UDF creates the control with its
AutoIt-native handlers (console: `WebView2Helper.dll not found, using fallback mode`);
measured on x64 and x86 with `Example_TwoInstances.au3 /nohelper /proof`. To run a script
without it on purpose, set `$WV2_USE_HELPER_DLL = False` after the include and before the
first `_WebView2_Create()`.

The UDF does not use a helper DLL of an earlier version: it needs the export
`WV2Helper_GetHandlerResult` of this version. The console names the file and says
`is older than this UDF, the handlers of AutoIt take over`. Update `bin/` together with
the `Include` folder.

The UDF looks for both DLLs in the folder of the script, in a `bin` folder next to it or
up to three levels above it, and in an `Include` folder next to it or one level above it,
and nowhere else: not in the system directory and not in the profile of the user, where
every program of the same user could put a DLL. A relative path that a script gives to
`_WebView2_GetLoaderDll()` counts from the folder of the script, never from the working
directory.

---

## Step 4: Verification

Run this test script to verify everything works:

```autoit
#include <GUIConstantsEx.au3>
#include "Include\WebView2_Runtime.au3"
#include "Include\WebView2_Native.au3"

; Step 1: Check Runtime
ConsoleWrite("=== WebView2 Installation Test ===" & @CRLF)

Local $sVersion = _WebView2Runtime_GetVersion()
If $sVersion <> "" Then
    ConsoleWrite("[OK] Runtime installed: v" & $sVersion & @CRLF)
Else
    ConsoleWrite("[ERROR] Runtime NOT installed!" & @CRLF)
    Exit 1
EndIf

; Step 2: Test WebView2 Creation
Local $hGUI = GUICreate("WebView2 Test", 800, 600)
GUISetState(@SW_SHOW)

Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600)
If @error Then
    ConsoleWrite("[ERROR] WebView2 creation failed: " & @error & @CRLF)
    Exit 2
Else
    ConsoleWrite("[OK] WebView2 created successfully!" & @CRLF)
EndIf

; Step 3: Test Navigation
_WebView2_Navigate($aWebView, "https://www.autoitscript.com")
ConsoleWrite("[OK] Navigation started" & @CRLF)

ConsoleWrite("=== All tests passed! ===" & @CRLF)

; Event loop
While GUIGetMsg() <> $GUI_EVENT_CLOSE
    Sleep(10)
WEnd

_WebView2_Close($aWebView)
```

### Expected Output

```
=== WebView2 Installation Test ===
[OK] Runtime installed: v119.0.2151.72
[OK] WebView2 created successfully!
[OK] Navigation started
=== All tests passed! ===
```

---

## Troubleshooting Installation

### Error 1: WebView2Loader.dll not found

**Symptoms:**
- `@error = 1` from `_WebView2_Create()`
- "DLL not found" message

**Solution:**
1. Verify that `WebView2Loader_x64.dll` (for 64-bit AutoIt) or `WebView2Loader_x86.dll`
   (for 32-bit AutoIt) is in the `Include` folder, in a `bin` folder or in the folder of
   the script. The UDF looks nowhere else: not in the system directory and not in the
   profile of the user
2. Check file permissions
3. Copy the DLL into the folder of the script if needed

### Error 2: Runtime not installed

**Symptoms:**
- `@error = 2` from `_WebView2_Create()`
- `_WebView2Runtime_IsInstalled()` returns False

**Solution:**
```autoit
_WebView2Runtime_CheckAndPromptInstall()
```

Or download manually from Microsoft.

### Error 3: Environment creation failed

**Symptoms:**
- `@error = 3` from `_WebView2_Create()`

**Possible Causes:**
- User data folder permissions
- Corrupted WebView2 installation

**Solution:**
```autoit
; Use custom user data folder
Local $sUserDataFolder = @TempDir & "\WebView2Data"
DirCreate($sUserDataFolder)
Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600, $sUserDataFolder)
```

### Error 3 or 4 from `_WebView2_Create()`

**Symptoms:**
- `@error = 3` (environment) or `4` (controller) from `_WebView2_Create()`
- `@extended = 2`: the step did not answer within 60 seconds
- Any other `@extended`: a small number (1, 3, 4, 5) names a step of the UDF that
  failed; anything else is the HRESULT of the runtime
- `@error = 4` with `@extended = 0x800700AA`: the browser process of the user data
  folder from an earlier host is still alive and refuses new creations

**Solution:**
1. A user data folder that is a file or lies below one is refused with `@error = 7`
   before the runtime starts. Any other folder the runtime cannot use answers its HRESULT
   at once. Use a folder the user can write to
2. `@extended = 2` on a machine under full load: the runtime needs up to 21 seconds for
   a step there (measured); each step waits 60 seconds
3. Use the helper DLL from `bin/` that ships with this version, for the interpreter
   (`WebView2Helper_x64.dll` or `WebView2Helper_x86.dll`). The UDF does not use an
   older one: the console says `is older than this UDF, the handlers of AutoIt take
   over`, and the script runs without the DLL
4. `@error = 6`: the script created a second instance from inside a WebView2 callback
   while the first was still being created. Create instances one after the other
5. `@extended = 0x800700AA`: the runtime can refuse a start for up to a minute after a
   crash. The call answers at once, so wait and create again ("Error 3 or 4" in
   [Troubleshooting](Troubleshooting.md))

---

## Next Steps

- [Quick Start](Quick-Start.md) - Create your first WebView2 application
- [API Reference](API-Reference.md) - Explore all available functions
- [Examples](Examples.md) - Learn from code examples
