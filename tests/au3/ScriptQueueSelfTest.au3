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
; other, that the answer of a script nobody waits for any more stays in its own row,
; and that the callback of an asynchronous call is called with the answer.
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

_TestRequests()
_TestAnswerOfOwnRequest()
_TestLateAnswerStaysAway()
_TestTimeoutAndFailure()
_TestCallback()
_TestUnknownRequest()
_TestPublicEntry()
_TestWaitByNumber()
Exit _SelfTestDone("scriptqueue-selftest")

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
    _SelfTestCheck(_WV2SQ_Pending() = 2, "both requests are in the queue")

    ; The number has to be readable through the pointer the runtime gets back
    Local $pHandler = _WV2SQ_Handler($iFirst)
    _SelfTestCheck($pHandler <> 0, "a request has a handler object")
    Local $tObject = DllStructCreate("ptr;uint", $pHandler)
    _SelfTestCheck(DllStructGetData($tObject, 2) = $iFirst, "the handler object carries the number of its request")
    _SelfTestCheck(DllStructGetData($tObject, 1) <> 0, "the handler object points at the vtable")

    ; Two requests never share one object: that is what keeps their answers apart
    _SelfTestCheck(_WV2SQ_Handler($iSecond) <> $pHandler, "every request has its own handler object")

    _WV2SQ_Drop($iFirst)
    _WV2SQ_Drop($iSecond)
    _SelfTestCheck(_WV2SQ_Pending() = 0, "a dropped request leaves the queue")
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
    _SelfTestCheck(_WV2SQ_Pending() = 0, "an answered request leaves the queue")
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
    _SelfTestCheck($iRow >= 0 And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_DONE] = False, "the late answer does not reach the waiting call")

    ; The page answers the second script: it gets its own result
    _Answer($iNext, 0, '"own"')
    Local $sResult = _WV2SQ_Wait($iNext, 200)
    _SelfTestSame($sResult, '"own"', "the waiting call returns the answer of its own script")

    ; The row of the late answer is dropped by the next request, not before
    _SelfTestCheck(_WV2SQ_Row($iLate) >= 0, "the row of the late answer is still there")
    _WV2SQ_New()
    _SelfTestCheck(_WV2SQ_Row($iLate) < 0, "the next request prunes the row of the late answer")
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

    ; Without a callback nothing is called
    $g_iSeenCalls = 0
    Local $iSilent = _WV2SQ_New(0)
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
    Local $tObject = DllStructCreate("ptr;uint")
    DllStructSetData($tObject, 1, 1)
    DllStructSetData($tObject, 2, 999999)
    Local $iBefore = _WV2SQ_Pending()
    Local $hResult = _WV2SQ_Invoke(DllStructGetPtr($tObject), 0, 0)
    _SelfTestCheck($hResult = $WV2_S_OK, "an answer to an unknown object is answered with S_OK")
    _SelfTestCheck(_WV2SQ_Pending() = $iBefore, "an answer to an unknown object leaves the queue alone")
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
; Description ...: A row that is removed while a call waits does not move the answer it reads
; Remarks .......: Measured on the runtime (M9): the late answer of an abandoned request
;                  and a callback that places a new request while another call waits. The
;                  new request prunes the abandoned row, the waiting row moves up, and a
;                  wait that keeps the index of its row reads the row behind it.
; ===============================================================================================================================
Func _TestWaitByNumber()
    $g_iLate = _WV2SQ_New()
    _WV2SQ_Wait($g_iLate, 30)
    $g_iWaiting = _WV2SQ_New()
    $g_iOther = _WV2SQ_New()

    $g_iTimerStep = 1
    AdlibRegister("_TimerPlaysRuntime", 20)
    Local $sResult = _WV2SQ_Wait($g_iWaiting, 2000)
    AdlibUnregister("_TimerPlaysRuntime")

    _SelfTestSame($sResult, '"own"', "a wait whose row is moved by a removed one returns the answer of its own request")

    _WV2SQ_Drop($g_iOther)
    _WV2SQ_Drop($g_iExtra)
EndFunc   ; ==> _TestWaitByNumber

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
        ; First the page answers the abandoned request and another one, then a new
        ; request prunes the abandoned row
        $g_iTimerStep = 2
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
