#include "..\..\Include\WebView2_Native.au3"
#include "FakeComKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: ReentrancySelfTest
; Description ...: Self-test of the callback counter (Include/WebView2_Reentrancy.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: that a waiting script call is refused while
; user code runs inside a handler of the UDF - at once, with error 4 and 0x80010001,
; and before it opens a request - that the page functions hand exactly that on, that
; the asynchronous call is not refused, that the console line comes once per process,
; that the counter counts nested handlers and comes back to zero, and that every
; handler that calls user code raises it.
;
; A fake WebView2 (FakeComKit.au3) whose ExecuteScript refuses every script stands in
; for the control. A call that is not refused reaches it, opens a request and answers
; error 3: a failed check where a pointer that leads nowhere would crash the interpreter.
;
; What needs the runtime is covered live by Examples/Example_ScriptQueue.au3: the
; refusal on a real control.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/ReentrancySelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

; What the callbacks of this self-test saw
Global $g_iCalls = 0
Global $g_iSeenDepth = -1
Global $g_iRefusedError = -1, $g_iRefusedExtended = -1, $g_iRefusedMs = -1
Global $g_iDomError = -1, $g_iDomExtended = -1
Global $g_iExistsError = -1, $g_iExistsExtended = -1, $g_bExists = True
Global $g_iWaitError = -1, $g_iWaitExtended = -1, $g_iWaitMs = -1
Global $g_iAsyncError = -1
Global $g_iInnerDepth = -1, $g_iDepthAfterInner = -1
Global $g_iDecideError = -1, $g_iDecideExtended = -1
Global $g_sArgs = ""
Global $g_iOne = 0
Global $g_pFakeWebView = 0     ; a WebView2 whose ExecuteScript refuses every script
Global $g_iFakeExecutes = 0     ; how many scripts it was given

$g_pFakeWebView = _FakeWebView()
_TestOutside()
_TestCall()
_TestFewer()
_TestInside()
_TestLine()
_TestNesting()
_TestHandlers()
_TestHandlersDecide()
Exit _SelfTestDone("reentrancy-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestOutside
; Description ...: Outside every callback nothing is refused
; ===============================================================================================================================
Func _TestOutside()
    Local $iNext = $__g_iWV2SQ_NextId
    _WebView2_ExecuteScript(0, "1", 1000)
    Local $iError = @error, $iExtended = @extended
    _SelfTestCheck($iError = 1 And $iExtended = 0, "outside every callback a waiting call is not refused: no WebView2 still answers error 1")
    _SelfTestCheck($__g_iWV2SQ_NextId = $iNext And _WebView2_ScriptQueuePending() = 0, "outside every callback the call opens no request for a missing WebView2")

    ; The control for the fake: reached outside a callback, it answers through the UDF
    $g_iFakeExecutes = 0
    _WebView2_ExecuteScript($g_pFakeWebView, "1", 1000)
    Local $iFakeError = @error, $iFakeExtended = @extended
    _SelfTestCheck($iFakeError = 3 And $iFakeExtended = -2147467259 And $g_iFakeExecutes = 1 And _WebView2_ScriptQueuePending() = 0, _
            "outside every callback a waiting call reaches the WebView2 and hands on what its ExecuteScript answers")

    Local $bRefused = _WV2RE_Refused()
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($bRefused = False And $iError = 0 And $iExtended = 0, "_WV2RE_Refused answers False with both macros at 0 outside every callback")
EndFunc   ; ==> _TestOutside

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCall
; Description ...: _WV2RE_Call hands the arguments, the answer and the macros of Call() on
; ===============================================================================================================================
Func _TestCall()
    Local $iN, $v, $iError, $iExtended
    For $iN = 1 To 4
        $g_sArgs = ""
        $v = _WV2RE_Call("_Takes" & $iN, $iN, "a", "b", "c", "d")
        $iError = @error
        _SelfTestCheck($v = $iN And $g_sArgs = StringLeft("abcd", $iN) And $iError = 0 And $__g_iWV2RE_Depth = 0, _
                "a callback with " & $iN & " parameter(s) gets exactly its arguments, and the counter is back at 0")
    Next

    $v = _WV2RE_Call("_Takes2", 4, "a", "b", "c", "d")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($iError = 0xDEAD And $iExtended = 0xBEEF And $__g_iWV2RE_Depth = 0, "a signature that does not fit answers 0xDEAD/0xBEEF like Call, and the counter is back at 0")

    $g_iOne = 0
    $v = _WV2RE_Call("_Takes1", 0, "a")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($iError = 0xDEAD And $iExtended = 0xBEEF And $g_iOne = 0, "zero arguments are no call: 0xDEAD/0xBEEF, and the callback does not run")

    $g_iOne = 0
    $v = _WV2RE_Call("_Takes1", 5, "a", "b", "c", "d")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($iError = 0xDEAD And $iExtended = 0xBEEF And $g_iOne = 0, "five arguments are no call: 0xDEAD/0xBEEF, and the callback does not run")

    $v = _WV2RE_Call("_AFunctionTheTestDidNotDefine", 1, "a")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($iError = 0xDEAD And $iExtended = 0xBEEF And $__g_iWV2RE_Depth = 0, "a name that is no function answers 0xDEAD/0xBEEF like Call, and the counter is back at 0")

    $g_sArgs = ""
    $v = _WV2RE_Call(_Takes3, 3, "x", "y", "z")
    $iError = @error
    _SelfTestCheck($v = 3 And $g_sArgs = "xyz" And $iError = 0, "a reference to a function is called like its name")

    $v = _WV2RE_Call("_SetsMacros", 1, 0)
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($v = "answer" And $iError = 7 And $iExtended = 3, "the error and the extension the callback set are the ones the caller reads")
EndFunc   ; ==> _TestCall

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestFewer
; Description ...: _WV2RE_CallFewer runs a callback with one argument less
; ===============================================================================================================================
Func _TestFewer()
    Local $v, $iError, $iExtended

    $g_sArgs = ""
    $v = _WV2RE_CallFewer("_Takes3", 4, "a", "b", "c", "d")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($v = 3 And $g_sArgs = "abc" And $iError = 0 And $iExtended = 1 And $__g_iWV2RE_Depth = 0, _
            "a callback with three parameters runs with three when four were offered, and the counter is back at 0")

    $g_sArgs = ""
    $v = _WV2RE_CallFewer("_Takes4", 4, "a", "b", "c", "d")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($v = 4 And $g_sArgs = "abcd" And $iError = 0 And $iExtended = 0, "a callback that takes all four arguments runs with four and sets no extension")

    $g_sArgs = ""
    $v = _WV2RE_CallFewer(_Takes1, 2, "a", "b")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($v = 1 And $g_sArgs = "a" And $iError = 0 And $iExtended = 1, "a callback with one parameter runs with one when two were offered")

    $g_sArgs = ""
    $v = _WV2RE_CallFewer("_Takes2", 4, "a", "b", "c", "d")
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($iError = 0xDEAD And $iExtended = 0xBEEF And $g_sArgs = "" And $__g_iWV2RE_Depth = 0, _
            "a callback that fits neither count answers 0xDEAD/0xBEEF and runs with neither")

    $v = _WV2RE_CallFewer("_SetsMacros", 1, 0, 0)
    $iError = @error
    $iExtended = @extended
    _SelfTestCheck($v = "answer" And $iError = 7 And $iExtended = 3, "an error the callback set itself is handed on and is not taken for a signature that does not fit")
EndFunc   ; ==> _TestFewer

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestInside
; Description ...: A waiting script call from inside a callback is refused at once, before it opens a request
; ===============================================================================================================================
Func _TestInside()
    $g_iCalls = 0
    $g_iSeenDepth = -1
    $g_iRefusedError = -1
    $g_iRefusedExtended = -1
    $g_iRefusedMs = -1
    $g_iDomError = -1
    $g_iDomExtended = -1
    $g_iExistsError = -1
    $g_iExistsExtended = -1
    $g_bExists = True
    $g_iWaitError = -1
    $g_iWaitExtended = -1
    $g_iWaitMs = -1
    $g_iAsyncError = -1
    Local $iNext = $__g_iWV2SQ_NextId
    Local $iOpen = _WebView2_ScriptQueuePending()
    $g_iFakeExecutes = 0

    _SelfTestCheck($__g_iWV2RE_Lines = 0, "before the first refusal of the process no console line was written")

    _WV2RE_Call("_ProbeInside", 1, 0)
    _SelfTestCheck($g_iCalls = 1 And $g_iSeenDepth = 1, "the callback ran once and saw the counter at 1")
    _SelfTestCheck($g_iRefusedError = 4 And $g_iRefusedExtended = 0x80010001, "a waiting script call inside a callback answers error 4 and 0x80010001 before the WebView2 is read")
    _SelfTestCheck($g_iRefusedMs < 200, "the refusal does not wait: under 200 ms for a call with a limit of 1000 ms")
    ; The asynchronous call alone moved the counter and reached the fake
    _SelfTestCheck($__g_iWV2SQ_NextId = $iNext + 1 And _WebView2_ScriptQueuePending() = $iOpen And $g_iFakeExecutes = 1, _
            "the refused calls opened no request and never reached the WebView2: the asynchronous call alone did both")
    _SelfTestCheck($g_iDomError = 4 And $g_iDomExtended = 0x80010001, "a page function inside a callback hands error 4 and 0x80010001 on")
    _SelfTestCheck($g_bExists = False And $g_iExistsError = 4 And $g_iExistsExtended = 0x80010001, _
            "_WebView2_ElementExists does not turn a refused call into 'no such element'")
    _SelfTestCheck($g_iWaitError = 4 And $g_iWaitExtended = 0x80010001 And $g_iWaitMs < 200, _
            "_WebView2_WaitForElement ends a refused call at once instead of polling on")
    _SelfTestCheck($g_iAsyncError = 3, "the asynchronous call is not refused: inside a callback it reaches the WebView2 and answers error 3")
    _SelfTestCheck($__g_iWV2RE_Depth = 0, "the counter is back at 0 after the callback")
EndFunc   ; ==> _TestInside

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestLine
; Description ...: The console line comes once per process
; ===============================================================================================================================
Func _TestLine()
    Local $i
    _SelfTestCheck($__g_iWV2RE_Lines = 1, "the first refusal of the process wrote one console line")

    $g_iCalls = 0
    For $i = 1 To 3
        _WV2RE_Call("_ProbeInside", 1, 0)
    Next
    _SelfTestCheck($g_iCalls = 3 And $__g_iWV2RE_Lines = 1, "every refusal after the first stays silent: still one line")
EndFunc   ; ==> _TestLine

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestNesting
; Description ...: A handler inside a callback counts one higher
; ===============================================================================================================================
Func _TestNesting()
    $g_iSeenDepth = -1
    $g_iInnerDepth = -1
    $g_iDepthAfterInner = -1
    $g_iRefusedError = -1
    $g_iRefusedExtended = -1

    _WV2RE_Call("_Outer", 1, 0)
    _SelfTestCheck($g_iSeenDepth = 1 And $g_iInnerDepth = 2 And $g_iDepthAfterInner = 1, "a handler inside a callback counts one higher, and the counter falls back with it")
    _SelfTestCheck($g_iRefusedError = 4 And $g_iRefusedExtended = 0x80010001, "a waiting call in the nested callback is refused as well")
    _SelfTestCheck($__g_iWV2RE_Depth = 0, "the counter is back at 0 after both callbacks")
EndFunc   ; ==> _TestNesting

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHandlers
; Description ...: Every handler of the UDF that calls user code raises the counter around the call
; ===============================================================================================================================
Func _TestHandlers()
    Local $v, $iError, $iExtended, $bOpenBrowser = False, $sText = "", $bHasText = False
    ; An instance without a runtime: a pointer the table can keep a row for
    Local $pFake = 4096

    $g_iSeenDepth = -1
    $v = __WV2NAV_DecideFor("_ProbeDepth", "https://example.org/", False, False)
    _SelfTestCheck($v = False And $g_iSeenDepth = 1, "the policy of the top-level document raises the counter around its callback")

    $__g_vWV2FNAV_Policy = _ProbeDepth
    $g_iSeenDepth = -1
    $v = __WV2FNAV_Decide("about:blank", False, False, "frame")
    $iError = @error
    $iExtended = @extended
    $__g_vWV2FNAV_Policy = "allow"
    _SelfTestCheck($v = False And $iError = 0 And $iExtended = 0 And $g_iSeenDepth = 1, "the policy of a frame raises the counter around its callback")

    $__g_vWV2NW_Policy = "_ProbeDepth"
    $g_iSeenDepth = -1
    $v = __WV2NW_Decide("https://example.org/", False, $bOpenBrowser)
    $__g_vWV2NW_Policy = "allow"
    _SelfTestCheck($v = False And $g_iSeenDepth = 1, "the policy for a new window raises the counter around its callback")

    $__g_vWV2DIALOG_Callback = "_ProbeDepth"
    $g_iSeenDepth = -1
    $v = __WV2DIALOG_Decide("alert", "text", "https://example.org/", "", $sText, $bHasText)
    $__g_vWV2DIALOG_Callback = False
    _SelfTestCheck($v = True And $g_iSeenDepth = 1, "the policy for a script dialog raises the counter around its callback")

    ; The answer of a script, through the Invoke the runtime calls
    Local $tText = DllStructCreate("wchar[5]")
    DllStructSetData($tText, 1, '"a"')
    Local $iId = _WV2SQ_New("_ProbeDepth")
    $g_iSeenDepth = -1
    $v = _WV2SQ_Invoke(_WV2SQ_Handler($iId), 0, DllStructGetPtr($tText))
    _SelfTestCheck($v = $WV2_S_OK And $g_iSeenDepth = 1, "the answer of a script raises the counter around the callback of the asynchronous call")

    _WV2EV_Add($pFake, BitOR($WV2_EVENT_NAVIGATION, $WV2_EVENT_MESSAGE))
    _WV2EV_SetNavigationCallback($pFake, "_ProbeDepth")
    $g_iSeenDepth = -1
    __WV2CB_NavigationCompleted_Invoke(0, $pFake, 0)
    _SelfTestCheck($g_iSeenDepth = 1, "the navigation event raises the counter around its callback")

    _WV2EV_SetMessageCallback($pFake, "_ProbeDepth")
    $g_iSeenDepth = -1
    __WV2CB_WebMessageReceived_Invoke(0, $pFake, 0)
    _SelfTestCheck($g_iSeenDepth = 1, "the message event raises the counter around its callback")
    _WV2EV_Forget($pFake)

    _SelfTestCheck($__g_iWV2RE_Depth = 0, "the counter is back at 0 after every handler")
EndFunc   ; ==> _TestHandlers

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHandlersDecide
; Description ...: A policy callback that made a refused call still decides by its return value
; ===============================================================================================================================
Func _TestHandlersDecide()
    $g_iDecideError = -1
    $g_iDecideExtended = -1
    Local $v = __WV2NAV_DecideFor("_DecidesAfterRefusal", "https://example.org/", False, False)
    Local $iError = @error
    _SelfTestCheck($v = False And $iError = 0 And $g_iDecideError = 4 And $g_iDecideExtended = 0x80010001, _
            "a policy callback that made a refused call still decides by its return value")

    Local $bRefused = _WV2RE_Refused()
    _SelfTestCheck($bRefused = False And $__g_iWV2RE_Depth = 0, "outside every callback nothing is refused any more")
EndFunc   ; ==> _TestHandlersDecide

; --- callbacks of the self-test (no runtime calls them here) ----------------------------------------------------------------

; The callbacks of _TestCall and _TestFewer: they answer the number of their parameters and keep the arguments
Func _Takes1($a)
    $g_sArgs = $a
    $g_iOne += 1
    Return SetError(0, 0, 1)
EndFunc   ; ==> _Takes1

Func _Takes2($a, $b)
    $g_sArgs = $a & $b
    Return SetError(0, 0, 2)
EndFunc   ; ==> _Takes2

Func _Takes3($a, $b, $c)
    $g_sArgs = $a & $b & $c
    Return SetError(0, 0, 3)
EndFunc   ; ==> _Takes3

Func _Takes4($a, $b, $c, $d)
    $g_sArgs = $a & $b & $c & $d
    Return SetError(0, 0, 4)
EndFunc   ; ==> _Takes4

Func _SetsMacros($a)
    Return SetError(7, 3, "answer")
EndFunc   ; ==> _SetsMacros

; A WebView2 whose ExecuteScript refuses every script with E_FAIL. It counts the
; scripts it was given, so the checks can tell "refused before" from "reached".
Func _FakeWebView()
    Local $aWebView[61]
    $aWebView[29] = DllCallbackRegister("_FakeExecuteScript", "long", "ptr;ptr;ptr")   ; ExecuteScript
    Return _FakeComObject($aWebView)
EndFunc   ; ==> _FakeWebView

Func _FakeExecuteScript($pSelf, $pScript, $pHandler)
    $g_iFakeExecutes += 1
    Return -2147467259
EndFunc   ; ==> _FakeExecuteScript

; Makes the waiting calls this cut is about and keeps what they answered
Func _ProbeInside()
    $g_iCalls += 1
    $g_iSeenDepth = $__g_iWV2RE_Depth

    Local $hTimer = TimerInit()
    _WebView2_ExecuteScript($g_pFakeWebView, "1", 1000)
    $g_iRefusedError = @error
    $g_iRefusedExtended = @extended
    $g_iRefusedMs = Int(TimerDiff($hTimer))

    _WebView2_GetElementText($g_pFakeWebView, "p")
    $g_iDomError = @error
    $g_iDomExtended = @extended

    $g_bExists = _WebView2_ElementExists($g_pFakeWebView, "p")
    $g_iExistsError = @error
    $g_iExistsExtended = @extended

    $hTimer = TimerInit()
    _WebView2_WaitForElement($g_pFakeWebView, "p", 1000)
    $g_iWaitError = @error
    $g_iWaitExtended = @extended
    $g_iWaitMs = Int(TimerDiff($hTimer))

    _WebView2_ExecuteScriptAsync($g_pFakeWebView, "1")
    $g_iAsyncError = @error
    Return SetError(0, 0, True)
EndFunc   ; ==> _ProbeInside

Func _Outer()
    $g_iSeenDepth = $__g_iWV2RE_Depth
    _WV2RE_Call("_Inner", 1, 0)
    $g_iDepthAfterInner = $__g_iWV2RE_Depth
    Return SetError(0, 0, True)
EndFunc   ; ==> _Outer

Func _Inner()
    $g_iInnerDepth = $__g_iWV2RE_Depth
    _WebView2_ExecuteScript(0, "1", 1000)
    $g_iRefusedError = @error
    $g_iRefusedExtended = @extended
    Return SetError(0, 0, True)
EndFunc   ; ==> _Inner

; The callbacks of _TestHandlers: any number of arguments up to four, it only keeps the counter
Func _ProbeDepth($a = 0, $b = 0, $c = 0, $d = 0)
    $g_iSeenDepth = $__g_iWV2RE_Depth
    Return SetError(0, 0, True)
EndFunc   ; ==> _ProbeDepth

Func _DecidesAfterRefusal($sUri, $bUserInitiated, $bIsRedirected)
    _WebView2_ExecuteScript(0, "1", 1000)
    $g_iDecideError = @error
    $g_iDecideExtended = @extended
    Return True
EndFunc   ; ==> _DecidesAfterRefusal
