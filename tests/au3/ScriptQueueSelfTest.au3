#include "..\..\Include\WebView2_ScriptQueue.au3"
#include "..\..\Include\WebView2_Execute.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: ScriptQueueSelfTest
; Description ...: Self-test of the script queue (Include/WebView2_ScriptQueue.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: that every request has its own handler object
; which carries its number, that an answer reaches the request it belongs to and no
; other, that the late answer of a script nobody waits for any more stays away from the
; next call, that the callback of an asynchronous call is called with the answer, and
; how long a row lives: from its call to the hand-over of its answer.
;
; The runtime is replaced by a call of the Invoke function with the pointer of the
; handler object and a result text in memory - the same two values the runtime passes.
; The wiring to the runtime (ExecuteScript, the handler of the page) is covered live by
; Examples/Example_ScriptQueue.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/ScriptQueueSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_sSeenResult = ""
Global $g_bSeenSuccess = False
Global $g_iSeenCalls = 0
; The requests the timer answers
Global $g_iLate = 0, $g_iWaiting = 0, $g_iOther = 0, $g_iExtra = 0
Global $g_iTimerStep = 0

_TestCapacity()
_TestRequests()
_TestAnswerOfOwnRequest()
_TestLateAnswerStaysAway()
_TestTimeoutAndFailure()
_TestCallback()
_TestUnknownRequest()
_TestPublicEntry()
_TestWaitByNumber()
_TestLifecycle()
_TestPending()
_TestClosing()
_TestQuietScript()
Exit _SelfTestDone("scriptqueue-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCapacity
; Description ...: The capacity of the queue doubles instead of growing by one row
; Remarks .......: Runs first, while the queue is empty: 1 000 requests start with a
;                  capacity of one row and double it ten times up to 1 024. Growing by
;                  one row each time copies the whole array 999 times.
; ===============================================================================================================================
Func _TestCapacity()
    Local $iLast = 0, $i
    For $i = 1 To 1000
        $iLast = _WV2SQ_New()
    Next
    _SelfTestCheck(UBound($__g_aWV2SQ_Rows) = 1024, "1 000 requests let the capacity grow ten times, by doubling")

    ; Taken out from the back: the count can go down after every one
    For $i = 1 To 1000
        _WV2SQ_Drop($iLast)
        $iLast -= 1
    Next
EndFunc   ; ==> _TestCapacity

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestRequests
; Description ...: Every request has a number of its own and a handler object that carries it
; ===============================================================================================================================
Func _TestRequests()
    Local $iFirst = _WV2SQ_New()
    Local $iFirstError = @error
    Local $iSecond = _WV2SQ_New()

    _SelfTestCheck($iFirstError = 0 And $iFirst >= 1, "a request gets a number")
    _SelfTestCheck($iSecond > $iFirst, "the next request gets a higher number")
    _SelfTestCheck(_WebView2_ScriptQueuePending() = 2, "both requests are in the queue")

    ; The number has to be readable through the pointer the runtime gets back
    Local $pHandler = _WV2SQ_Handler($iFirst)
    _SelfTestCheck($pHandler <> 0, "a request has a handler object")
    Local $tObject = DllStructCreate("ptr;int64", $pHandler)
    _SelfTestCheck(DllStructGetData($tObject, 2) = $iFirst, "the handler object carries the number of its request")
    _SelfTestCheck(DllStructGetData($tObject, 1) <> 0, "the handler object points at the vtable")

    ; Two requests never share one object: that is what keeps their answers apart
    _SelfTestCheck(_WV2SQ_Handler($iSecond) <> $pHandler, "every request has its own handler object")

    _WV2SQ_Drop($iFirst)
    _WV2SQ_Drop($iSecond)
    _SelfTestCheck(_WebView2_ScriptQueuePending() = 0, "a dropped request leaves the queue")
EndFunc   ; ==> _TestRequests

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestAnswerOfOwnRequest
; Description ...: An answer reaches the request it belongs to
; ===============================================================================================================================
Func _TestAnswerOfOwnRequest()
    Local $iId = _WV2SQ_New()
    _Answer($iId, 0, '"first"')

    Local $sResult = _WV2SQ_Wait($iId, 200)
    Local $iError = @error
    _SelfTestCheck($iError = 0, "the wait of an answered request succeeds")
    _SelfTestSame($sResult, '"first"', "the wait returns the answer of its own request")
    _SelfTestCheck(_WebView2_ScriptQueuePending() = 0, "an answered request leaves the queue")
EndFunc   ; ==> _TestAnswerOfOwnRequest

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestLateAnswerStaysAway
; Description ...: The late answer of a script that timed out never becomes the result of the next call
; Remarks .......: This is the case the queue exists for: the first request ran out of
;                  time, the page answers later, and a second call waits in between.
; ===============================================================================================================================
Func _TestLateAnswerStaysAway()
    Local $iLate = _WV2SQ_New()
    Local $sNothing = _WV2SQ_Wait($iLate, 60)
    Local $iTimeoutError = @error, $iTimeoutExtended = @extended
    _SelfTestCheck($iTimeoutError = 2 And $iTimeoutExtended = 0, "a request without an answer times out")
    _SelfTestSame($sNothing, "", "a timed out request returns no text")

    ; The second call starts while the first one is still running in the page
    Local $iNext = _WV2SQ_New()
    _SelfTestCheck(_WV2SQ_Row($iNext) >= 0, "the next call has a row of its own")

    ; Now the page answers the first script
    _Answer($iLate, 0, '"late"')

    Local $iRow = _WV2SQ_Row($iNext)
    _SelfTestCheck($iRow >= 0 And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN, "the late answer does not reach the waiting call")

    ; The answer is handed over to nobody. The row is still there: it never goes inside
    ; the answer of the runtime, which is calling the handler object of that row
    _SelfTestCheck(_WV2SQ_Row($iLate) >= 0, "the row of the late answer is still there")

    ; The page answers the second script: it gets its own result
    _Answer($iNext, 0, '"own"')
    Local $sResult = _WV2SQ_Wait($iNext, 200)
    _SelfTestSame($sResult, '"own"', "the waiting call returns the answer of its own script")

    ; The next request finds the row gone: it went at the end of the answer before it
    Local $iExtra = _WV2SQ_New()
    _SelfTestCheck(_WV2SQ_Row($iLate) < 0, "the next request prunes the row of the late answer")
    _Answer($iExtra, 0, '"extra"')
    _WV2SQ_Wait($iExtra, 200)
EndFunc   ; ==> _TestLateAnswerStaysAway

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestTimeoutAndFailure
; Description ...: A completion that reports a failure is told apart from a timeout
; ===============================================================================================================================
Func _TestTimeoutAndFailure()
    Local $iFailed = _WV2SQ_New()
    _Answer($iFailed, 0x80004005, "")

    Local $sResult = _WV2SQ_Wait($iFailed, 200)
    Local $iError = @error, $iExtended = @extended
    _SelfTestCheck($iError = 3, "a failed completion is reported")
    _SelfTestCheck($iExtended = 0x80004005, "the HRESULT of the failed completion is kept")
    _SelfTestSame($sResult, "", "a failed completion returns no text")
EndFunc   ; ==> _TestTimeoutAndFailure

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallback
; Description ...: The callback of an asynchronous call gets the answer; a request nobody waits for gets none
; ===============================================================================================================================
Func _TestCallback()
    $g_sSeenResult = ""
    $g_bSeenSuccess = False
    $g_iSeenCalls = 0

    Local $iId = _WV2SQ_New("_CaptureAnswer")
    _Answer($iId, 0, '"async"')
    _SelfTestCheck($g_iSeenCalls = 1, "the callback of an asynchronous call is called once")
    _SelfTestSame($g_sSeenResult, '"async"', "the callback gets the result text")
    _SelfTestCheck($g_bSeenSuccess = True, "the callback is told that the script succeeded")

    ; A failed completion reaches the callback as well
    $g_iSeenCalls = 0
    Local $iFailed = _WV2SQ_New("_CaptureAnswer")
    _Answer($iFailed, 0x80004005, "")
    _SelfTestCheck($g_iSeenCalls = 1 And $g_bSeenSuccess = False, "a failed completion tells the callback so")

    ; A request that timed out must not call its callback any more
    $g_iSeenCalls = 0
    Local $iAbandoned = _WV2SQ_New("_CaptureAnswer")
    _WV2SQ_Wait($iAbandoned, 60)
    _Answer($iAbandoned, 0, '"late"')
    _SelfTestCheck($g_iSeenCalls = 0, "a callback of a request that timed out is not called")

    ; Without a callback nothing is called, and nobody reads the answer
    $g_iSeenCalls = 0
    Local $iSilent = _WV2SQ_New(0, 0, False)
    _Answer($iSilent, 0, '"silent"')
    _SelfTestCheck($g_iSeenCalls = 0, "a request without a callback calls nothing")
EndFunc   ; ==> _TestCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestUnknownRequest
; Description ...: An answer to an object that is not in the queue is dropped
; ===============================================================================================================================
Func _TestUnknownRequest()
    Local $iId = _WV2SQ_New()
    _WV2SQ_Drop($iId)

    Local $pHandler = _WV2SQ_Handler($iId)
    _SelfTestCheck($pHandler = 0, "a dropped request has no handler object")

    Local $sResult = _WV2SQ_Wait($iId, 60)
    _SelfTestCheck(@error = 1, "waiting for an unknown request is refused")

    ; An Invoke with a pointer the queue does not know must not touch a row
    Local $tObject = DllStructCreate("ptr;int64")
    DllStructSetData($tObject, 1, 1)
    DllStructSetData($tObject, 2, 999999)
    Local $iBefore = _WebView2_ScriptQueuePending()
    Local $hResult = _WV2SQ_Invoke(DllStructGetPtr($tObject), 0, 0)
    _SelfTestCheck($hResult = $WV2_S_OK, "an answer to an unknown object is answered with S_OK")
    _SelfTestCheck(_WebView2_ScriptQueuePending() = $iBefore, "an answer to an unknown object leaves the queue alone")
EndFunc   ; ==> _TestUnknownRequest

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestPublicEntry
; Description ...: The public entry refuses a callback that is no function, before it touches a WebView2
; Remarks .......: A text that is no function name compares equal to 0 in AutoIt, so a guard
;                  written as "$fCallback <> 0" would never refuse a name.
; ===============================================================================================================================
Func _TestPublicEntry()
    Local $bRefused = _WebView2_ExecuteScriptAsync(0, "1", "_NoSuchCallback")
    Local $iError = @error
    _SelfTestCheck($bRefused = False And $iError = 4, "an undefined callback name is refused with error 4")

    $bRefused = _WebView2_ExecuteScriptAsync(0, "1", 5)
    $iError = @error
    _SelfTestCheck($bRefused = False And $iError = 4, "a number as a callback is refused with error 4")

    $bRefused = _WebView2_ExecuteScriptAsync(0, "1", "_CaptureAnswer()")
    $iError = @error
    _SelfTestCheck($bRefused = False And $iError = 4, "a name with parentheses is refused with error 4")

    ; A callback that passes the guard reaches the next step: without a WebView2 that is error 1
    Local $bAccepted = _WebView2_ExecuteScriptAsync(0, "1", "_CaptureAnswer")
    $iError = @error
    _SelfTestCheck($bAccepted = False And $iError = 1, "a defined callback name passes the guard and fails at the WebView2")
EndFunc   ; ==> _TestPublicEntry

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWaitByNumber
; Description ...: A wait reads its row by the number of its request, never by a position it kept
; Remarks .......: Measured on the runtime (M9): the late answer of an abandoned request
;                  and a callback that places a new request while another call waits.
;                  Rows do not move, so a kept position goes wrong only where a row is
;                  released and taken by the next request while the wait points at it:
;                  a request whose call gave up is waited for again. The timer stands in
;                  for the runtime and runs while the wait sleeps.
; ===============================================================================================================================
Func _TestWaitByNumber()
    ; The call gave up and is back: the late answer goes to nobody, the next request
    ; takes the row - its answer is not the answer of this wait
    $g_iLate = _WV2SQ_New()
    _WV2SQ_Wait($g_iLate, 30)
    $g_iTimerStep = 1
    AdlibRegister("_TimerPlaysRuntime", 20)
    Local $sAgain = _WV2SQ_Wait($g_iLate, 2000)
    Local $iAgain = @error
    AdlibUnregister("_TimerPlaysRuntime")
    _WV2SQ_Drop($g_iExtra)

    ; A neighbouring row is cleaned up while the wait sleeps: the answer is its own
    $g_iLate = _WV2SQ_New()
    _WV2SQ_Wait($g_iLate, 30)
    $g_iWaiting = _WV2SQ_New()
    $g_iOther = _WV2SQ_New()

    $g_iTimerStep = 3
    AdlibRegister("_TimerPlaysRuntime", 20)
    Local $sResult = _WV2SQ_Wait($g_iWaiting, 2000)
    AdlibUnregister("_TimerPlaysRuntime")

    _SelfTestCheck($sAgain = "" And $iAgain <> 0 And $sResult = '"own"', _
            "a wait is not moved by a cleaned-up neighbour and never takes the answer of the request that took its row")

    _WV2SQ_Drop($g_iOther)
    _WV2SQ_Drop($g_iExtra)
EndFunc   ; ==> _TestWaitByNumber

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestLifecycle
; Description ...: A row lives from its call to the hand-over of its answer
; Remarks .......: The content is free right after the hand-over. The row itself goes at
;                  the next cleanup point - never inside the answer of the runtime that
;                  is calling its handler, because that handler object is still in use.
; ===============================================================================================================================
Func _TestLifecycle()
    $g_iSeenCalls = 0
    Local $iAsync = _WV2SQ_New("_CaptureAnswer")
    Local $iOther = _WV2SQ_New()
    _Answer($iAsync, 0, '"handed over"')

    ; Handed over to the callback: text and callback are free, the row is still there
    Local $iRow = _WV2SQ_Row($iAsync)
    Local $bFreed = $g_iSeenCalls = 1 And $iRow >= 0 And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = "" And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK] = 0

    ; The end of the answer of another request is the next cleanup point
    _Answer($iOther, 0, '"other"')
    _SelfTestCheck($bFreed And _WV2SQ_Row($iAsync) < 0, "after the hand-over the content of a row is free and the row goes at the next cleanup point")

    ; A waiting call takes its answer over the same way
    _WV2SQ_Wait($iOther, 200)
EndFunc   ; ==> _TestLifecycle

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestPending
; Description ...: The public count reports the requests that have not answered yet
; ===============================================================================================================================
Func _TestPending()
    Local $iOpen = _WebView2_ScriptQueuePending()
    _SelfTestCheck($iOpen = 0 And @error = 0 And @extended = 0, "the count of a queue without open requests is 0 and reports no error")

    Local $iStillOpen = _WV2SQ_New()
    Local $iAnswered = _WV2SQ_New()
    _Answer($iAnswered, 0, '"counted"')
    _SelfTestCheck(_WebView2_ScriptQueuePending() = 1, "the count reports only the requests without an answer")

    _Answer($iStillOpen, 0, '"closed"')
    _WV2SQ_Wait($iStillOpen, 200)
    _WV2SQ_Wait($iAnswered, 200)
EndFunc   ; ==> _TestPending

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestClosing
; Description ...: A closing instance gets no callback any more, and what never answers stays
; Remarks .......: Stands in for _WebView2_Close: it announces the instance to the queue,
;                  the runtime answers with null, and the cleanup at the end of Close runs.
; ===============================================================================================================================
Func _TestClosing()
    $g_iSeenCalls = 0
    Local $iClosed = _WV2SQ_New("_CaptureAnswer", 1234)
    _WV2SQ_Closing(1234)
    _Answer($iClosed, 0, 'null')
    _WV2SQ_Prune()
    Local $bGone = $g_iSeenCalls = 0 And _WV2SQ_Row($iClosed) < 0

    ; A close that fails takes the announcement back
    Local $iFailed = _WV2SQ_New("_CaptureAnswer", 1234)
    _WV2SQ_Closing(1234)
    _WV2SQ_Reopen(1234)
    _Answer($iFailed, 0, '"still open"')
    _SelfTestCheck($bGone And $g_iSeenCalls = 1 And $g_sSeenResult = '"still open"', "a closed instance gets no callback and loses the answered row; a failed close takes that back")

    Local $iKept = _WV2SQ_New(0, 5678)
    _WV2SQ_Closing(5678)
    _WV2SQ_Prune()
    _SelfTestCheck(_WV2SQ_Row($iKept) >= 0 And _WV2SQ_Handler($iKept) <> 0 And _WebView2_ScriptQueuePending() = 1, "a closed instance whose request never answers keeps its row and its handler object and stays counted")
EndFunc   ; ==> _TestClosing

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestQuietScript
; Description ...: Nothing piles up: a script that waits for nothing ends with one empty row at most
; ===============================================================================================================================
Func _TestQuietScript()
    ; An answer that arrived and whose caller gives the request up goes at once
    Local $iGivenUp = _WV2SQ_New()
    _Answer($iGivenUp, 0, '"unwanted"')
    _WV2SQ_Drop($iGivenUp)

    Local $iSync = _WV2SQ_New()
    _Answer($iSync, 0, '"last"')
    _WV2SQ_Wait($iSync, 200)

    Local $iFinished = 0, $iWithContent = 0, $i
    For $i = 0 To $__g_iWV2SQ_Count - 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FINISHED Then $iFinished += 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_RESULT] <> "" Then $iWithContent += 1
    Next
    _SelfTestCheck($iFinished <= 1 And $iWithContent = 0 And _WV2SQ_Row($iGivenUp) < 0, "a quiet script ends with at most one finished row without content")
EndFunc   ; ==> _TestQuietScript

; --- helpers of the self-test ---------------------------------------------------------------

; #FUNCTION# ====================================================================================================================
; Name ..........: _Answer
; Description ...: Let the runtime answer: call Invoke with the handler object of the request
; Parameters ....: $iId     - the request
;                  $hResult - the HRESULT the completion reports
;                  $sText   - the result text, JSON
; ===============================================================================================================================
Func _Answer($iId, $hResult, $sText)
    Local $tText = DllStructCreate("wchar[" & (StringLen($sText) + 2) & "]")
    DllStructSetData($tText, 1, $sText)
    _WV2SQ_Invoke(_WV2SQ_Handler($iId), $hResult, DllStructGetPtr($tText))
EndFunc   ; ==> _Answer

; --- callbacks used by the queue checks (never called by the runtime here) --------------------

Func _CaptureAnswer($sResult, $bSuccess)
    $g_sSeenResult = $sResult
    $g_bSeenSuccess = $bSuccess
    $g_iSeenCalls += 1
EndFunc   ; ==> _CaptureAnswer

; The timer stands in for the runtime: it runs while the wait sleeps
Func _TimerPlaysRuntime()
    If $g_iTimerStep = 1 Then
        ; The page answers the abandoned request, then a new request takes its row and
        ; gets an answer of its own
        $g_iTimerStep = 2
        _Answer($g_iLate, 0, '"late"')
        $g_iExtra = _WV2SQ_New()
        _Answer($g_iExtra, 0, '"extra"')
        Return
    EndIf
    If $g_iTimerStep = 3 Then
        ; First the page answers the abandoned request and another one, then a new
        ; request prunes the abandoned row
        $g_iTimerStep = 4
        _Answer($g_iLate, 0, '"late"')
        _Answer($g_iOther, 0, '"other"')
        $g_iExtra = _WV2SQ_New()
        Return
    EndIf
    AdlibUnregister("_TimerPlaysRuntime")
    _Answer($g_iWaiting, 0, '"own"')
EndFunc   ; ==> _TimerPlaysRuntime

; ===============================================================================================================================
; End of ScriptQueueSelfTest.au3
; ===============================================================================================================================
