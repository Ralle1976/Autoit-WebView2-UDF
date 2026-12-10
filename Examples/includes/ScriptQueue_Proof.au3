#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: ScriptQueue_Proof (support file of Example_ScriptQueue.au3)
; Description ...: The checks behind the /proof switch of the script queue example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_ScriptQueue.au3 loads the demo page and hands the
; control, the window, the name of the function that takes a report line, the name of
; the function that writes the rail and the name of the function that ends the run to
; _ScriptQueue_RunProof. The soak behind /soak lives in ScriptQueue_Soak.au3.
;
; The checks call the public functions. The console line of a refusal is counted by the
; UDF in $__g_iWV2RE_Lines, so its step counts from the moment it begins.
; ===============================================================================================================================

Global $g_sQueueRail = ""         ; takes the progress lines of the window
Global $g_sQueueAbort = "_Abort"
Global $g_aQueueControl = 0       ; the control of the checks, for the callback that needs it

; What the callback of an asynchronous call received
Global $g_sCallbackResult = ""
Global $g_bCallbackSuccess = False
Global $g_iCallbackCalls = 0
Global $g_sCallbackLog = ""
; The first control answers while another one closes; a control that hangs or closes
; must not call back any more
Global $g_iFirstCalls = 0
Global $g_iOtherCalls = 0
; What the message callback got for a waiting call of its own
Global $g_iMessageCalls = 0
Global $g_iRefusedError = 0
Global $g_iRefusedExtended = 0
Global $g_iRefusedMs = 0
Global $g_iRefusedPageError = 0
Global $g_iRefusedPageExtended = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _ScriptQueue_RunProof
; Description ...: Runs the checks of /proof on the loaded page
; Syntax ........: _ScriptQueue_RunProof($aWebView2, $hParent, $sSink, $sRail, $sAbort)
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _ScriptQueue_RunProof($aWebView2, $hParent, $sSink, $sRail, $sAbort)
    $g_sProofSink = $sSink
    $g_sQueueRail = $sRail
    $g_sQueueAbort = $sAbort
    $g_aQueueControl = $aWebView2
    $g_iProofFailed = 0
    $g_iProofPassed = 0

    ; 1. an ordinary call answers with its own result
    Local $sResult = _WebView2_ExecuteScript($aWebView2, "1 + 1", 5000)
    _ProofFact("a call returns its own result", $sResult = "2", $sResult)
    _ProofFact("the queue is empty after a call", _Open() = 0, _Open() & " open")

    ; 2. a script that runs longer than its timeout: the call gives up, the page keeps running
    Local $sLate = _WebView2_ExecuteScript($aWebView2, _SlowScript("LATE", 800), 200)
    Local $iError = @error, $iExtended = @extended
    _ProofFact("a script that runs too long ends with error 4", $iError = 4, "error " & $iError)
    _ProofFact("a timeout carries no HRESULT", $iExtended = 0, $iExtended)
    _ProofFact("a timed out call returns no text", $sLate = "", $sLate)
    _ProofFact("the request of the slow script stays open", _Open() = 1, _Open() & " open")

    ; 3. the next call waits for its own answer - this is the case the queue exists for
    Local $sOwn = _WebView2_ExecuteScript($aWebView2, "'OWN'", 10000)
    Local $iOwnError = @error
    _ProofFact("the next call succeeds", $iOwnError = 0, "error " & $iOwnError)
    _ProofFact("the next call returns its own result", $sOwn = '"OWN"', $sOwn)
    _ProofFact("the next call did not get the late answer", $sOwn <> '"LATE"', $sOwn)

    ; 4. the slow script really ran to the end in the page, and its answer was dropped
    Local $sDone = _WebView2_ExecuteScript($aWebView2, "window.__slowDone === true", 5000)
    _ProofFact("the slow script ran to the end", $sDone = "true", $sDone)
    _ProofFact("the queue is empty again", _Open() = 0, _Open() & " open")

    ; 5. three slow scripts in a row: no answer of an earlier one reaches a later call
    Local $aAnswers[3]
    Local $k
    For $k = 0 To 2
        _WebView2_ExecuteScript($aWebView2, _SlowScript("LATE" & $k, 400), 100)
        $aAnswers[$k] = _WebView2_ExecuteScript($aWebView2, "'OWN" & $k & "'", 10000)
    Next
    _ProofFact("three calls after three timeouts answer for themselves", $aAnswers[0] = '"OWN0"' And $aAnswers[1] = '"OWN1"' And $aAnswers[2] = '"OWN2"', $aAnswers[0] & " " & $aAnswers[1] & " " & $aAnswers[2])

    ; 6. the callback of an asynchronous call gets the answer
    $g_iCallbackCalls = 0
    $g_sCallbackResult = ""
    _ProofFact("an asynchronous call is accepted", _WebView2_ExecuteScriptAsync($aWebView2, "'ASYNC'", "_OnAnswer"))
    ; the waiting call pumps the messages, so the answer of the asynchronous one arrives
    _WebView2_ExecuteScript($aWebView2, "1", 5000)
    _ProofFact("the callback was called", $g_iCallbackCalls = 1, $g_iCallbackCalls & " call(s)")
    _ProofFact("the callback got the result", $g_sCallbackResult = '"ASYNC"', $g_sCallbackResult)
    _ProofFact("the callback was told it succeeded", $g_bCallbackSuccess = True)

    ; 7. a callback that is no function is refused
    Local $bRefused = _WebView2_ExecuteScriptAsync($aWebView2, "1", "_NoSuchCallback")
    Local $iRefusedError = @error
    _ProofFact("a callback that is no function is refused", ($bRefused = False) And ($iRefusedError = 4), "error " & $iRefusedError)

    ; 8. without a callback nothing is collected - and nothing stays open
    $g_iCallbackCalls = 0
    _ProofFact("an asynchronous call without a callback is accepted", _WebView2_ExecuteScriptAsync($aWebView2, "'SILENT'"))
    _WebView2_ExecuteScript($aWebView2, "1", 5000)
    _ProofFact("no callback was called", $g_iCallbackCalls = 0, $g_iCallbackCalls & " call(s)")
    _ProofFact("an asynchronous call without a callback leaves nothing open", _Open() = 0, _Open() & " open")

    ; 9. three asynchronous calls with a callback: every callback runs once
    $g_iCallbackCalls = 0
    $g_sCallbackLog = ""
    _WebView2_ExecuteScriptAsync($aWebView2, "'A'", "_OnAnswer")
    _WebView2_ExecuteScriptAsync($aWebView2, "'B'", "_OnAnswer")
    _WebView2_ExecuteScriptAsync($aWebView2, "'C'", "_OnAnswer")
    _WebView2_ExecuteScript($aWebView2, "1", 5000)
    _ProofFact("three asynchronous calls call their callback once each and leave nothing open", _
            $g_iCallbackCalls = 3 And StringInStr($g_sCallbackLog, '"A"') And StringInStr($g_sCallbackLog, '"B"') And StringInStr($g_sCallbackLog, '"C"') And _Open() = 0, _
            $g_iCallbackCalls & " call(s): " & $g_sCallbackLog & "| " & _Open() & " open")

    ; 10. a call that runs into its timeout is open until its late answer arrives - with no new call
    _WebView2_ExecuteScript($aWebView2, _SlowScript("LATE2", 800), 200)
    Local $iOpenAfterTimeout = _Open()
    Sleep(1200) ; Sleep pumps the messages, so the late answer arrives now
    _ProofFact("a timed out call counts as open until its late answer arrives without a new call", _
            $iOpenAfterTimeout = 1 And _Open() = 0, $iOpenAfterTimeout & " open after the timeout, " & _Open() & " open 1.2 s later")

    ; 11. closing a control that still has an open request, while the first control answers
    Local $aC = _SecondControl($hParent)
    $g_iOtherCalls = 0
    $g_iFirstCalls = 0
    _WebView2_ExecuteScriptAsync($aC, _SlowScript("C", 5000), "_OnOther")
    _WebView2_ExecuteScript($aC, _SlowScript("C", 5000), 300)
    _WebView2_ExecuteScriptAsync($aWebView2, _SlowScript("D", 600), "_OnFirst")
    Local $bClosed = _WebView2_Close($aC)
    Local $iOpenAfterClose = _Open()
    Sleep(2000)
    _ProofFact("closing a control with an open request calls no callback in Close or within 2 s after", _
            $bClosed And $g_iOtherCalls = 0, $g_iOtherCalls & " call(s)")
    ; The control that closes had two open requests: one left at most means they are gone,
    ; whether the first control answered already or not (that depends on how long Close took)
    _ProofFact("the closed control is no longer counted and the first one keeps answering", _
            $iOpenAfterClose <= 1 And $g_iFirstCalls = 1, $iOpenAfterClose & " open after Close, " & $g_iFirstCalls & " call(s) from the first control")

    ; 12. a renderer that hangs for good: the wait ends, Close returns, nothing is left open
    Local $aE = _SecondControl($hParent)
    $g_iOtherCalls = 0
    _WebView2_ExecuteScriptAsync($aE, "while(true){}", "_OnOther")
    _WebView2_ExecuteScript($aE, "while(true){}", 300)
    Local $iHangError = @error
    Local $bHangClosed = _WebView2_Close($aE)
    Sleep(500)
    _ProofFact("a hanging renderer: the wait ends with error 4, Close returns, no callback runs, nothing stays open", _
            $iHangError = 4 And $bHangClosed And $g_iOtherCalls = 0 And _Open() = 0, _
            "error " & $iHangError & ", " & $g_iOtherCalls & " call(s), " & _Open() & " open")

    ; 13. a waiting call from inside a callback of the UDF is refused at once: no answer can
    ;     arrive while the callback runs. The message callback stands for every callback.
    _WebView2_SetMessageCallback($aWebView2, "_OnMessage")
    Local $iLinesBefore = $__g_iWV2RE_Lines
    _WebView2_ExecuteScriptAsync($aWebView2, "window.chrome.webview.postMessage('refuse')")
    ; Waiting calls pump the messages until the message of the page has arrived
    Local $hWatch = TimerInit()
    While $g_iMessageCalls = 0 And TimerDiff($hWatch) < 5000
        _WebView2_ExecuteScript($aWebView2, "1", 5000)
    WEnd
    _WebView2_SetMessageCallback($aWebView2, False)
    _ProofFact("a waiting script call from inside the message callback is refused at once, the page function too, with one console line", _
            $g_iMessageCalls = 1 And $g_iRefusedError = 4 And $g_iRefusedExtended = 0x80010001 And $g_iRefusedMs < 200 And _
            $g_iRefusedPageError = 4 And $g_iRefusedPageExtended = 0x80010001 And $__g_iWV2RE_Lines = $iLinesBefore + 1, _
            "error " & $g_iRefusedError & "/0x" & Hex($g_iRefusedExtended) & " after " & Int($g_iRefusedMs) & " ms, page function " & _
            $g_iRefusedPageError & "/0x" & Hex($g_iRefusedPageExtended) & ", " & ($__g_iWV2RE_Lines - $iLinesBefore) & " console line(s), " & _
            $g_iMessageCalls & " callback(s)")

    ; The page shows what was measured, so the picture carries the numbers
    Local $sReadout = "slow script: timeout, error 4 | next call: " & $sOwn & " | " & _
            "three after three timeouts: " & $aAnswers[0] & " " & $aAnswers[1] & " " & $aAnswers[2] & " | " & _
            "callback: " & $g_sCallbackResult & " | from the callback: " & $g_iRefusedError & "/0x" & Hex($g_iRefusedExtended) & _
            " after " & Int($g_iRefusedMs) & " ms | queue open: " & _Open() & " | checks failed: " & $g_iProofFailed
    _WebView2_ExecuteScript($aWebView2, "document.getElementById('readout').textContent = " & _WebView2_JsonQuote($sReadout))
    Return $g_iProofFailed
EndFunc   ; ==> _ScriptQueue_RunProof

; ===============================================================================================================================
; The helpers of the checks
; ===============================================================================================================================
Func _SlowScript($sAnswer, $iMs)
    Return "(function(){var t=Date.now();while(Date.now()-t<" & $iMs & "){};window.__slowDone=true;return " & _WebView2_JsonQuote($sAnswer) & ";})()"
EndFunc   ; ==> _SlowScript

; How many requests have not answered yet, over every control of the script
Func _Open()
    Return _WebView2_ScriptQueuePending()
EndFunc   ; ==> _Open

; A control of its own for the cases that close it. It lies over the first one, which
; keeps working underneath - the picture is taken from the page, not from the screen.
Func _SecondControl($hParent)
    Local $aWebView2 = _WebView2_Create($hParent, 0, 90, 1040, 610)
    If @error Then Call($g_sQueueAbort, "a second WebView2 control was not created (error " & @error & ")")
    _WebView2_NavigateToString($aWebView2, "<!DOCTYPE html><html><body>second control</body></html>")
    If @error Or Not _WebView2_WaitForNavigation($aWebView2, 15000) Then Call($g_sQueueAbort, "the page of the second control did not load")
    Return $aWebView2
EndFunc   ; ==> _SecondControl

; The rail of the window takes the line when the run handed one over
Func _QueueRail($sLine)
    If $g_sQueueRail <> "" Then Call($g_sQueueRail, $sLine)
