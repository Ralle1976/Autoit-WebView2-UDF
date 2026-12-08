#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Script Injection Example
; AutoIt Version: 3.3.16.1+
; Description ...: Reads values out of a page that knows nothing about AutoIt.
;                  The UDF injects a poller into every document; the page updates two
;                  plain JavaScript variables, the poller reads them and posts them
;                  over the WebMessage bridge, AutoIt displays them.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; This is the use case of a support request: "I have speed and dist in the page and
; want them in AutoIt every 100 ms". The page in this example does NOT call
; window.chrome.webview.postMessage - only the injected poller talks to AutoIt.
;
; Run with the /proof switch to get a self-verifying run:
;   AutoIt3_x64.exe Example_ScriptInjection.au3 /proof [output-directory]
; The window closes after 10 s. scriptinjection.png goes to the output directory
; (%TEMP%\wv2-script-injection unless given). The exit code is 0 when values arrived
; and the picture was written, 1 when no value arrived, 2 when the picture was not.
; ===============================================================================================================================

; /proof runs the example without a person: nothing may wait for a click
Global $g_bProof = ($CmdLine[0] >= 1 And $CmdLine[1] = "/proof")
Global $g_sOutDir = @TempDir & "\wv2-script-injection"
If $g_bProof And $CmdLine[0] >= 2 Then $g_sOutDir = $CmdLine[2]

If Not _WebView2_IsRuntimeInstalled() Then
    If Not $g_bProof Then MsgBox(0x10, "Error", "WebView2 Runtime is not installed!" & @CRLF & @CRLF & _
            "Please download from:" & @CRLF & _
            "https://developer.microsoft.com/en-us/microsoft-edge/webview2/")
    Exit 1
EndIf

If Not _WebView2_GetLoaderDll() Then
    If Not $g_bProof Then MsgBox(0x10, "Error", "WebView2Loader.dll not found!" & @CRLF & @CRLF & _
            "Please run bin\extract_dll.bat to extract it from the NuGet package.")
    Exit 1
EndIf

Global $g_bProofEnd = False
Global $g_iMsgCount = 0
Global $g_sLastMsg = ""
Global $g_bGotValues = False

Global $g_hMainGUI = GUICreate("WebView2 Script Injection Example - Ralle1976", 720, 380)
GUICtrlCreateLabel("Values received from the page (injected poller -> WebMessage bridge):", 10, 10, 700, 20)
Global $g_idLblValues = GUICtrlCreateLabel("(waiting ...)", 10, 34, 700, 20)
Global $g_idLblCount = GUICtrlCreateLabel("Messages: 0", 10, 60, 700, 20)
Global $g_idLblStatus = GUICtrlCreateLabel("Starting ...", 10, 84, 700, 20)

GUISetState(@SW_SHOW)

