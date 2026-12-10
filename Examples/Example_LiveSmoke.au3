#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Live Smoke Test (non-interactive)
; AutoIt Version : 3.3.16.1+
; Description ...: Verifies a WebView2 UDF installation end to end: a data folder the UDF
;                  refuses, a creation the runtime refuses, a rendered demo page, the JavaScript bridge,
;                  _WebView2_SetFocus (via document.hasFocus()), _WebView2_GetVersion and
;                  PNG/JPEG screenshots of the page.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_LiveSmoke.au3 [output-directory] [/nohelper]
;
; Writes report.txt, smoke-render.png and smoke-render.jpg into the output directory
; (default: %TEMP%\wv2-live-smoke). Exit code 0 only when every check passed.
; /nohelper keeps the UDF from loading WebView2Helper.dll: every handler is then an
; AutoIt callback.

Global $g_sOutDir = @TempDir & "\wv2-live-smoke"
For $i = 1 To $CmdLine[0]
    If $CmdLine[$i] = "/nohelper" Then
        $WV2_USE_HELPER_DLL = False
    Else
        $g_sOutDir = $CmdLine[$i]
    EndIf
Next
Global $g_iFailed = 0
Global $g_iChecks = 0
Global $g_aChecks[32][3]     ; name, passed, detail: the page lists them at the end

DirCreate($g_sOutDir)
Global $g_hReport = FileOpen($g_sOutDir & "\report.txt", 2)
If $g_hReport = -1 Then
    ConsoleWrite("[smoke] cannot write report.txt into " & $g_sOutDir & @CRLF)
    Exit 2
EndIf

Func _Report($sLine)
    ConsoleWrite($sLine & @CRLF)
    FileWriteLine($g_hReport, $sLine)
EndFunc

