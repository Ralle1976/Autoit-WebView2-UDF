#include "..\..\Include\WebView2_Native.au3"
#include "FakeInstanceKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: InstanceSelfTest
; Description ...: Self-test of the navigation outcome and the callbacks per WebView2 instance (Include/WebView2_Events.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The handlers are driven with fake instances (FakeInstanceKit.au3): every event
; goes in through Invoke of the handler object the UDF registered. That the runtime
; names the ICoreWebView2 pointer _WebView2_Create handed out as the sender is
; covered live by Examples/Example_TwoInstances.au3 /proof.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/InstanceSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

_FakeInstances()
_TestNavigationPerInstance()
_TestNavigationFailure()
_TestRegistrationRefused()
_TestCallbackByName()
_TestCallbackByReference()
_TestCallbackRemoved()
_TestCallbackRefused()
Exit _SelfTestDone("instance-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestNavigationPerInstance
; Description ...: A navigation completes for its instance only, and calls the callback of that instance
; ===============================================================================================================================
Func _TestNavigationPerInstance()
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeA, "_SeenNavigationA"), @error, @extended), "True|0/0", _
            "the navigation callback of the first instance is set")
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeB, "_SeenNavigationB"), @error, @extended), "True|0/0", _
            "and the one of the second: the first stays")
    _SelfTestCheck($g_iAddCallsA = 1 And $g_iAddCallsB = 1, "each instance registered the event once")

    ; Both navigate, only the first one completes
    _WV2EV_StartNavigation($g_pFakeA)
    _WV2EV_StartNavigation($g_pFakeB)
    _NavigationCompletedA()
    _SelfTestCheck($g_iNavigationA = 1 And $g_iNavigationB = 0 And $g_sNavigationOutcome = "True", _
            "a completed navigation calls its own callback with the outcome, and no other")
    _SelfTestSame(_Outcome(_WebView2_WaitForNavigation($g_pFakeA, 100), @error, @extended), "True|0/0", _
            "the completed navigation ends the wait of its instance")
    _SelfTestSame(_Outcome(_WebView2_WaitForNavigation($g_pFakeB, 80), @error, @extended), "False|3/0", _
            "a navigation of another instance does not end the wait: it times out with error 3")

    ; The array of _WebView2_Create names the instance too; the completion stays until the next navigation
    Local $aA[3] = [0, 0, $g_pFakeA]
    _SelfTestSame(_Outcome(_WebView2_WaitForNavigation($aA, 50), @error, @extended), "True|0/0", _
            "the wait takes the _WebView2_Create array")

    _WV2EV_StartNavigation($g_pFakeA)
    _SelfTestCheck(Not __WV2EV_Navigated($g_pFakeA) And Not __WV2EV_Navigated($g_pFakeB), _
            "the next navigation of an instance waits again")

    ; Replaced, not registered twice
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeA, "_SeenNavigationB"), @error, @extended), "True|0/0", _
            "the navigation callback of an instance can be replaced")
    _SelfTestCheck($g_iAddCallsA = 1, "without registering the event a second time")
    _ResetSeen()
    _NavigationCompletedA()
    _SelfTestCheck($g_iNavigationA = 0 And $g_iNavigationB = 1, "the replacement is called, once")
EndFunc   ; ==> _TestNavigationPerInstance

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestNavigationFailure
; Description ...: A navigation that failed, and a wait for an instance that closed meanwhile
; ===============================================================================================================================
Func _TestNavigationFailure()
    $g_iFakeIsSuccess = 0
    _ResetSeen()
    _WV2EV_StartNavigation($g_pFakeA)
    _NavigationCompletedA()
    _SelfTestSame(_Outcome(_WebView2_WaitForNavigation($g_pFakeA, 100), @error, @extended), "False|4/0", _
            "a navigation that failed ends the wait with error 4")
    _SelfTestSame($g_sNavigationOutcome, "False", "and its callback hears that it failed")
    $g_iFakeIsSuccess = 1

    ; Closed meanwhile: the public wait would register the event again first, so this is the table's own answer
    _WV2EV_StartNavigation($g_pFakeB)
    _WV2EV_Forget($g_pFakeB)
    _SelfTestSame(_Outcome(_WV2EV_WaitForNavigation($g_pFakeB, 100), @error, @extended), "False|4/0", _
            "the wait for an instance that closed meanwhile ends with error 4, at once")

    _SelfTestSame(_Outcome(_WebView2_WaitForNavigation(0, 50), @error, @extended), "False|1/0", _
            "no WebView2 gives error 1")
EndFunc   ; ==> _TestNavigationFailure

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestRegistrationRefused
; Description ...: The runtime refuses the event: the setter answers the HRESULT and leaves nothing behind
; ===============================================================================================================================
Func _TestRegistrationRefused()
    $g_iAddResultB = -2147467259
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeB, "_SeenNavigationB"), @error, @extended), _
            "False|2/-2147467259", "a refused registration answers error 2 with the HRESULT")
    _SelfTestCheck(_WV2EV_Row($g_pFakeB) = -1, "and leaves no half-registered instance behind")

    $g_iAddResultB = 0
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeB, "_SeenNavigationB"), @error, @extended), _
            "True|0/0", "the next attempt registers the event")