EndFunc   ; ==> _QueueRail

; ===============================================================================================================================
; The callbacks
; ===============================================================================================================================
; The callbacks of the asynchronous calls
Func _OnAnswer($sResult, $bSuccess)
    $g_sCallbackResult = $sResult
    $g_bCallbackSuccess = $bSuccess
    $g_iCallbackCalls += 1
    $g_sCallbackLog &= $sResult & " "
    _QueueRail("Callback: " & $sResult & " (success: " & ($bSuccess ? "yes" : "no") & ")")
EndFunc   ; ==> _OnAnswer

Func _OnFirst($sResult, $bSuccess)
    $g_iFirstCalls += 1
EndFunc   ; ==> _OnFirst

Func _OnOther($sResult, $bSuccess)
    $g_iOtherCalls += 1
EndFunc   ; ==> _OnOther

; A waiting call from inside the message callback: a limit of 1000 ms is never waited
Func _OnMessage($sMessage)
    Local $hTimer = TimerInit()
    _WebView2_ExecuteScript($g_aQueueControl, "1 + 1", 1000)
    $g_iRefusedError = @error
    $g_iRefusedExtended = @extended
    $g_iRefusedMs = TimerDiff($hTimer)
    _WebView2_ElementExists($g_aQueueControl, "#readout")
    $g_iRefusedPageError = @error
    $g_iRefusedPageExtended = @extended
    $g_iMessageCalls += 1
EndFunc   ; ==> _OnMessage

; ===============================================================================================================================
; End of ScriptQueue_Proof.au3
; ===============================================================================================================================
