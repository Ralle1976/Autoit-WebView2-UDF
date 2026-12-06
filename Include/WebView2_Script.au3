#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Script
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Script injection into every document (ICoreWebView2::AddScriptToExecuteOnDocumentCreated)
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Injects JavaScript that runs in every document the WebView2 loads, before the page's own
; scripts execute. That is the only way to read values from a page the application does not
; own - a dashboard, a monitoring view, a third-party site.
;
; The completion handler is implemented in AutoIt, so no helper DLL is required - the same
; technique the navigation and WebMessage handlers use.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_AddScriptToExecuteOnDocumentCreated
; _WebView2_RemoveScriptToExecuteOnDocumentCreated
; _WebView2_InjectValuePoller
; ===============================================================================================================================

; Accepted shape of a watched value: dot-separated segments, the first one an identifier
; (a property of the page window), the following ones identifiers or array indexes.
; Only characters that are safe inside a JSON string can match, so an accepted path can
; be embedded into the injected script without escaping it.
Global Const $WV2SCRIPT_PATH_PATTERN = '^[A-Za-z_$][A-Za-z0-9_$]*(\.[A-Za-z_$][A-Za-z0-9_$]*|\.[0-9]+)*$'

; State of the pending AddScriptToExecuteOnDocumentCreated call
Global $__g_hWV2_CB_Script_QI = 0
Global $__g_hWV2_CB_Script_AddRef = 0
Global $__g_hWV2_CB_Script_Release = 0
Global $__g_hWV2_CB_Script_Invoke = 0
Global $__g_tWV2_VT_ScriptHandler = 0
Global $__g_tWV2_ScriptHandler = 0
Global $__g_bWV2_ScriptAdded = False
Global $__g_sWV2_ScriptId = ""
Global $__g_iWV2_ScriptIdResult = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2SCRIPT_AddScriptCompleted_Invoke
; Description ...: Internal Invoke for the ICoreWebView2AddScriptToExecuteOnDocumentCreatedCompletedHandler
;                   - stores the id of the injected script
;                   - signals completion
; ===============================================================================================================================
Func __WV2SCRIPT_AddScriptCompleted_Invoke($pSelf, $hResult, $pScriptId)
    ; The id is a wide string the runtime owns; copy it and drop the pointer.
    If $hResult = $WV2_S_OK And $pScriptId <> 0 Then
        $__g_sWV2_ScriptId = _WV2COM_PtrToWStr($pScriptId)
    Else
        $__g_sWV2_ScriptId = ""
    EndIf
    $__g_iWV2_ScriptIdResult = $hResult
    $__g_bWV2_ScriptAdded = True
    Return $WV2_S_OK
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SCRIPT_CreateAddScriptHandler
; Description ...: Create the AddScriptToExecuteOnDocumentCreated completed handler (AutoIt-native)
; Return values .: Success - Pointer to the handler object
;                  Failure - 0 and sets @error
; Remarks .......: The handler stays alive for the process lifetime because WebView2 keeps a
;                  reference after the call.
; ===============================================================================================================================
Func _WV2SCRIPT_CreateAddScriptHandler()
    If IsDllStruct($__g_tWV2_ScriptHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_ScriptHandler)
        If $pExisting <> 0 Then Return $pExisting
    EndIf

    ; Register callbacks - store in GLOBAL variables so they persist!
    $__g_hWV2_CB_Script_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2_CB_Script_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_Script_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_Script_Invoke = DllCallbackRegister("__WV2SCRIPT_AddScriptCompleted_Invoke", "long", "ptr;long;ptr")

    If @error Then Return SetError(1, 0, 0)

    $__g_tWV2_VT_ScriptHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_ScriptHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Script_QI), 1)
    DllStructSetData($__g_tWV2_VT_ScriptHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Script_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_ScriptHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Script_Release), 3)
    DllStructSetData($__g_tWV2_VT_ScriptHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Script_Invoke), 4)

    $__g_tWV2_ScriptHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_ScriptHandler, 1, DllStructGetPtr($__g_tWV2_VT_ScriptHandler))

    Return DllStructGetPtr($__g_tWV2_ScriptHandler)
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SCRIPT_WaitForScriptId
; Description ...: Wait until the AddScriptToExecuteOnDocumentCreated completion handler fired
; Syntax ........: _WV2SCRIPT_WaitForScriptId([$iTimeout = 5000])
; Parameters ....: $iTimeout - [optional] Timeout in milliseconds. Default is 5000.
; Return values .: Success - The id of the injected script
;                  Failure - Empty string and sets @error (1 = timeout, 2 = handler reported an error)
; ===============================================================================================================================
Func _WV2SCRIPT_WaitForScriptId($iTimeout = 5000)
    Local $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")

    While Not $__g_bWV2_ScriptAdded
        ; Pump Windows messages so the COM completion handler can fire on the UI thread
        While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
            _WV2CB_TranslateMessage($tMSG)
            _WV2CB_DispatchMessage($tMSG)
        WEnd

        Sleep(10)
        If TimerDiff($hTimer) > $iTimeout Then
            Return SetError(1, 0, "")
        EndIf
    WEnd

    If $__g_iWV2_ScriptIdResult <> $WV2_S_OK Then
        Return SetError(2, $__g_iWV2_ScriptIdResult, "")
    EndIf

    Return $__g_sWV2_ScriptId
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_AddScriptToExecuteOnDocumentCreated
; Description ...: Add JavaScript that runs in every document the WebView2 loads, before the
;                  page's own scripts. Call it before navigating, otherwise the current
;                  document is not affected.
; Syntax ........: _WebView2_AddScriptToExecuteOnDocumentCreated($vWebView2, $sJavaScript [, $iTimeout = 5000])
; Parameters ....: $vWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sJavaScript - The script to inject
;                  $iTimeout  - [optional] Timeout in milliseconds to wait for the completion
;                               handler. Default is 5000.
; Return values .: Success - The id of the injected script (pass it to
;                            _WebView2_RemoveScriptToExecuteOnDocumentCreated to remove it)
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty script)
;                            2 - Handler could not be created
;                            3 - COM call failed (@extended = HRESULT)
;                            4 - The completion handler did not arrive within $iTimeout
;                            5 - The runtime rejected the script (@extended = HRESULT)
; Author ........: Ralle1976
; Remarks .......: The injected script runs after the global object exists but before the HTML
;                  document is parsed, so it can prepare the page for the application. It is
;                  added to every top-level document and every child frame. A page that runs
;                  in a sandbox or under a restrictive Content-Security-Policy can restrict
;                  what the injected script is allowed to do.
; ===============================================================================================================================
Func _WebView2_AddScriptToExecuteOnDocumentCreated($vWebView2, $sJavaScript, $iTimeout = 5000)
    ; Accept the _WebView2_Create array or a raw ICoreWebView2 pointer
    If IsArray($vWebView2) Then $vWebView2 = $vWebView2[2]
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 1, "")
    If $sJavaScript = "" Then Return SetError(1, 2, "")

    Local $pHandler = _WV2SCRIPT_CreateAddScriptHandler()
    If $pHandler = 0 Then Return SetError(2, 0, "")

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $vWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; AddScriptToExecuteOnDocumentCreated is at index 27
    Local $pAddScript = DllStructGetData($tMethods, 1, 28)

    ; Reset the state before the call so a late callback cannot be mistaken for this one
    $__g_bWV2_ScriptAdded = False
    $__g_sWV2_ScriptId = ""
    $__g_iWV2_ScriptIdResult = 0

    ; Call AddScriptToExecuteOnDocumentCreated(script, handler)
    Local $aResult = DllCallAddress("long", $pAddScript, "ptr", $vWebView2, "wstr", $sJavaScript, "ptr", $pHandler)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(3, $aResult[0], "")
    EndIf

    ; The runtime answers asynchronously - wait for the id of the injected script
    Local $sId = _WV2SCRIPT_WaitForScriptId($iTimeout)
    If @error Then Return SetError(4, 0, "")

    Return $sId
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_RemoveScriptToExecuteOnDocumentCreated
; Description ...: Remove a script that was added with
;                  _WebView2_AddScriptToExecuteOnDocumentCreated
; Syntax ........: _WebView2_RemoveScriptToExecuteOnDocumentCreated($vWebView2, $sScriptId)
; Parameters ....: $vWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sScriptId - The id returned by _WebView2_AddScriptToExecuteOnDocumentCreated
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty id)
;                            2 - COM call failed (@extended = HRESULT)
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_RemoveScriptToExecuteOnDocumentCreated($vWebView2, $sScriptId)
    ; Accept the _WebView2_Create array or a raw ICoreWebView2 pointer
    If IsArray($vWebView2) Then $vWebView2 = $vWebView2[2]
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 1, False)
    If $sScriptId = "" Then Return SetError(1, 2, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $vWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; RemoveScriptToExecuteOnDocumentCreated is at index 28
    Local $pRemoveScript = DllStructGetData($tMethods, 1, 29)

    ; Call RemoveScriptToExecuteOnDocumentCreated(id)
    Local $aResult = DllCallAddress("long", $pRemoveScript, "ptr", $vWebView2, "wstr", $sScriptId)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SCRIPT_BuildPollerTemplate
; Description ...: The JavaScript the value poller injects into every document
; Return values .: The script source, with the placeholders __PATHS__ and __INTERVAL__
; Remarks .......: Kept as plain literals on purpose - the offline test suite extracts this
;                  text and runs it against a fake page.
; ===============================================================================================================================
Func _WV2SCRIPT_BuildPollerTemplate()
    Local $sJs = ''
    $sJs &= '(function(){'
    $sJs &= 'var isTop = true;'
    $sJs &= 'try { isTop = (window.top === window); } catch (e) { isTop = false; }'
    $sJs &= 'if (!isTop) { return; }'
    $sJs &= 'if (window.__wv2ValuePoller) { return; }'
    $sJs &= 'window.__wv2ValuePoller = true;'
    $sJs &= 'var paths = __PATHS__;'
    $sJs &= 'var interval = __INTERVAL__;'
    $sJs &= 'function resolve(path) {'
    $sJs &= 'var parts = String(path).split(".");'
    $sJs &= 'var cur = window;'
    $sJs &= 'for (var i = 0; i < parts.length; i++) {'
    $sJs &= 'if (cur === null || cur === undefined) { return null; }'
    $sJs &= 'var key = parts[i];'
    $sJs &= 'if (/^[0-9]+$/.test(key)) { cur = cur[Number(key)]; } else { cur = cur[key]; }'
    $sJs &= '}'
    $sJs &= 'if (cur === undefined) { return null; }'
    $sJs &= 'return cur;'
    $sJs &= '}'
    $sJs &= 'function simplify(value) {'
    $sJs &= 'if (value === null || value === undefined) { return null; }'
    $sJs &= 'var t = typeof value;'
    $sJs &= 'if (t === "function") { return null; }'
    $sJs &= 'if (t === "object") {'
    $sJs &= 'try { var s = JSON.stringify(value); return (s === undefined) ? null : s; } catch (e) { return null; }'
    $sJs &= '}'
    $sJs &= 'if (t === "number" && !isFinite(value)) { return null; }'
    $sJs &= 'return value;'
    $sJs &= '}'
    $sJs &= 'function tick() {'
    $sJs &= 'var out = {};'
    $sJs &= 'for (var i = 0; i < paths.length; i++) {'
    $sJs &= 'var v = null;'
    $sJs &= 'try { v = simplify(resolve(paths[i])); } catch (e) { v = null; }'
    $sJs &= 'out[paths[i]] = v;'
    $sJs &= '}'
    $sJs &= 'try {'
    $sJs &= 'if (window.chrome && window.chrome.webview) {'
    $sJs &= 'window.chrome.webview.postMessage(JSON.stringify(out));'
    $sJs &= '}'
    $sJs &= '} catch (e) {}'
    $sJs &= '}'
    $sJs &= 'tick();'
    $sJs &= 'setInterval(tick, interval);'
    $sJs &= '})();'
    Return $sJs
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_InjectValuePoller
; Description ...: Inject a poller that reads values from every document the WebView2 loads
;                  and posts them to AutoIt through the WebMessage bridge.
; Syntax ........: _WebView2_InjectValuePoller($vWebView2, $aPaths [, $iIntervalMs = 100])
; Parameters ....: $vWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $aPaths - Array of property paths relative to the page window, for example
;                            "speed", "dist" or "telemetry.speed". Every path must consist of
;                            identifier and array-index parts only.
;                  $iIntervalMs - [optional] Poll interval in milliseconds. Default is 100.
; Return values .: Success - The id of the injected script (pass it to
;                            _WebView2_RemoveScriptToExecuteOnDocumentCreated to remove it)
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 no paths,
;                                3 invalid path, 4 invalid interval)
;                            2 - The script could not be added (@extended = error of
;                                _WebView2_AddScriptToExecuteOnDocumentCreated)
; Author ........: Ralle1976
; Remarks .......: Call this before navigating - it only affects documents created afterwards.
;                  The poller posts one JSON object per tick, for example
;                  {"speed":42,"dist":120}. Receive it with _WebView2_SetMessageCallback or
;                  _WebView2_PollWebMessage. Only the top-level document reports, so a page
;                  with frames does not send duplicate values.
; ===============================================================================================================================
Func _WebView2_InjectValuePoller($vWebView2, $aPaths, $iIntervalMs = 100)
    If IsArray($vWebView2) Then $vWebView2 = $vWebView2[2]
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 1, "")
    If Not IsArray($aPaths) Or UBound($aPaths) < 1 Then Return SetError(1, 2, "")
    If Not IsNumber($iIntervalMs) Then Return SetError(1, 4, "")
    If $iIntervalMs < 10 Then $iIntervalMs = 10
    If $iIntervalMs > 60000 Then $iIntervalMs = 60000

    ; A path is embedded into the generated script as a JSON string. Only characters that
    ; are safe inside a JSON string may pass the pattern, so no escaping is needed.
    ; UBound() counts the slots of the array, so the valid indices are 0..UBound-1 -
    ; the same convention the other UDF files use. Reading one past the last element
    ; is a fatal error in AutoIt, so the loop stops there and an unused trailing slot
    ; ends the list.
    Local $sPaths = "["
    Local $iCount = 0
    For $i = 0 To UBound($aPaths) - 1
        Local $sPath = String($aPaths[$i])
        If $sPath = "" Then ExitLoop
        If StringRegExp($sPath, $WV2SCRIPT_PATH_PATTERN) = 0 Then Return SetError(1, 3, "")
        If $iCount > 0 Then $sPaths &= ","
        $sPaths &= '"' & $sPath & '"'
        $iCount += 1
    Next
    If $iCount = 0 Then Return SetError(1, 2, "")
    $sPaths &= "]"

    ; Replace the interval first: a valid path may itself contain the text
    ; "__INTERVAL__", and the path list must survive the substitution unchanged.
    Local $sScript = StringReplace(_WV2SCRIPT_BuildPollerTemplate(), "__INTERVAL__", String($iIntervalMs), 1, 0)
    $sScript = StringReplace($sScript, "__PATHS__", $sPaths, 1, 0)

    Local $sId = _WebView2_AddScriptToExecuteOnDocumentCreated($vWebView2, $sScript)
    If @error Then Return SetError(2, @extended, "")

    Return $sId
EndFunc