Global $g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 110, 720, 270)
If @error Then
    GUICtrlSetData($g_idLblStatus, "Error: Failed to create WebView2 (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf

; Register the receive side BEFORE navigating, so no message is missed.
_WebView2_SetMessageCallback($g_aWebView2, "_OnValues")
If @error Then
    GUICtrlSetData($g_idLblStatus, "Error: SetMessageCallback failed (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf

; Inject the poller BEFORE navigating - it only affects documents created afterwards.
; The page below defines window.speed and window.dist but never posts anything itself.
Local $aPaths = ["speed", "dist"]
Local $sId = _WebView2_InjectValuePoller($g_aWebView2, $aPaths, 100)
If @error Then
    GUICtrlSetData($g_idLblStatus, "Error: InjectValuePoller failed (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf
ConsoleWrite("[Example] injected poller id: " & $sId & @CRLF)

_WebView2_NavigateToString($g_aWebView2, _BuildDemoHtml())
If @error Or Not _WebView2_WaitForNavigation($g_aWebView2) Then
    GUICtrlSetData($g_idLblStatus, "Error: could not load the demo page (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf

GUICtrlSetData($g_idLblStatus, "Demo page loaded - the poller reads speed and dist every 100 ms.")
If $g_bProof Then AdlibRegister("_ProofEnd", 10000)

While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop
    EndSwitch
    ; A proof run ends on its own; the picture is taken outside the timer function
    If $g_bProofEnd Then ExitLoop
    Sleep(50)
WEnd

If $g_bProof Then _ProofResult()

; Remove the injected script again - it would keep running on later navigations.
_WebView2_RemoveScriptToExecuteOnDocumentCreated($g_aWebView2, $sId)
_WebView2_Close($g_aWebView2)
GUIDelete($g_hMainGUI)
Exit 0

; ===============================================================================================================================
; Callback mode: called for every message the injected poller posts, on the UI thread.
; ===============================================================================================================================
Func _OnValues($sMessage)
    $g_iMsgCount += 1
    $g_sLastMsg = $sMessage
    $g_bGotValues = True

    ; The payload is a JSON object, e.g. {"speed":42,"dist":120}
    Local $aSpeed = StringRegExp($sMessage, '"speed":(-?[0-9.]+)', 1)
    Local $aDist = StringRegExp($sMessage, '"dist":(-?[0-9.]+)', 1)
    If IsArray($aSpeed) And IsArray($aDist) Then
        GUICtrlSetData($g_idLblValues, "speed=" & $aSpeed[0] & " km/h    dist=" & $aDist[0] & " m")
    Else
        GUICtrlSetData($g_idLblValues, StringLeft($sMessage, 90))
    EndIf
    GUICtrlSetData($g_idLblCount, "Messages: " & $g_iMsgCount)
EndFunc

; ===============================================================================================================================
; Proof: the run ends after 10 s, the picture is taken and the result is reported.
; ===============================================================================================================================
Func _ProofEnd()
    AdlibUnregister("_ProofEnd")
    $g_bProofEnd = True
EndFunc   ; ==> _ProofEnd

Func _ProofResult()
    ; The picture shows the page as the poller leaves it
    DirCreate($g_sOutDir)
    Local $sPng = $g_sOutDir & "\scriptinjection.png"
    _WebView2_CapturePreview($g_aWebView2, $sPng, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    Local $iError = @error
    Local $iSize = FileGetSize($sPng)
    ConsoleWrite("PROOF: messages=" & $g_iMsgCount & " last=" & $g_sLastMsg & @CRLF)

    Local $bValues = ($g_bGotValues And $g_iMsgCount > 0)
    If $bValues Then
        ConsoleWrite("PASS values arrived from the poller - " & $g_iMsgCount & " message(s)" & @CRLF)
    Else
        ConsoleWrite("FAIL values arrived from the poller - " & $g_iMsgCount & " message(s)" & @CRLF)
    EndIf
    If $iError = 0 And $iSize > 0 Then
        ConsoleWrite("PASS scriptinjection.png written - " & $iSize & " bytes" & @CRLF)
    Else
        ConsoleWrite("FAIL scriptinjection.png written - error " & $iError & ", " & $iSize & " bytes" & @CRLF)
    EndIf
    If $bValues And $iError = 0 And $iSize > 0 Then
        ConsoleWrite("RESULT: ALL CHECKS PASSED" & @CRLF)
        Exit 0
    EndIf
    ConsoleWrite("RESULT: CHECK(S) FAILED" & @CRLF)
    ; No picture fails the proof all the same; the code tells it from no value
    If $bValues Then Exit 2
    Exit 1
EndFunc   ; ==> _ProofResult

; ===============================================================================================================================
; Demo page: it only updates two plain JavaScript variables. It never calls
; window.chrome.webview.postMessage - the values reach AutoIt purely through the
; poller that the UDF injected into the document.
; ===============================================================================================================================
Func _BuildDemoHtml()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Script Injection Demo</title>'
    $sHtml &= '<style>'
    $sHtml &= 'body{font-family:Segoe UI,Arial,sans-serif;background:#16202e;color:#e8eaf0;margin:0;padding:26px 30px}'
    $sHtml &= 'h2{margin:0 0 6px 0;font-weight:600}'
    $sHtml &= '.note{color:#93a3ba;font-size:13px;margin-bottom:22px}'
    $sHtml &= '.box{display:inline-block;background:#1e2c40;border:1px solid #2f4258;border-radius:6px;padding:18px 28px;margin-right:14px}'
    $sHtml &= '.box span{color:#93a3ba;font-size:13px;display:block}'
    $sHtml &= '.box b{font-size:40px;line-height:1.2;color:#7fd88f}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<h2>Page values</h2>'
    $sHtml &= '<div class="note">This page never calls window.chrome.webview.postMessage.<br>'
    $sHtml &= 'The values below reach AutoIt only because the UDF injected a poller into this document.</div>'
    $sHtml &= '<div class="box"><span>speed (km/h)</span><b id="speed">0</b></div>'
    $sHtml &= '<div class="box"><span>dist (m)</span><b id="dist">0</b></div>'
    $sHtml &= '<script>'
    $sHtml &= 'var speed = 0, dist = 0;'
    $sHtml &= 'setInterval(function(){'
    $sHtml &= 'speed = Math.round(20 + 60 * Math.random());'
    $sHtml &= 'dist += speed / 36;'
    $sHtml &= 'document.getElementById("speed").textContent = speed;'
    $sHtml &= 'document.getElementById("dist").textContent = Math.round(dist);'
    $sHtml &= '}, 100);'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc
