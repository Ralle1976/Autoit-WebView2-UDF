#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"
#include "includes\WebMessage_Proof.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: WebMessage Example
; AutoIt Version : 3.3.16.1+
; Description ...: Receives values from JavaScript (window.chrome.webview.postMessage)
;                  in AutoIt - as a pushed callback and as a polled queue. The demo page
;                  streams {type:'telemetry', speed, dist} every 100 ms, so the labels in
;                  the GUI update live. The callback gets the message and the source of
;                  the top-level document that raised the event.
; Author ........: Ralle1976
; ===============================================================================================================================

; ===============================================================================================================================
; Run with the /proof switch (AutoIt3.exe Example_WebMessage.au3 /proof) to get a self
; verifying run: after 12 s the console reports how many messages the two receive paths
; (callback and poll) delivered and whether every message named the source of the page.
; Then the frames page in includes\WebMessage_Proof.au3 shows what a post from a frame
; reaches. The exit code is the number of failed checks.
; ===============================================================================================================================

; /proof runs the example without a person: nothing may wait for a click
Global $g_bProof = ($CmdLine[0] >= 1 And $CmdLine[1] = "/proof")

; Check for Runtime
If Not _WebView2_IsRuntimeInstalled() Then
    If Not $g_bProof Then MsgBox(0x10, "Error", "WebView2 Runtime is not installed!" & @CRLF & @CRLF & _
            "Please download from:" & @CRLF & _
            "https://developer.microsoft.com/en-us/microsoft-edge/webview2/")
    Exit 1
EndIf

; Check for WebView2Loader.dll
If Not _WebView2_GetLoaderDll() Then
    If Not $g_bProof Then MsgBox(0x10, "Error", "WebView2Loader.dll not found!" & @CRLF & @CRLF & _
            "Please run bin\extract_dll.bat to extract it from the NuGet package.")
    Exit 1
EndIf

Global $g_iCbCount = 0      ; messages received through the callback mode
Global $g_iPollCount = 0    ; messages received through the poll mode
Global $g_sLastPollMsg = ""
Global $g_iSourceCount = 0  ; messages whose source is the address of the demo page

Global $g_hMainGUI = GUICreate("WebView2 WebMessage Example - Ralle1976", 760, 560)
Global $g_idBtnSendString = GUICtrlCreateButton("Send string message", 10, 10, 130, 28)
Global $g_idBtnSendJson = GUICtrlCreateButton("Send JSON object", 150, 10, 130, 28)
Global $g_idBtnToggleStream = GUICtrlCreateButton("Stop stream", 290, 10, 110, 28)
GUICtrlCreateLabel("Callback (push):", 10, 478, 105, 20)
Global $g_idLblCallback = GUICtrlCreateLabel("-", 120, 478, 630, 20)
GUICtrlCreateLabel("Poll (pull):", 10, 500, 105, 20)
Global $g_idLblPoll = GUICtrlCreateLabel("-", 120, 500, 630, 20)
GUICtrlCreateLabel("Status:", 10, 522, 105, 20)
Global $g_idLblStatus = GUICtrlCreateLabel("Creating WebView2 ...", 120, 522, 630, 20)

GUISetState(@SW_SHOW)

