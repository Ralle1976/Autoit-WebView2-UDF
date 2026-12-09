#include "..\..\Include\WebView2_FrameNavigation.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: FrameNavigationSelfTest
; Description ...: Self-test of the frame navigation policy (Include/WebView2_FrameNavigation.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: the decision of every policy for a frame
; navigation, that the frame policy and the policy of the top-level document are two
; values that do not touch each other, the three values a callback sees, and that a
; refused input changes nothing. The wiring to the runtime (the event, put_Cancel, the
; frame of a real page) is covered live by Examples/Example_FrameNavigation.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/FrameNavigationSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_sSeenUri = ""
Global $g_bSeenUserInitiated = 0
Global $g_bSeenRedirected = 0

_TestDefaultPolicy()
_TestDecidePolicies()
_TestCallbackDecide()
_TestArguments()
_TestPoliciesAreApart()
_TestInvalidInput()
Exit _SelfTestDone("framenavigation-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDefaultPolicy
; Description ...: A script that never called the function keeps the behavior of the runtime
; ===============================================================================================================================
Func _TestDefaultPolicy()
    _SelfTestSame($__g_vWV2FNAV_Policy, "allow", "the frame policy starts as allow")
    _SelfTestCheck(__WV2FNAV_Decide("https://example.org/page", True, False) = False, "without a policy a frame navigation is not canceled")
    _SelfTestCheck($__g_iWV2EV_Count = 0, "without a call no event is registered")
EndFunc   ; ==> _TestDefaultPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDecidePolicies
; Description ...: Every fixed policy decides as specified; the list compares origins and scheme rules
; ===============================================================================================================================
Func _TestDecidePolicies()
    _SelfTestCheck(_FrameDecision("deny", "https://example.org/page")[0] = True, "deny cancels a frame navigation")
    _SelfTestCheck(_FrameDecision("allow", "https://example.org/page")[0] = False, "allow lets the runtime decide")

    ; A frame that a page creates and leaves empty navigates to about:blank
    _SelfTestCheck(_FrameDecision("deny", "about:blank")[0] = True, "deny cancels the empty frame as well")

    Local $aAllowed[2] = ["https://example.org", "about"]
    _SelfTestCheck(_FrameDecision($aAllowed, "https://example.org/frame.html")[0] = False, "a listed origin lets its pages through")
    _SelfTestCheck(_FrameDecision($aAllowed, "HTTPS://EXAMPLE.ORG:443/x")[0] = False, "the origin compares without case and default port")
    _SelfTestCheck(_FrameDecision($aAllowed, "https://example.org:8443/x")[0] = True, "the same host on another port is another origin")
    _SelfTestCheck(_FrameDecision($aAllowed, "https://evil.org/x")[0] = True, "another origin is canceled")
    _SelfTestCheck(_FrameDecision($aAllowed, "about:blank")[0] = False, "the scheme rule lets the empty frame through")
    _SelfTestCheck(_FrameDecision($aAllowed, "data:text/html,<b>x</b>")[0] = True, "an address of another scheme is canceled")

    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestDecidePolicies

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackDecide
; Description ...: Only an explicit True lets the frame navigate; a callback that cannot be called cancels
; ===============================================================================================================================
Func _TestCallbackDecide()
    _SelfTestCheck(_FrameDecision("_AnswerGo", "https://example.org/page")[0] = False, "a callback returning True lets the frame navigate")

    Local $aDecision = _FrameDecision("_AnswerStop", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "a callback returning False cancels")

    _SelfTestCheck(_FrameDecision("_AnswerNothing", "https://example.org/page")[0] = True, "a callback without a return value cancels")
    _SelfTestCheck(_FrameDecision("_AnswerNumber", "https://example.org/page")[0] = True, "a number is not True and cancels")

    $aDecision = _FrameDecision("_NoSuchFrameFunction", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 1, "an undefined callback is reported and cancels")

    Local $fRef = _AnswerStop
    _SelfTestCheck(_FrameDecision($fRef, "https://example.org/page")[0] = True, "a callback reference decides like its name")

    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestCallbackDecide

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestArguments
; Description ...: Address, user flag and redirect flag arrive in this order, all unchanged
; ===============================================================================================================================
Func _TestArguments()
    Local $sHostile = 'a"b\c' & Chr(10) & ChrW(0x2028) & Chr(0) & "z"
    Local $aDecision = _FrameDecision("_CaptureFrame", $sHostile, False, True)

    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "the capturing callback cancels")
    _SelfTestSame($g_sSeenUri, $sHostile, "the address arrives unchanged")
    _SelfTestCheck($g_bSeenUserInitiated = False, "the user flag arrives second")
    _SelfTestCheck($g_bSeenRedirected = True, "the redirect flag arrives third")

    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestArguments

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestPoliciesAreApart
; Description ...: The frame policy and the policy of the top-level document are two values
; ===============================================================================================================================
Func _TestPoliciesAreApart()
    $__g_vWV2FNAV_Policy = "deny"
    $__g_vWV2NAV_Policy = "allow"
    _SelfTestCheck(__WV2FNAV_Decide("https://example.org/x", True, False) = True, "the frame policy cancels a frame navigation")
    _SelfTestCheck(__WV2NAV_Decide("https://example.org/x", True, False) = False, "the policy of the top-level document stays allow")

    $__g_vWV2FNAV_Policy = "allow"
    $__g_vWV2NAV_Policy = "deny"
    _SelfTestCheck(__WV2FNAV_Decide("https://example.org/x", True, False) = False, "the frame policy stays allow")
    _SelfTestCheck(__WV2NAV_Decide("https://example.org/x", True, False) = True, "the policy of the top-level document cancels")

    $__g_vWV2FNAV_Policy = "allow"
    $__g_vWV2NAV_Policy = "allow"
EndFunc   ; ==> _TestPoliciesAreApart

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestInvalidInput
; Description ...: Broken WebView2 input is refused with the documented code and changes nothing
; ===============================================================================================================================
Func _TestInvalidInput()
    Local $aShort[2] = [1, 2]
    Local $aMatrix[3][2]
    Local $aEmpty[0]

    _SelfTestSame(_SetError(0), "1/1", "a number instead of a WebView2 is refused")
    _SelfTestSame(_SetError($aShort), "1/1", "an array with two elements is refused")
    _SelfTestSame(_SetError("text"), "1/1", "a string instead of a WebView2 is refused")

    ; Ptr(1) passes the pointer check but is no instance: the policy check runs before
    ; the instance is touched, so these never reach a real WebView2 call
    _SelfTestSame(_SetError(Ptr(1), 5), "1/2", "a number instead of a policy is refused")
    _SelfTestSame(_SetError(Ptr(1), ""), "1/2", "an empty policy is refused")
    _SelfTestSame(_SetError(Ptr(1), "block"), "1/2", "a policy that is neither is refused")
    _SelfTestSame(_SetError(Ptr(1), "_NoSuchFrameFunction"), "1/2", "an undefined callback name is refused")
    _SelfTestSame(_SetError(Ptr(1), $aEmpty), "1/2", "an empty list is refused")
    _SelfTestSame(_SetError(Ptr(1), $aMatrix), "1/2", "a two-dimensional list is refused")

    _SelfTestCheck($__g_vWV2FNAV_Policy = "allow", "a refused call leaves the policy alone")
    _SelfTestCheck($__g_iWV2EV_Count = 0, "a refused call registers no event")
EndFunc   ; ==> _TestInvalidInput

; --- helpers of the self-test ---------------------------------------------------------------

; #FUNCTION# ====================================================================================================================
; Name ..........: _SetError
; Description ...: Call the public function and return "@error/@extended" as text
; ===============================================================================================================================
Func _SetError($vWebView2, $vPolicy = Default)
    If $vPolicy = Default Then
        _WebView2_SetFrameNavigationPolicy($vWebView2)
    Else
        _WebView2_SetFrameNavigationPolicy($vWebView2, $vPolicy)
    EndIf
    Local $iError = @error, $iExtended = @extended
    Return $iError & "/" & $iExtended
EndFunc   ; ==> _SetError

; #FUNCTION# ====================================================================================================================
; Name ..........: _FrameDecision
; Description ...: Run one decision of the frame policy and return [cancel, @error]
; ===============================================================================================================================
Func _FrameDecision($vPolicy, $sUri = "https://example.org/page", $bUserInitiated = True, $bIsRedirected = False)
    $__g_vWV2FNAV_Policy = $vPolicy
    Local $bCancel = __WV2FNAV_Decide($sUri, $bUserInitiated, $bIsRedirected)
    Local $iError = @error
    Local $aReturn[2] = [$bCancel, $iError]
    Return $aReturn
EndFunc   ; ==> _FrameDecision

; --- callbacks used by the policy checks (never called by the runtime here) -----------------

Func _AnswerGo($sUri, $bUserInitiated, $bIsRedirected)
    Return True
EndFunc   ; ==> _AnswerGo

Func _AnswerStop($sUri, $bUserInitiated, $bIsRedirected)
    Return False
EndFunc   ; ==> _AnswerStop

Func _AnswerNothing($sUri, $bUserInitiated, $bIsRedirected)
    ; no Return on purpose: a forgotten answer cancels
EndFunc   ; ==> _AnswerNothing

Func _AnswerNumber($sUri, $bUserInitiated, $bIsRedirected)
    Return 1
EndFunc   ; ==> _AnswerNumber

Func _CaptureFrame($sUri, $bUserInitiated, $bIsRedirected)
    $g_sSeenUri = $sUri
    $g_bSeenUserInitiated = $bUserInitiated
    $g_bSeenRedirected = $bIsRedirected
    Return False
EndFunc   ; ==> _CaptureFrame

; ===============================================================================================================================
; End of FrameNavigationSelfTest.au3
; ===============================================================================================================================