EndFunc   ; ==> _TestRegistrationRefused

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackByName
; Description ...: A message reaches the callback of the instance whose page posted it
; ===============================================================================================================================
Func _TestCallbackByName()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeenMessageA"), @error, @extended), "True|0/0", _
            "the message callback of the first instance is set")
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeB, "_SeenMessageB"), @error, @extended), "True|0/0", _
            "and the one of the second: the first stays")

    _ResetSeen()
    $g_sFakePosted = "from the first page"
    _MessagePostedA()
    _SelfTestCheck($g_iMessageA = 1 And $g_sMessageSeen = "from the first page" And $g_iMessageB = 0, _
            "a message calls the callback of the instance whose page posted it, and no other")

    _ResetSeen()
    $g_sFakePosted = "from the second page"
    _MessagePostedB()
    _SelfTestCheck($g_iMessageB = 1 And $g_sMessageSeen = "from the second page" And $g_iMessageA = 0, _
            "the other way round")
EndFunc   ; ==> _TestCallbackByName

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackByReference
; Description ...: A reference to a function is a callback too. AutoIt 3.3.16.1 keeps it as a value of its own, not as text
; ===============================================================================================================================
Func _TestCallbackByReference()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, $g_vMessageRef), @error, @extended), "True|0/0", _
            "a reference to a function is accepted as the message callback")
    _ResetSeen()
    $g_sFakePosted = "for the reference"
    _MessagePostedA()
    _SelfTestCheck($g_iMessageRef = 1 And $g_sMessageSeen = "for the reference" And $g_iMessageA = 0, _
            "and is called with the message, in place of the callback it replaced")

    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeB, $g_vNavigationRef), @error, @extended), "True|0/0", _
            "a reference is accepted as the navigation callback too")
    _ResetSeen()
    _WV2EV_StartNavigation($g_pFakeB)
    _NavigationCompletedB()
    _SelfTestCheck($g_iNavigationRef = 1 And $g_sNavigationOutcome = "True", "and is called with the outcome")
EndFunc   ; ==> _TestCallbackByReference

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackRemoved
; Description ...: False or "" takes the callback away; the event itself stays
; ===============================================================================================================================
Func _TestCallbackRemoved()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, False), @error, @extended), "True|0/0", _
            "False removes the message callback")
    _DrainMessages($g_pFakeA)
    _ResetSeen()
    $g_sFakePosted = "nobody listens"
    _MessagePostedA()
    _SelfTestCheck($g_iMessageA = 0 And $g_iMessageRef = 0, "a message then calls no callback")
    _SelfTestSame(_WebView2_PollWebMessage($g_pFakeA), "nobody listens", "but is still queued for polling")

    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeB, ""), @error, @extended), "True|0/0", _
            "an empty text removes the navigation callback")
    _ResetSeen()
    _WV2EV_StartNavigation($g_pFakeB)
    _NavigationCompletedB()
    _SelfTestCheck($g_iNavigationRef = 0 And $g_iNavigationB = 0, "a navigation then calls no callback")
    _SelfTestSame(_Outcome(_WebView2_WaitForNavigation($g_pFakeB, 100), @error, @extended), "True|0/0", _
            "and still ends its wait")
EndFunc   ; ==> _TestCallbackRemoved

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackRefused
; Description ...: What is no callback is refused before the instance is touched
; ===============================================================================================================================
Func _TestCallbackRefused()
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, "_SeenMessageA"), @error, @extended), "True|0/0", _
            "the message callback is set again")

    _RefusedMessageCallback(True, "True is no callback")
    _RefusedMessageCallback(5, "a number is no callback")
    _RefusedMessageCallback("NoFunctionOfThisNameAnywhere", "the name of a function that does not exist is refused")
    _RefusedMessageCallback("_SeenMessageA()", "a call is not a name")
    _RefusedMessageCallback("MsgBox(0)", "code is not a name")
    _RefusedMessageCallback("ConsoleWrite", "a built-in function is refused")
    _RefusedMessageCallback("If", "a keyword is refused")
    _RefusedMessageCallback(Default, "Default is no callback")
    _RefusedMessageCallback(Null, "Null is no callback")
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback($g_pFakeB, True), @error, @extended), "False|1/0", _
            "the navigation callback is refused the same way")

    Local $aTooShort[2] = [1, 2]
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback(0, "_SeenMessageA"), @error, @extended), "False|1/0", _
            "no WebView2 gives 1/0")
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($aTooShort, "_SeenMessageA"), @error, @extended), "False|1/0", _
            "a short array gives 1/0")
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback("123", "_SeenMessageA"), @error, @extended), "False|1/0", _
            "a text gives 1/0")
    _SelfTestSame(_Outcome(_WebView2_SetNavigationCallback(0, "_SeenNavigationB"), @error, @extended), "False|1/0", _
            "no WebView2 gives 1/0 for the navigation callback too")

    ; Every refused call came before the message: the callback set first is still the one called
    _ResetSeen()
    $g_sFakePosted = "still mine"
    _MessagePostedA()
    _SelfTestCheck($g_iMessageA = 1 And $g_sMessageSeen = "still mine", _
            "a refused call leaves the callback of the instance as it was")
EndFunc   ; ==> _TestCallbackRefused

; #FUNCTION# ====================================================================================================================
; Name ..........: _RefusedMessageCallback
; Description ...: The message callback setter refuses the value: False, error 1, nothing in @extended
; ===============================================================================================================================
Func _RefusedMessageCallback($vValue, $sCase)
    _SelfTestSame(_Outcome(_WebView2_SetMessageCallback($g_pFakeA, $vValue), @error, @extended), "False|1/0", $sCase)
EndFunc   ; ==> _RefusedMessageCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _DrainMessages
; Description ...: Take every message out of the queue of the instance, so the next one is the next polled
; ===============================================================================================================================
Func _DrainMessages($pWebView2)
    While 1
        Local $sMessage = _WebView2_PollWebMessage($pWebView2)
        If @error Or $sMessage = "" Then Return
    WEnd
EndFunc   ; ==> _DrainMessages

; ===============================================================================================================================
; End of InstanceSelfTest.au3
; ===============================================================================================================================
