# Troubleshooting

Solutions for common WebView2 UDF issues.

---

## Installation Issues

### WebView2Loader.dll not found (Error 1)

**Symptoms:**
- `@error = 1` when calling `_WebView2_Create()`
- "DLL not found" error

**Causes:**
- DLL files missing from the `Include` folder
- Wrong architecture (x86 vs x64)
- The DLL is in the system directory or in the profile of the user: the UDF does not
  look there any more (see the migration note in the `CHANGELOG.md`)

**Solutions:**

1. Verify DLLs exist:
   ```
   Include/
   ├── WebView2Loader_x64.dll
   ├── WebView2Loader_x86.dll
   ├── WebView2Helper_x64.dll
   └── WebView2Helper_x86.dll
   ```

2. Check AutoIt architecture:
   ```autoit
   If @AutoItX64 Then
       ConsoleWrite("Using 64-bit AutoIt" & @CRLF)
   Else
       ConsoleWrite("Using 32-bit AutoIt" & @CRLF)
   EndIf
   ```

3. Copy the DLLs into the folder of the script, or into a `bin` or `Include` folder
   there. The UDF looks in the folder of the script, in a `bin` folder next to it or up
   to three levels above it and in an `Include` folder next to it or one level above it,
   and nowhere else: not in the system directory and not in the profile of the user
4. A path that the script gives to `_WebView2_GetLoaderDll()` counts from the folder of
   the script when it is relative, never from the working directory. The console says
   `is not there (a relative path counts from the folder of the script)` when it leads
   nowhere

---

### WebView2 creation fails with HRESULT 0x802A000C when WebView2Helper.dll is missing

**Symptoms:**
- Console debug shows `WebView2Helper.dll not found, using fallback mode`
- `_WebView2_Create()` returns @error 4 and the debug line
  `CreateCoreWebView2Controller failed: 0x802A000C`

**Cause:**
- Before the fix in the CHANGELOG: on x64, the AutoIt completed handlers of the
  helper-free path did not keep the environment and the controller, and the runtime
  released the environment when the callback returned. The handlers now hold a
  reference of their own. Measured without the helper DLL on x64 and x86 with
  `Example_TwoInstances.au3 /nohelper /proof` (83 checks each, Runtime 158.0.4370.61,
  one machine).

**Solution:**
- If the line still appears on your machine, keep `WebView2Helper.dll` (plus the
  `WebView2Helper_x86/_x64.dll` variants) next to `WebView2Loader.dll` — the
  `bin\extract_dll.bat` script extracts all of them. Navigation wait
  (`_WebView2_WaitForNavigation`, `_WebView2_NavigateAndWait`) and
  `_WebView2_CapturePreview` work through the AutoIt-native handlers regardless of the
  helper DLL.
- To run a script without the helper DLL on purpose, set `$WV2_USE_HELPER_DLL = False`
  after the include and before the first `_WebView2_Create()`.

---

### WebView2 Runtime not installed (Error 2)

**Symptoms:**
- `@error = 2` when calling `_WebView2_Create()`
- `_WebView2Runtime_IsInstalled()` returns False

**Solutions:**

1. **Automatic installation:**
   ```autoit
   If Not _WebView2Runtime_IsInstalled() Then
       _WebView2Runtime_CheckAndPromptInstall()
   EndIf
   ```

2. **Manual installation:**
   - Download from: https://developer.microsoft.com/microsoft-edge/webview2/
   - Run: `MicrosoftEdgeWebview2Setup.exe /silent /install`

3. **Verify installation:**
   - Windows Settings → Apps → Search "WebView2"

---

### Environment creation failed (Error 3)

**Symptoms:**
- `@error = 3` when calling `_WebView2_Create()`

**Causes:**
- User data folder permissions
- Corrupted WebView2 installation
- Antivirus blocking

**Solutions:**

1. **Use custom user data folder:**
   ```autoit
   Local $sUserData = @TempDir & "\WebView2Data"
   DirCreate($sUserData)
   Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600, $sUserData)
   ```

2. **Run as administrator** (for testing)

3. **Check antivirus** - Add exclusion for your script folder

4. **Reinstall WebView2 Runtime:**
   ```batch
   MicrosoftEdgeWebview2Setup.exe /uninstall
   MicrosoftEdgeWebview2Setup.exe /install
   ```

---

### Error 3 or 4 from `_WebView2_Create()`

**Symptoms:**
- `@error = 3` (environment) or `4` (controller) from `_WebView2_Create()`
- `@extended = 2`: the step did not answer within 60 seconds
- Any other `@extended`: a small number (1, 3, 4, 5) names a step of the UDF that
  failed; anything else is the HRESULT of the runtime