Global $g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 50, 760, 420)
If @error Then
    GUICtrlSetData($g_idLblStatus, "Error: Failed to create WebView2 (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf

; Register the receiver BEFORE navigating, so messages sent while the page loads are
; not missed. Works without WebView2Helper.dll.
_WebView2_SetMessageCallback($g_aWebView2, "_OnWebMessage")
If @error Then
    GUICtrlSetData($g_idLblStatus, "Error: SetMessageCallback failed (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf

_WebView2_NavigateToString($g_aWebView2, _BuildDemoHtml())
If @error Or Not _WebView2_WaitForNavigation($g_aWebView2) Then
    GUICtrlSetData($g_idLblStatus, "Error: could not load the demo page (error " & @error & ")")
    Sleep(4000)
    Exit 1
EndIf

GUICtrlSetData($g_idLblStatus, "Demo page loaded - telemetry stream running (one post per 100 ms).")
If $g_bProof Then AdlibRegister("_ProofClose", 12000)

; ===============================================================================================================================
; Main loop: the callback mode updates its label inside _OnWebMessage, the poll mode
; drains the queue here every 100 ms (see _WebView2_PollWebMessage).
; ===============================================================================================================================
Global $g_hPollTimer = TimerInit()
While 1
    Switch GUIGetMsg()
        Case $GUI_EVENT_CLOSE
            ExitLoop

        Case $g_idBtnSendString
            _WebView2_ExecuteScript($g_aWebView2, "sendString()")
            If @error Then GUICtrlSetData($g_idLblStatus, "Error: ExecuteScript failed (error " & @error & ")")

        Case $g_idBtnSendJson
            _WebView2_ExecuteScript($g_aWebView2, "sendJson()")
            If @error Then GUICtrlSetData($g_idLblStatus, "Error: ExecuteScript failed (error " & @error & ")")

        Case $g_idBtnToggleStream
            _WebView2_ExecuteScript($g_aWebView2, "toggleStream()")
            If @error Then GUICtrlSetData($g_idLblStatus, "Error: ExecuteScript failed (error " & @error & ")")
    EndSwitch

    ; Poll mode: drain the queue every 100 ms (bounded batch - _WebView2_PollWebMessage
    ; pumps messages, so an unbounded drain would loop forever while the page streams)
    If TimerDiff($g_hPollTimer) >= 100 Then
        $g_hPollTimer = TimerInit()
        For $i = 1 To 32
            Local $sMessage = _WebView2_PollWebMessage($g_aWebView2)
            If @error Then ExitLoop
            $g_iPollCount += 1
            $g_sLastPollMsg = $sMessage
            GUICtrlSetData($g_idLblPoll, "[" & $g_iPollCount & " polled] " & StringLeft($sMessage, 90))
        Next
    EndIf
WEnd

_WebView2_Close($g_aWebView2)
GUIDelete($g_hMainGUI)
Exit 0

; ===============================================================================================================================
; Callback mode: called for every message the page posts, on the UI thread.
; ===============================================================================================================================
Func _OnWebMessage($sMessage, $sSource)
    $g_iCbCount += 1
    ; A page set with NavigateToString reports the source about:blank
    If $sSource = "about:blank" Then $g_iSourceCount += 1
    GUICtrlSetData($g_idLblCallback, "[" & $g_iCbCount & " received] " & StringLeft($sMessage, 90))

    ; Telemetry posts arrive as JSON ({type:'telemetry',speed:..,dist:..}) - pull the
    ; values out and mirror them in the status line every 10th message.
    If StringInStr($sMessage, '"telemetry"') Then
        Local $aSpeed = StringRegExp($sMessage, '"speed":(-?[0-9.]+)', 1)
        Local $aDist = StringRegExp($sMessage, '"dist":(-?[0-9.]+)', 1)
        If IsArray($aSpeed) And Mod($g_iCbCount, 10) = 0 Then _
            GUICtrlSetData($g_idLblStatus, "speed=" & $aSpeed[0] & "  dist=" & $aDist[0] & "  (from JavaScript, 100 ms stream)")
    ElseIf StringLeft($sMessage, 1) <> '{' Then
        ConsoleWrite("[Example_WebMessage] string message: " & $sMessage & @CRLF)
        GUICtrlSetData($g_idLblStatus, "String message received: " & StringLeft($sMessage, 80) & "  (source " & $sSource & ")")
    EndIf
EndFunc

; ===============================================================================================================================
; Proof helper: after 12 s it reports the receive counts of the demo page, the source of
; the messages and what the frames page delivers, then ends the run.
; ===============================================================================================================================
Func _ProofClose()
    AdlibUnregister("_ProofClose")
    ConsoleWrite("PROOF: callback=" & $g_iCbCount & " poll=" & $g_iPollCount & " last_poll=" & $g_sLastPollMsg & @CRLF)
    $g_sProofSink = "_Console"
    _ProofFact("the callback and the poll delivered messages", $g_iCbCount > 0 And $g_iPollCount > 0, _
            "callback=" & $g_iCbCount & " poll=" & $g_iPollCount)
    _ProofFact("every message names the source about:blank, the address of a page set with NavigateToString", _
            $g_iCbCount > 0 And $g_iSourceCount = $g_iCbCount, $g_iSourceCount & " of " & $g_iCbCount)
    _WebMessage_ProofFrames($g_aWebView2)
    If $g_iProofFailed = 0 Then
        ConsoleWrite("RESULT: ALL CHECKS PASSED" & @CRLF)
    Else
        ConsoleWrite("RESULT: " & $g_iProofFailed & " CHECK(S) FAILED" & @CRLF)
    EndIf
    Exit $g_iProofFailed
EndFunc

Func _Console($sLine)
    ConsoleWrite($sLine & @CRLF)
EndFunc   ; ==> _Console

; ===============================================================================================================================
; Demo page: streams telemetry JSON every 100 ms and can send a one-shot string / JSON
; message. window.chrome.webview.postMessage is the official bridge from the page to
; the host; _WebView2_SetMessageCallback / _WebView2_PollWebMessage deliver it in AutoIt.
; ===============================================================================================================================
Func _BuildDemoHtml()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html>'
    $sHtml &= '<html><head><meta charset="utf-8"><title>JavaScript to AutoIt</title>'
    $sHtml &= '<style>'
    $sHtml &= 'body{font-family:Segoe UI,Arial,sans-serif;background:#1e2430;color:#e8eaf0;margin:0;padding:18px 22px}'
    $sHtml &= 'h2{margin:0 0 12px 0;font-weight:600}'
    $sHtml &= '.row{margin:10px 0;font-size:20px}'
    $sHtml &= 'b{color:#7fd88f}'
    $sHtml &= 'button{background:#2f7dd1;color:#fff;border:0;border-radius:4px;padding:8px 16px;font-size:14px;margin:4px 8px 4px 0;cursor:pointer}'
    $sHtml &= 'button:hover{background:#3c8fe3}'
    $sHtml &= 'code{background:#2a3140;padding:2px 6px;border-radius:3px}'
    $sHtml &= '#log{margin-top:14px;font-size:13px;color:#9fb0c8;max-height:180px;overflow:auto}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<h2>JavaScript &#8594; AutoIt via window.chrome.webview.postMessage</h2>'
    $sHtml &= '<div class=row>speed: <b id=speed>0</b> km/h &nbsp;&nbsp; dist: <b id=dist>0</b> m</div>'
    $sHtml &= '<div>'
    $sHtml &= '<button id=btnString>Send string message</button>'
    $sHtml &= '<button id=btnJson>Send JSON object</button>'
    $sHtml &= '<button id=btnStream>Stop stream</button>'
    $sHtml &= '</div>'
    $sHtml &= '<p>Every 100 ms this page posts <code>{"type":"telemetry","speed":..,"dist":..}</code> to AutoIt.</p>'
    $sHtml &= '<div id=log></div>'
    $sHtml &= '<script>'
    $sHtml &= 'var speed=42,dist=0,timer=null,n=0;'
    $sHtml &= 'function post(v){window.chrome.webview.postMessage(v);}'
    $sHtml &= 'function tick(){speed=Math.round(20+30*Math.random());dist+=speed/36;'
    $sHtml &= 'document.getElementById("speed").textContent=speed;'
    $sHtml &= 'document.getElementById("dist").textContent=Math.round(dist);'
    $sHtml &= 'post({type:"telemetry",speed:speed,dist:Math.round(dist)});}'
    $sHtml &= 'function startStream(){if(timer)return;tick();timer=setInterval(tick,100);btnStream.textContent="Stop stream";}'
    $sHtml &= 'function stopStream(){clearInterval(timer);timer=null;btnStream.textContent="Start stream";}'
    $sHtml &= 'function toggleStream(){timer?stopStream():startStream();}'
    $sHtml &= 'function sendString(){n++;post("Hello from JavaScript #"+n);log("posted string #"+n);}'
    $sHtml &= 'function sendJson(){post({type:"greeting",text:"JSON works too"});log("posted JSON greeting");}'
    $sHtml &= 'function log(s){var el=document.getElementById("log");el.textContent=s+String.fromCharCode(10)+el.textContent;}'
    $sHtml &= 'var btnStream=document.getElementById("btnStream");'
    $sHtml &= 'btnStream.onclick=toggleStream;'
    $sHtml &= 'document.getElementById("btnString").onclick=sendString;'
    $sHtml &= 'document.getElementById("btnJson").onclick=sendJson;'
    $sHtml &= 'setTimeout(startStream,500);'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc
