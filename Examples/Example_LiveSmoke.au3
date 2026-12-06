#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Live Smoke Test (non-interactive)
; AutoIt Version : 3.3.16.1+
; Description ...: Verifies a WebView2 UDF installation end to end: renders a demo page,
;                  proves the JavaScript bridge in both directions, checks _WebView2_SetFocus
;                  (via document.hasFocus()), _WebView2_GetVersion and captures PNG/JPEG
;                  screenshots of the rendered page.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_LiveSmoke.au3 [output-directory]
;
; Writes report.txt, smoke-render.png and smoke-render.jpg into the output directory
; (default: %TEMP%\wv2-live-smoke). Exit code 0 only when every check passed.

Global $g_sOutDir = (Ubound($CmdLine) >= 2) ? $CmdLine[1] : @TempDir & "\wv2-live-smoke"
Global $g_iFailed = 0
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
    If $bOk Then
        _Report("PASS " & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
    Else
        $g_iFailed += 1
        _Report("FAIL " & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
    EndIf
EndFunc

DirCreate($g_sOutDir)
_Report("WebView2 UDF live smoke - " & _Stamp())

; --- Environment checks -------------------------------------------------------
_Check("runtime installed", _WebView2_IsRuntimeInstalled(), "")
_Check("loader DLL found", _WebView2_GetLoaderDll() <> 0, "")

; --- Create WebView2 ----------------------------------------------------------
Global $g_hMainGUI = GUICreate("WebView2 UDF Live Smoke Test", 900, 620)
Global $g_aWV2 = _WebView2_Create($g_hMainGUI, 0, 0, 900, 580)
_Check("webview2 created", @error = 0, "")

; --- Render demo page ---------------------------------------------------------
Global $sExpectedTitle = "WebView2 UDF Live Smoke Test"
If @error = 0 Then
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

    ; --- Update the rendered page with the live results ------------------------
    _WebView2_ExecuteScript($g_aWV2, "document.getElementById('version').textContent=" & _WebView2_JsonQuote($sVersion))
    _WebView2_ExecuteScript($g_aWV2, "document.getElementById('stamp').textContent=" & _WebView2_JsonQuote(_Stamp()))
    If $g_iFailed = 0 Then
        _WebView2_ExecuteScript($g_aWV2, "markResult(true)")
    Else
        _WebView2_ExecuteScript($g_aWV2, "markResult(false)")
    EndIf
    Sleep(300)
EndIf

; --- Capture the rendered page ------------------------------------------------
If @error = 0 Or $g_aWV2[2] <> 0 Then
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
FileClose($g_hReport)

_Report($g_iFailed = 0 ? "RESULT: ALL CHECKS PASSED" : "RESULT: " & $g_iFailed & " CHECK(S) FAILED")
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

Func _BuildDemoHtml()
    Local $sHtml = '<!DOCTYPE html><html><head><meta charset="utf-8"><title>WebView2 UDF Live Smoke Test</title><style>'
    $sHtml &= 'body{font-family:Segoe UI,Arial,sans-serif;background:#0f172a;color:#e2e8f0;margin:0;padding:36px 44px;}'
    $sHtml &= 'h1{font-size:30px;margin:0 0 6px 0;}'
    $sHtml &= '.sub{color:#94a3b8;font-size:14px;margin-bottom:24px;}'
    $sHtml &= '.badge{display:inline-block;background:#0ea5e9;color:#fff;padding:3px 12px;border-radius:4px;font-size:12px;letter-spacing:1px;}'
    $sHtml &= 'table{border-collapse:collapse;width:100%;font-size:14px;background:#1e293b;border:1px solid #334155;}'
    $sHtml &= 'td{padding:10px 16px;border-top:1px solid #334155;}'
    $sHtml &= 'td:first-child{color:#94a3b8;width:220px;}'
    $sHtml &= '#result{margin-top:26px;padding:14px 18px;border-radius:6px;font-size:16px;font-weight:600;display:none;}'
    $sHtml &= '.pass{background:#14532d;color:#4ade80;border:1px solid #4ade80;}'
    $sHtml &= '.fail{background:#7f1d1d;color:#fca5a5;border:1px solid #fca5a5;}'
    $sHtml &= '</style><script>'
    $sHtml &= 'function markResult(pass){'
    $sHtml &= 'var el=document.getElementById("result");'
    $sHtml &= 'el.style.display="block";'
    $sHtml &= 'el.className=pass?"pass":"fail";'
    $sHtml &= 'el.textContent=pass?"RESULT: ALL CHECKS PASSED":"RESULT: CHECKS FAILED";}'
    $sHtml &= '</script></head><body>'
    $sHtml &= '<span class="badge">LIVE RENDER</span>'
    $sHtml &= '<h1>WebView2 UDF Live Smoke Test</h1>'
    $sHtml &= '<div class="sub">Rendered by the real Microsoft Edge WebView2 Runtime - this image was produced by _WebView2_CapturePreview.</div>'
    $sHtml &= '<table>'
    $sHtml &= '<tr><td>Runtime version</td><td id="version">pending ...</td></tr>'
    $sHtml &= '<tr><td>Capture timestamp</td><td id="stamp">pending ...</td></tr>'
    $sHtml &= '</table>'
    $sHtml &= '<div id="result"></div>'
    $sHtml &= '</body></html>'
    Return $sHtml
EndFunc
