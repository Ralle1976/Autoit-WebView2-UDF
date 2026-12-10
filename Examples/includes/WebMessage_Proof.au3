#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebMessage_Proof (support file of Example_WebMessage.au3)
; Description ...: The frames page behind the /proof switch of the web message example, and what it measures
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. After the 12 seconds of the demo page Example_WebMessage.au3
; hands the control to _WebMessage_ProofFrames.
;
; Five frames of a page set with _WebView2_NavigateToString try three posts each and
; tell the page about every try. Measured on runtime 158: a frame that posts with its
; own window.chrome.webview runs the call without an error, and nothing arrives at the
; callback. A frame of the origin of the page can post through the object of the
; top-level document (parent.chrome.webview): the message arrives, and its source is
; the address of the top-level document. The runtime does not promise this. The report
; prints what arrived, so a runtime that changes it stands out.
; ===============================================================================================================================

; The first three frames post with the object of the frame, the last two through the
; object of the top-level document
Global $g_aFrameId[5] = ["own-srcdoc", "own-blank", "own-data", "via-srcdoc", "via-blank"]
Global $g_aFrameKind[5] = ["srcdoc", "blank", "data", "srcdoc", "blank"]
Global $g_aFrameArrived[5] = [0, 0, 0, 0, 0]
Global $g_iOwnFrames = 3    ; the frames before this index post with the object of the frame
Global $g_sFrameSource = ""

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebMessage_ProofFrames
; Description ...: Loads the frames page, waits for the posts of the frames and reports what arrived
; Syntax ........: _WebMessage_ProofFrames($aWebView2)
; Remarks .......: Counts a failed check when the page did not load or a frame did not
;                  try its posts. What arrived is reported as information, not as a check.
; ===============================================================================================================================
Func _WebMessage_ProofFrames($aWebView2)
    ConsoleWrite("--- frames ---" & @CRLF)
    If Not _WebView2_SetMessageCallback($aWebView2, "_OnFrameMessage") Then
        _ProofFact("the frames page got its own callback", False, "error " & @error)
        Return
    EndIf

    _WebView2_NavigateToString($aWebView2, _FramePage())
    If @error Or Not _WebView2_WaitForNavigation($aWebView2, 15000) Then
        _ProofFact("the frames page loaded", False, "error " & @error)
        Return
    EndIf

    ; The frames post 300 ms apart: after 2.5 s every frame has tried three times
    Local $hWait = TimerInit()
    While TimerDiff($hWait) < 2500
        GUIGetMsg()
        Sleep(10)
    WEnd

    Local $sTries = _WebView2_ExecuteScript($aWebView2, "Object.keys(window.__tries).map(function(k){return k+'='+window.__tries[k]}).join(' ')")
    Local $iError = @error
    _ProofFact("the page counted the tries of the frames", $iError = 0, $iError ? "error " & $iError : "")
    If $iError Then Return
    $sTries = _WebView2_JsonUnquote($sTries)

    Local $sOwn = "", $sVia = "", $iTried = 0, $i, $aTries
    For $i = 0 To UBound($g_aFrameId) - 1
        $aTries = StringRegExp($sTries, $g_aFrameId[$i] & "=([0-9]+)", 1)
        If Not IsArray($aTries) Then ContinueLoop
        $iTried += Number($aTries[0])
        If $i < $g_iOwnFrames Then
            $sOwn &= _FrameArrived($i, $aTries[0]) & ", "
        Else
            $sVia &= _FrameArrived($i, $aTries[0]) & ", "
        EndIf
    Next
    _ProofFact("each frame tried its three posts", $iTried = 3 * UBound($g_aFrameId), $iTried & " tries")

    _ProofInfo("a post from a frame reaches the callback only through the window.chrome.webview object of the top-level document (measured on runtime 158; the runtime does not promise it)")
    _ProofInfo("with the object of the frame: " & StringTrimRight($sOwn, 2))
    _ProofInfo("through parent.chrome.webview: " & StringTrimRight($sVia, 2) & ", source " & $g_sFrameSource)
EndFunc   ; ==> _WebMessage_ProofFrames

; #FUNCTION# ====================================================================================================================
; Name ..........: _FrameArrived
; Description ...: One frame of the report: how many of its posts reached the callback
; ===============================================================================================================================
Func _FrameArrived($iFrame, $sTries)
    Return $g_aFrameId[$iFrame] & " " & $g_aFrameArrived[$iFrame] & " of " & $sTries
EndFunc   ; ==> _FrameArrived

; The callback of the frames page: counts the posts per frame and keeps the source
Func _OnFrameMessage($sMessage, $sSource)
    For $i = 0 To UBound($g_aFrameId) - 1
        If StringInStr($sMessage, '"f":"' & $g_aFrameId[$i] & '"') Then
            $g_aFrameArrived[$i] += 1
            $g_sFrameSource = $sSource
            Return
        EndIf
    Next
EndFunc   ; ==> _OnFrameMessage

; #FUNCTION# ====================================================================================================================
; Name ..........: _FramePage
; Description ...: A page with five frames that each try three posts. Every frame sits in a template of the page; the page counts what the frames try.
; ===============================================================================================================================
Func _FramePage()
    Local $sHtml = '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Frames</title></head><body>'
    $sHtml &= '<p>Five frames try to post. What reaches AutoIt is counted there.</p>'
    $sHtml &= '<script>window.__tries={};' & _
            'window.addEventListener("message",function(e){var m=/^try ([a-z-]+) #/.exec(String(e.data));' & _
            'if(m)window.__tries[m[1]]=(window.__tries[m[1]]||0)+1;});' & _
            'function add(id,kind){var html=document.getElementById(id).innerHTML;' & _
            'var f=document.createElement("iframe");f.width=150;f.height=20;document.body.appendChild(f);' & _
            'if(kind=="srcdoc")f.srcdoc=html;' & _
            'if(kind=="blank"){f.contentDocument.open();f.contentDocument.write(html);f.contentDocument.close();}' & _
            'if(kind=="data")f.src="data:text/html,"+encodeURIComponent(html);}</script>'

    Local $i
    For $i = 0 To UBound($g_aFrameId) - 1
        $sHtml &= _FrameTemplate($g_aFrameId[$i], $i < $g_iOwnFrames ? "window.chrome.webview" : "parent.chrome.webview")
    Next
    For $i = 0 To UBound($g_aFrameId) - 1
        $sHtml &= '<script>add("' & $g_aFrameId[$i] & '","' & $g_aFrameKind[$i] & '")</script>'
    Next
    Return $sHtml & '</body></html>'
EndFunc   ; ==> _FramePage

; #FUNCTION# ====================================================================================================================
; Name ..........: _FrameTemplate
; Description ...: The document of one frame, in a template of the page. The frame tells the page about every try before it posts.
; ===============================================================================================================================
Func _FrameTemplate($sId, $sObject)
    Local $sHtml = '<template id="' & $sId & '"><script>var n=0,t=setInterval(function(){n++;' & _
            'parent.postMessage("try ' & $sId & ' #"+n,"*");' & _
            $sObject & '.postMessage({type:"frame",f:"' & $sId & '",n:n});' & _
            'if(n>=3)clearInterval(t)},300);</script></template>'
    Return $sHtml
EndFunc   ; ==> _FrameTemplate

; ===============================================================================================================================
; End of WebMessage_Proof.au3
; ===============================================================================================================================