Func _Check($sName, $bOk, $sDetail)
    $g_aChecks[$g_iChecks][0] = $sName
    $g_aChecks[$g_iChecks][1] = $bOk
    $g_aChecks[$g_iChecks][2] = $sDetail
    $g_iChecks += 1
    If $bOk Then
        _Report("PASS " & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
    Else
        $g_iFailed += 1
        _Report("FAIL " & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
    EndIf
EndFunc

_Report("WebView2 UDF live smoke - " & _Stamp())
If Not $WV2_USE_HELPER_DLL Then _Report("INFO helper DLL off (/nohelper)")

; --- Environment checks -------------------------------------------------------
_Check("runtime installed", _WebView2_IsRuntimeInstalled(), "")
_Check("loader DLL found", _WebView2_GetLoaderDll() <> 0, "")

; --- A user data folder that cannot be one ------------------------------------
; The script itself as the parent of the folder: no folder can be created in a file.
; The UDF answers that with error 7 before the runtime is started: the browser
; process the runtime started for such a folder at times never answered, and a
; creation that waits for it ends with a timeout.
Global $g_hMainGUI = GUICreate("WebView2 UDF Live Smoke Test", 900, 544)
Local $hFolder = TimerInit()
Local $aFolder = _WebView2_Create($g_hMainGUI, 0, 0, 100, 100, @ScriptDir & "\Example_LiveSmoke.au3\WebView2")
Local $iFolderError = @error
Local $iFolderExtended = @extended
_Check("data folder below a file is refused", $aFolder = 0 And $iFolderError = 7 And $iFolderExtended = 0, _
        "error " & $iFolderError & ", " & $iFolderExtended)
_Report("INFO data folder below a file answered after " & Round(TimerDiff($hFolder)) & " ms")

; --- A parent window that is no window ----------------------------------------
; The runtime takes the environment but refuses the controller for it, so
; _WebView2_Create has to answer error 4 with the HRESULT of the runtime, at once,
; and the next one has to work. A refusal comes by message only: lost on the way,
; it ended with error 4 and 2 after the whole timeout, so the helper reports on
; the window of WebView2_Notify.au3 now. That message only wakes the waiting call;
; the result code comes from the handler of the helper DLL for that creation.
Local $hRefused = TimerInit()
Local $aRefused = _WebView2_Create(_NoWindow(), 0, 0, 100, 100)
Local $iRefusedError = @error
Local $iRefusedExtended = @extended
_Check("creation refused answers the HRESULT", $aRefused = 0 And $iRefusedError = 4 And $iRefusedExtended < 0, _
        "error " & $iRefusedError & ", 0x" & Hex($iRefusedExtended))
_Report("INFO refused creation answered after " & Round(TimerDiff($hRefused)) & " ms")

; --- Create WebView2 ----------------------------------------------------------
; The view is cut to fit the page: the capture has no empty band
Local $hCreated = TimerInit()
Global $g_aWV2 = _WebView2_Create($g_hMainGUI, 0, 0, 900, 504)
Local $bCreated = @error = 0
_Check("webview2 created", $bCreated, "")
_Report("INFO webview2 created after " & Round(TimerDiff($hCreated)) & " ms")

; --- Render demo page ---------------------------------------------------------
Global $sExpectedTitle = "WebView2 UDF Live Smoke Test"
If $bCreated Then
    _WebView2_NavigateToString($g_aWV2, _BuildDemoHtml())
    _Check("navigation completed", _WebView2_WaitForNavigation($g_aWV2, 15000), "")

    ; --- JavaScript bridge (AutoIt -> JS) -------------------------------------
    Local $sSum = _WebView2_ExecuteScript($g_aWV2, "2+3")
    _Check("ExecuteScript roundtrip", $sSum = "5", "2+3 -> " & $sSum)

    ; --- Document state --------------------------------------------------------
    Local $sTitle = _WebView2_GetTitle($g_aWV2)
    _Check("GetTitle", $sTitle = $sExpectedTitle, $sTitle)
    Local $sSource = _WebView2_GetSource($g_aWV2)
    _Check("GetSource", $sSource = "about:blank", $sSource)

    ; --- Keyboard focus (_WebView2_SetFocus) -----------------------------------
    WinActivate($g_hMainGUI)
    Local $bFocusOk = _WebView2_SetFocus($g_aWV2)
    Local $sHasFocus = $bFocusOk ? _WebView2_ExecuteScript($g_aWV2, "document.hasFocus()") : ""
    _Check("SetFocus + document.hasFocus", $bFocusOk And $sHasFocus = "true", "hasFocus=" & $sHasFocus)

    ; --- Browser version (_WebView2_GetVersion) --------------------------------
    Local $sVersion = _WebView2_GetVersion($g_aWV2)
    Local $bVersionOk = ($sVersion <> "" And StringRegExp($sVersion, "\d+\.\d+\.\d+\.\d+"))
    _Check("GetVersion", $bVersionOk, $sVersion)

    ; --- JavaScript bridge (JS -> AutoIt) --------------------------------------
    ; Register the receive event first (first poll does it), then post from JS -
    ; otherwise a message posted before registration is dropped.
    _WebView2_PollWebMessage($g_aWV2)
    _WebView2_ExecuteScript($g_aWV2, "window.chrome.webview.postMessage('smoke-ping')")
    Local $sMessage = ""
    For $i = 1 To 20
        Sleep(100)
        $sMessage = _WebView2_PollWebMessage($g_aWV2)
        If @error = 0 And $sMessage <> "" Then ExitLoop
    Next
    _Check("WebMessage roundtrip", $sMessage = "smoke-ping", $sMessage)

    ; --- The page shows what was measured --------------------------------------
    _WebView2_ExecuteScript($g_aWV2, "document.getElementById('arch').textContent=" & _WebView2_JsonQuote(@AutoItX64 ? "x64" : "x86"))
    _WebView2_ExecuteScript($g_aWV2, "document.getElementById('helper').textContent=" & _
            _WebView2_JsonQuote($WV2_USE_HELPER_DLL ? "on" : "off"))
    _WebView2_ExecuteScript($g_aWV2, "document.getElementById('stamp').textContent=" & _WebView2_JsonQuote(_Stamp()))
    _WebView2_ExecuteScript($g_aWV2, "document.getElementById('checks').innerHTML=" & _WebView2_JsonQuote(_CheckRows()))
    _WebView2_ExecuteScript($g_aWV2, "markResult(" & ($g_iFailed = 0 ? "true" : "false") & ")")
    Sleep(300)
EndIf

; --- Capture the rendered page ------------------------------------------------
If IsArray($g_aWV2) Then
    Local $sPngPath = $g_sOutDir & "\smoke-render.png"
    Local $sJpgPath = $g_sOutDir & "\smoke-render.jpg"
    _WebView2_CapturePreview($g_aWV2, $sPngPath, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    _Check("PNG capture", @error = 0 And FileGetSize($sPngPath) > 0, FileGetSize($sPngPath) & " bytes")
    _Check("PNG magic bytes", _FileMagic($sPngPath) = "89504E47", _FileMagic($sPngPath))
    _WebView2_CapturePreview($g_aWV2, $sJpgPath, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG)
    _Check("JPEG capture", @error = 0 And FileGetSize($sJpgPath) > 0, FileGetSize($sJpgPath) & " bytes")
    _Check("JPEG magic bytes", StringLeft(_FileMagic($sJpgPath), 6) = "FFD8FF", _FileMagic($sJpgPath))
EndIf

; --- Cleanup ------------------------------------------------------------------
If IsArray($g_aWV2) Then _WebView2_Close($g_aWV2)
GUIDelete($g_hMainGUI)

; The result line goes into report.txt too, so the file alone is the proof
_Report($g_iFailed = 0 ? "RESULT: ALL CHECKS PASSED" : "RESULT: " & $g_iFailed & " CHECK(S) FAILED")
FileClose($g_hReport)
Exit ($g_iFailed = 0) ? 0 : 1

; ===============================================================================================================================
; Helper Functions
; ===============================================================================================================================

Func _FileMagic($sPath)
    Local $hFile = FileOpen($sPath, 16)
    If $hFile = -1 Then Return ""
    Local $bHead = FileRead($hFile, 4)
    FileClose($hFile)
    Return Hex($bHead)
EndFunc

Func _Stamp()
    Return @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC
EndFunc

; A handle that is no window: the runtime refuses the controller for it
Func _NoWindow()
    Local $aNoWindow[2] = [Ptr(0x1234), Ptr(0x654321)]
    For $i = 0 To UBound($aNoWindow) - 1
        If Not DllCall("user32.dll", "bool", "IsWindow", "ptr", $aNoWindow[$i])[0] Then Return $aNoWindow[$i]
    Next
    Return 0
EndFunc   ; ==> _NoWindow

; The checks measured before the capture as rows of the page. The capture checks
; follow in report.txt: they are the ones this image cannot show.
Func _CheckRows()
    Local $sRows = ""
    For $i = 0 To $g_iChecks - 1
        $sRows &= '<tr><td class="' & ($g_aChecks[$i][1] ? "ok" : "bad") & '">' & ($g_aChecks[$i][1] ? "PASS" : "FAIL") & _
                '</td><td>' & $g_aChecks[$i][0] & '</td><td class="detail">' & $g_aChecks[$i][2] & '</td></tr>'
    Next
    Return $sRows
EndFunc

Func _BuildDemoHtml()
    Local $sHtml = '<!DOCTYPE html><html><head><meta charset="utf-8"><title>WebView2 UDF Live Smoke Test</title><style>'
    $sHtml &= 'body{font-family:"Segoe UI",Arial,sans-serif;background:#0f172a;color:#e2e8f0;margin:0;padding:24px 44px;box-sizing:border-box;}'
    $sHtml &= '.head{display:flex;justify-content:space-between;align-items:baseline;}'
    $sHtml &= 'h1{font-size:26px;font-weight:600;margin:0;}'
    $sHtml &= '.stamp{color:#94a3b8;font-size:13px;}'
    $sHtml &= '.sub{color:#94a3b8;font-size:13px;margin:6px 0 12px;}'
    $sHtml &= '#result{padding:12px 18px;border-radius:6px;font-size:15px;font-weight:600;display:none;}'
    $sHtml &= '.pass{background:#14532d;color:#4ade80;border:1px solid #4ade80;}'
    $sHtml &= '.fail{background:#7f1d1d;color:#fca5a5;border:1px solid #fca5a5;}'
    $sHtml &= 'table{border-collapse:collapse;width:100%;font-size:13px;background:#1e293b;border:1px solid #334155;margin-top:14px;}'
    $sHtml &= 'th{padding:6px 14px;text-align:left;color:#94a3b8;font-weight:600;border-bottom:1px solid #334155;}'
    $sHtml &= 'td{padding:3px 14px;border-top:1px solid #334155;white-space:nowrap;}'
    $sHtml &= 'td:first-child{width:64px;font-weight:600;}'
    $sHtml &= 'td:nth-child(2){width:330px;}'
    $sHtml &= '.ok{color:#4ade80;}.bad{color:#fca5a5;}.detail{color:#cbd5e1;}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<div class="head"><h1>WebView2 UDF Live Smoke Test</h1><span class="stamp" id="stamp">pending ...</span></div>'
    $sHtml &= '<div class="sub">Rendered by the Edge WebView2 Runtime in an <span id="arch">...</span> script, helper DLL <span id="helper">...</span>. Produced by _WebView2_CapturePreview.</div>'
    $sHtml &= '<div id="result"></div>'
    $sHtml &= '<table><thead><tr><th>Result</th><th>Check</th><th>Detail</th></tr></thead><tbody id="checks"></tbody></table>'
    $sHtml &= '<script>function markResult(pass){var el=document.getElementById("result");el.style.display="block";'
    ; The banner is on the picture, so it may only speak for the checks made before it
    $sHtml &= 'el.className=pass?"pass":"fail";el.textContent=pass?"RESULT: ALL CHECKS BEFORE THIS CAPTURE PASSED":"RESULT: CHECKS FAILED";}</script>'
    $sHtml &= '</body></html>'
    Return $sHtml
EndFunc
