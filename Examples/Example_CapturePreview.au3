#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: CapturePreview Example
; AutoIt Version : 3.3.16.1+
; Description ...: Renders an offline demo page and captures it as PNG/JPEG
;                  through _WebView2_CapturePreview
; Author ........: Ralle1976
; ===============================================================================================================================

; ===============================================================================================================================
; REQUIREMENTS:
; 1. WebView2 Runtime must be installed
; 2. WebView2Loader.dll must be in the bin folder or script directory
; ===============================================================================================================================

; Check for Runtime
If Not _WebView2_IsRuntimeInstalled() Then
    MsgBox(0x10, "Error", "WebView2 Runtime is not installed!" & @CRLF & @CRLF & _
        "Please download from:" & @CRLF & _
        "https://developer.microsoft.com/en-us/microsoft-edge/webview2/")
    Exit
EndIf

; Check for WebView2Loader.dll
If Not _WebView2_GetLoaderDll() Then
    MsgBox(0x10, "Error", "WebView2Loader.dll not found!" & @CRLF & @CRLF & _
        "Please run bin\extract_dll.bat to extract it from the NuGet package.")
    Exit
EndIf

Global $g_hMainGUI = GUICreate("WebView2 CapturePreview Example - Ralle1976", 900, 620)
Global $g_idBtnRender = GUICtrlCreateButton("Render demo page", 10, 10, 120, 25)
Global $g_idBtnCapturePng = GUICtrlCreateButton("Capture PNG", 140, 10, 100, 25)
Global $g_idBtnCaptureJpg = GUICtrlCreateButton("Capture JPEG", 250, 10, 100, 25)
GUICtrlCreateLabel("Status:", 10, 595, 50, 20)
Global $g_idLblStatus = GUICtrlCreateLabel("Ready. Render the demo page first.", 60, 595, 820, 20)

GUISetState(@SW_SHOW)

Global $g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 45, 900, 540)
If @error Then
    GUICtrlSetData($g_idLblStatus, "Error: Failed to create WebView2 (Error " & @error & ")")
Else
    GUICtrlSetData($g_idLblStatus, "WebView2 created.")
EndIf

; Main message loop
While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop

        Case $g_idBtnRender
            _WebView2_NavigateToString($g_aWebView2, _BuildDemoHtml())
            If @error Then
                GUICtrlSetData($g_idLblStatus, "Error: NavigateToString failed (error " & @error & ")")
            ElseIf _WebView2_WaitForNavigation($g_aWebView2) Then
                GUICtrlSetData($g_idLblStatus, "Demo page rendered.")
            Else
                GUICtrlSetData($g_idLblStatus, "Error: Navigation failed or timed out (error " & @error & ")")
            EndIf

        Case $g_idBtnCapturePng
            _Capture($COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)

        Case $g_idBtnCaptureJpg
            _Capture($COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_JPEG)
    EndSwitch
WEnd

; Cleanup
_WebView2_Close($g_aWebView2)
GUIDelete($g_hMainGUI)

; ===============================================================================================================================
; Helper Functions
; ===============================================================================================================================

Func _Capture($iFormat)
    Local $sExt = ($iFormat = $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG) ? ".png" : ".jpg"
    Local $sPath = @ScriptDir & "\capture" & $sExt
    _WebView2_CapturePreview($g_aWebView2, $sPath, $iFormat)
    If @error Then
        GUICtrlSetData($g_idLblStatus, "Capture failed: error " & @error & " (extended " & @extended & ")")
    Else
        GUICtrlSetData($g_idLblStatus, "Captured " & $sPath & " (" & FileGetSize($sPath) & " bytes)")
    EndIf
EndFunc

Func _BuildDemoHtml()
    Local $sHtml = '<!DOCTYPE html><html><head><meta charset="utf-8"><style>'
    $sHtml &= 'body{font-family:Segoe UI,Arial,sans-serif;background:#f5f5f4;color:#1c1917;margin:0;padding:28px 36px;}'
    $sHtml &= 'h1{font-size:26px;margin:0 0 4px 0;}'
    $sHtml &= '.sub{color:#78716c;font-size:13px;margin-bottom:20px;}'
    $sHtml &= '.accent{background:#c2410c;color:#fff;padding:3px 10px;border-radius:4px;font-size:12px;}'
    $sHtml &= 'table{border-collapse:collapse;width:100%;background:#fff;border:1px solid #e7e5e4;font-size:13px;}'
    $sHtml &= 'td{padding:7px 12px;border-top:1px solid #e7e5e4;}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<div class="accent">DEMO PAGE</div>'
    $sHtml &= '<h1>CapturePreview Example</h1>'
    $sHtml &= '<div class="sub">This offline page is rendered by the WebView2 Runtime and captured by _WebView2_CapturePreview.</div>'
    $sHtml &= '<table><tr><td>Press "Capture PNG" or "Capture JPEG" above.</td></tr>'
    $sHtml &= '<tr><td>The image is written next to this example script.</td></tr></table>'
    $sHtml &= '</body></html>'
    Return $sHtml
EndFunc