- `@error = 4` with `@extended = 0x800700AA`: the browser process of the user data
  folder from an earlier host is still alive and refuses new creations

**Solutions:**

1. **A user data folder that is a file or lies below one** is refused with `@error = 7`
   before the runtime starts. Any other folder the runtime cannot use answers its HRESULT
   at once. Use a folder the user can write to; the next creation works without
   restarting the script.

2. **`@extended = 2` on a busy machine:** each step waits 60 seconds, and under full
   load the runtime needed up to 21 seconds for one step (measured). Close what keeps
   the processor busy.

3. **A helper DLL of an earlier version:** the UDF does not use it, because it needs
   the export `WV2Helper_GetHandlerResult` of this version. The console names the file
   and says `is older than this UDF, the handlers of AutoIt take over`; the script runs
   with the AutoIt-native handlers. Use the DLL from `bin/` of this version that
   matches the interpreter (`WebView2Helper_x64.dll` or `WebView2Helper_x86.dll`), and
   update `bin/` together with the `Include` folder.

4. **`@error = 6`:** the script called `_WebView2_Create()` from inside a WebView2
   callback while another creation was waiting. Create instances one after the other.

5. **`@extended = 0x800700AA`:** the browser process of the user data folder from an
   earlier host is still alive, and while it lives it refuses every new creation in the
   folder (measured on Runtime 158.0.4370.61: in two runs after a host that had run for
   a minute, nine starts from 1 s to 49 s were refused and the start at 55 s was free).
   The call answers within half a second, so wait and create again: a loop with a pause
   of a few seconds costs nothing. Which end leaves the process behind was not isolated.
   In the runs of this version it stayed after a shell tool ended the host by a signal
   (`timeout`). It ended with the host, and the next start was free at once, after
   `taskkill /F` (six runs: a quiet page, 3 000 unanswered requests and an aborted
   soak, on x64 and x86), after the script's own end, after a fatal script error and
   after an access violation. Handle the code instead of relying on either. Programs
   that use the default folder `@AppDataDir & "\WebView2UDF"` share that browser
   process, so the refused start can belong to a program that did not crash (see
   `SECURITY.md`).

---

## Runtime Issues

### Page doesn't load

**Symptoms:**
- Blank WebView2 control
- No error but no content

**Solutions:**

1. **Check URL format:**
   ```autoit
   ; Correct
   _WebView2_Navigate($aWebView, "https://www.example.com")

   ; For local files (note the three slashes)
   _WebView2_Navigate($aWebView, "file:///" & @ScriptDir & "/index.html")
   ```

2. **Wait for navigation to complete:**
   ```autoit
   _WebView2_Navigate($aWebView, "https://example.com")
   Sleep(2000)  ; Give time to load
   ```

3. **Check for JavaScript errors:**
   ```autoit
   _WebView2_OpenDevTools($aWebView)  ; Press F12
   ```

---

### JavaScript execution returns empty/null

**Symptoms:**
- `_WebView2_ExecuteScript()` returns "null" or ""
- Expected data not received

**Causes:**
- Page not fully loaded
- JavaScript error
- Wrong function name

**Solutions:**

1. **Wait for page load:**
   ```autoit
   _WebView2_Navigate($aWebView, $sURL)
   Sleep(2000)  ; Wait for load

   ; Or check document.readyState
   Local $sState = ""
   While $sState <> '"complete"'
       $sState = _WebView2_ExecuteScript($aWebView, "document.readyState")
       Sleep(100)
   WEnd
   ```

2. **Verify function exists:**
   ```autoit
   Local $sCheck = _WebView2_ExecuteScript($aWebView, "typeof myFunction")
   If $sCheck = '"undefined"' Then
       ConsoleWrite("Function not found!" & @CRLF)
   EndIf
   ```

3. **Use try-catch in JavaScript:**
   ```javascript
   function safeGetData() {
       try {
           return JSON.stringify(myData);
       } catch(e) {
           return JSON.stringify({error: e.message});
       }
   }
   ```

---

### ExecuteScript returns empty with @error = 4

**Symptoms:**
- `_WebView2_ExecuteScript()` returns "" and sets `@error = 4`
- A page interaction function answers `@error = 4` with `@extended = 0x80010001`

**Causes:**
- `@extended = 0`: the timeout ran out. The script keeps running in the page. Its answer
  arrives in the request of the call that timed out and is dropped there - it can never
  become the result of a later call
- `@extended = 0x80010001`: the call came from inside a callback of the UDF (a message,
  navigation, policy, dialog or script callback). No answer can arrive while a callback
  runs, so the call was refused at once instead of waiting, and the console got one line
- Any other value: the page reported a failure for the script; the value is its HRESULT

**Solutions:**

1. **Keep scripts short**, or give the call more time:
   ```autoit
   Local $sReport = _WebView2_ExecuteScript($aWebView, "buildReport()", 30000)
   ```

2. **Do not wait for the page inside a callback** - start an asynchronous call and read
   the answer in its own callback:
   ```autoit
   Func _OnWebMessage($sMessage, $sSource)
       ; _WebView2_ExecuteScript($aWebView, "...") is refused here
       _WebView2_ExecuteScriptAsync($aWebView, "save(" & _WebView2_JsonQuote($sMessage) & ")", "_OnSaved")
   EndFunc
   ```

3. **Count what is still out** - `_WebView2_ScriptQueuePending()` tells how many calls
   have not answered yet, over every control of the script

---

### A frame does not load, and the console names the frame policy

**Symptoms:**
- An iframe stays empty or keeps its old content; the top-level document is untouched
- The console shows `A frame was canceled because the frame policy cannot see it: call the
  policy before the first navigation, or reload the page.`
- Or the console shows `[WebView2] The frame navigation callback has three parameters and
  is called without the frame name; a fourth parameter receives the name`

**Cause:**
- The first line: `_WebView2_SetFrameNavigationPolicy()` got a function after the page
  had loaded. A frame that existed before the call has no event of its own, and only that
  event knows the frame and its name. The event of the instance that comes instead knows
  neither, so it cancels the frame rather than letting it pass a policy unseen. The line
  comes once per instance.
- The second line: the callback has three parameters. It still decides, but without the
  name of the frame.

**Solutions:**

1. **Call the function before the first navigation** - the page creates its frames after it:
   ```autoit
   $aWebView = _WebView2_Create($hGUI, 0, 0, 1000, 700)
   _WebView2_SetFrameNavigationPolicy($aWebView, "_OnFrameNavigation")
   _WebView2_Navigate($aWebView, $sUrl)
   ```

2. **Or reload the page** after the call - a reload creates the frames after it.

3. **Take the name as the fourth parameter:**
   ```autoit
   Func _OnFrameNavigation($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
       Return $sFrameName == "help"
   EndFunc
   ```

Under a function policy the first line also comes for every frame on a runtime from before
`ICoreWebView2Frame2` (1.0.1108.44); use `"deny"`, `"allow"` or an allow-list there.

---

### Page hangs on alert(), confirm() or prompt()

**Symptoms:**
- A click or a script never returns; page interaction calls end with `@error = 2`/`@extended = 2`
- The page shows a dialog of the runtime, or it simply stays blocked in an automation

**Cause:**
- The page called `alert()`, `confirm()` or `prompt()`. The runtime shows its own dialog by
  default, and the page's script waits for the answer.

**Solutions:**

1. **Answer the dialogs from AutoIt** - install the policy after `_WebView2_Create()` and
   before the first navigation:
   ```autoit
   _WebView2_SetScriptDialogCallback($aWebView)          ; dismiss every dialog
   ; _WebView2_SetScriptDialogCallback($aWebView, True)  ; or accept every dialog
   _WebView2_Navigate($aWebView, $sUrl)
   ```

2. **Decide per dialog** - name a function:
   ```autoit
   Func _OnDialog($sKind, $sMessage, $sUri, $sDefaultText)
       If $sKind = "confirm" And $sMessage = "Place order?" Then Return True
       Return False
   EndFunc

   _WebView2_SetScriptDialogCallback($aWebView, "_OnDialog")
   ```

A call after the page loaded does not reach that page: the runtime reads the setting when
it creates a document. Navigate again, or install the policy first.

---

### SetElementValue ends with @error = 5, or GetElementText returns text without line breaks

**Symptoms:**
- `_WebView2_SetElementValue()` ends with `@error = 5`
- `_WebView2_GetElementText()` returns text without its line breaks

**Causes:**
- The element refused the value; `@extended` says why
- The element is not displayed (hidden, or inside a collapsed `<details>`), so it is read
  as written (`textContent`), which has no line feeds

**Solutions:**

1. **Read `@extended`** after `_WebView2_SetElementValue()`:
   ```autoit
   _WebView2_SetElementValue($aWebView, "#name", $sValue)
   If @error = 5 Then ConsoleWrite("Refused, @extended = " & @extended & @CRLF)
   ```

   - **4**: Element is disabled → Wait until the page enables it
   - **5**: File input → Click it with `_WebView2_ClickElement()`
   - **6**: Checkbox or radio button → Click it with `_WebView2_ClickElement()`
   - **7**: No such option → Pass the `value` of one of its `<option>` elements
   - **8**: The browser changed the value, for example a line break in a single-line
     input → Remove the line breaks

2. **Show the element before reading it** - open the `<details>` section it is in, or unhide it

The page interaction functions do not use the error codes of `_WebView2_Create()` above:
`@error = 4` means that no element matches the selector, `@error = 3` that a wait ran out
of time. See [Page Interaction](API-Reference.md#page-interaction-webview2_domau3) in the
API reference for all codes.

---

### Polling pattern not working

**Symptoms:**
- `getPendingAction()` always returns "null"
- JavaScript events not reaching AutoIt

**Solutions:**

1. **Verify polling is running:**
   ```autoit
   Global $g_iLastPoll = TimerInit()
   Global $g_iPollCount = 0

   While GUIGetMsg() <> $GUI_EVENT_CLOSE
       If TimerDiff($g_iLastPoll) > 100 Then
           $g_iLastPoll = TimerInit()
           $g_iPollCount += 1
           If Mod($g_iPollCount, 100) = 0 Then
               ConsoleWrite("Poll count: " & $g_iPollCount & @CRLF)
           EndIf
           _CheckPendingAction()
       EndIf
       Sleep(10)
   WEnd
   ```

2. **Check JavaScript side:**
   ```javascript
   // Add debug logging
   function sendToAutoIt(action, data) {
       console.log('Sending to AutoIt:', action, data);
       pendingAction = JSON.stringify({action: action, data: data});
   }

   function getPendingAction() {
       var action = pendingAction;
       if (action) console.log('Returning action:', action);
       pendingAction = null;
       return action;
   }
   ```

3. **Ensure pendingAction is global:**
   ```javascript
   // At top of script, NOT inside a function
   var pendingAction = null;
   ```

---

### A postMessage() from a frame does not arrive

**Symptoms:**
- The top-level page's `window.chrome.webview.postMessage(...)` reaches the callback
- The same call inside an `<iframe>` returns without an error, and nothing arrives

**Cause:** only the top-level document reaches the `WebMessageReceived` event (measured
on Runtime 158). A frame that posts with its own `window.chrome.webview` is not
delivered.

**Solutions:**

1. **Let the page pass the message up** - the frame tells the page with
   `parent.postMessage(...)`, and the page posts to AutoIt. A frame of the page's own
   origin can also post through the object of the page itself:
   ```javascript
   // Inside a frame of the same origin as the page
   parent.chrome.webview.postMessage({action: "save"});
   ```
   The message then arrives with the source of the page, so the callback cannot tell
   it from a post of the page. A frame of another origin cannot reach that object.

2. **Read the source in the callback** - it is the address of the top-level document,
   the second argument of the callback:
   ```autoit
   Func _OnWebMessage($sMessage, $sSource)
       If $sSource <> "https://example.com/app.html" Then Return
   ```
   A page set with `_WebView2_NavigateToString()` reports `about:blank`.

`Examples/Example_WebMessage.au3 /proof` prints what arrived from five frames. The
runtime does not promise this behaviour; the report shows when it changes.

---

### WebView2 not visible

**Symptoms:**
- GUI shows but WebView2 is invisible
- Control exists but nothing displayed

**Solutions:**

1. **Check dimensions:**
   ```autoit
   ; Make sure width and height are positive
   Local $aWebView = _WebView2_Create($hGUI, 0, 0, 800, 600)
   ```

2. **Ensure GUI is visible:**
   ```autoit
   GUISetState(@SW_SHOW, $hGUI)
   ; Create WebView2 AFTER showing GUI
   ```

3. **Check Z-order:**
   ```autoit
   ; WebView2 might be behind other controls
   ; Create it last or bring to front
   ```

---

## Performance Issues

### Slow page loading

**Solutions:**

1. **Use separate user data folders** for multiple instances
2. **Disable GPU acceleration** (if causing issues):
   ```autoit
   ; In WebView2 settings (if available)
   ```
3. **Minimize DOM manipulation** from AutoIt

### Memory usage increasing

**Solutions:**

1. **Always call `_WebView2_Close()`:**
   ```autoit
   While GUIGetMsg() <> $GUI_EVENT_CLOSE
       Sleep(10)
   WEnd
   _WebView2_Close($aWebView)  ; Important!
   ```

2. **Avoid memory leaks in JavaScript**
3. **Limit cached data size**

---

## Getting Help

If these solutions don't help:

1. **Enable console output:**
   ```autoit
   ConsoleWrite("Step 1 completed" & @CRLF)
   ```

2. **Check DevTools console:**
   ```autoit
   _WebView2_OpenDevTools($aWebView)
   ```

3. **Create minimal reproduction case**

4. **Report issue on GitHub:**
   https://github.com/Ralle1976/Autoit-WebView2-UDF/issues

---

## See Also

- [Installation](Installation.md) - Setup instructions
- [FAQ](FAQ.md) - Frequently asked questions
- [API Reference](API-Reference.md) - Function documentation
