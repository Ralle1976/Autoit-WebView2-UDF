#include "..\..\Include\WebView2_FrameNavigation.au3"
#include "FakeFrameKit.au3"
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
; values that do not touch each other, the values a callback sees, and that a refused
; input changes nothing. On fake instances and frames (FakeFrameKit.au3) the two layers
; of the policy: the wide event, which never calls the callback, the event of the single
; frame, which decides with the name, the console lines and the table of the instances.
; The wiring to a real page (and the order of the two events there) is covered live by
; Examples/Example_FrameNavigation.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/FrameNavigationSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_sSeenUri = ""
Global $g_bSeenUserInitiated = 0
Global $g_bSeenRedirected = 0
Global $g_sSeenName = "<not called>"
Global $g_iFrameDecisions = 0
Global $g_iThreeDecisions = 0
; Quotes, a line feed and characters outside of ASCII: the name is page content
Global $g_sFrameName = 'frame "one"' & @LF & ChrW(0x263A) & ChrW(0x00E4) & "'two'"

_FakeFrameViews()

_TestDefaultPolicy()
_TestDecidePolicies()
_TestCallbackDecide()
_TestArguments()
_TestPoliciesAreApart()
_TestInvalidInput()
_TestUnseenLine()
_TestFrameName()
_TestThreeArguments()
_TestWideNet()
_TestCapability()
_TestInstanceTable()
Exit _SelfTestDone("framenavigation-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDefaultPolicy
; Description ...: A script that never called the function keeps the behavior of the runtime
; ===============================================================================================================================
Func _TestDefaultPolicy()
    _SelfTestSame($__g_vWV2FNAV_Policy, "allow", "the frame policy starts as allow")
    _SelfTestCheck(__WV2FNAV_Decide("https://example.org/page", True, False) = False, "without a policy a frame navigation is not canceled")
    _SelfTestCheck($__g_iWV2FR_Count = 0, "without a call no event is registered")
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
    _SelfTestCheck($__g_iWV2FR_Count = 0, "a refused call registers no event")
EndFunc   ; ==> _TestInvalidInput

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestUnseenLine
; Description ...: The console line for a frame the callback policy cannot see: when it comes and when not
; ===============================================================================================================================
Func _TestUnseenLine()
    Local $pFrame0 = _FakeFrame("seen")
    Local $pFrame1 = _FakeFrame("seen")

    ; An instance without a frame of its own event has no handler that could report a
    ; navigation: the line comes at once. A fixed policy needs no name and says nothing.
    $__g_iWV2FR_Lines = 0
    $__g_sWV2FR_LastLine = ""
    $g_iFakeWideCancels = 0
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[2], "deny")
    _FakeWideNavigation(2, 41)
    Local $bSilent = ($__g_iWV2FR_Lines = 0)

    _WebView2_SetFrameNavigationPolicy($g_pFakeView[2], "_CaptureFrame")
    _FakeWideNavigation(2, 42)
    _SelfTestCheck($bSilent And $__g_iWV2FR_Lines = 1 And $__g_sWV2FR_LastLine = $WV2FR_LINE_UNSEEN And _
        StringInStr($__g_sWV2FR_LastLine, "example.org") = 0 And $g_iFakeWideCancels = 2 And $g_bFakeLastWideCancel, _
        "an instance without a frame of its own event: the wide event cancels without a word under a fixed policy and writes the line at once under a callback")

    ; Two instances, a frame of its own event on each. The handler of a frame knows no
    ; instance: it clears the number of the navigation in both of them.
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[0], "_CaptureFrame")
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[1], "_CaptureFrame")
    _FakeFrameBorn(0, $pFrame0)
    _FakeFrameBorn(1, $pFrame1)
    $__g_iWV2FR_Lines = 0

    _FakeWideNavigation(0, 43)
    _FakeWideNavigation(1, 43)
    _FakeFrameNavigation($pFrame0, 43)
    Local $bEverywhere = (_FakeFrameMark($g_pFakeView[0]) = 0 And _FakeFrameMark($g_pFakeView[1]) = 0)

    ; Stood the number in the other instance, the next wide event would write its line
    _FakeWideNavigation(1, 44)
    _FakeFrameNavigation($pFrame1, 44)
    _SelfTestCheck($bEverywhere And $__g_iWV2FR_Lines = 0, _
        "the frame handler deletes the mark in every instance with the same navigation id, not knowing its instance")

    ; The frame handler reports the number of the navigation: no line. Reports it nobody,
    ; the line comes with the next wide event - and comes once.
    $__g_iWV2FR_Lines = 0
    Local $iWideFirst = $__g_iWV2FR_WideFirst
    _FakeWideNavigation(0, 45)
    _FakeFrameNavigation($pFrame0, 45)
    Local $bReported = ($__g_iWV2FR_Lines = 0 And $__g_iWV2FR_WideFirst = $iWideFirst + 1)

    _FakeWideNavigation(0, 46)
    _FakeWideNavigation(0, 47)
    Local $bLate = ($__g_iWV2FR_Lines = 1 And $__g_sWV2FR_LastLine = $WV2FR_LINE_UNSEEN)

    _FakeWideNavigation(0, 48)
    _SelfTestCheck($bReported And $bLate And $__g_iWV2FR_Lines = 1, _
        "the frame handler reports the same navigation id: the line stays away; it comes at the next wide event, at most one per instance")

    ; The other way round - the frame reports before the wide event came - finds no mark:
    ; the two counts of the order tell it apart (the example reads them)
    Local $iAsked = $__g_iWV2FR_Asked, $iFirst = $__g_iWV2FR_WideFirst
    _FakeFrameNavigation($pFrame1, 49)
    Local $bBlind = ($__g_iWV2FR_Asked = $iAsked + 1 And $__g_iWV2FR_WideFirst = $iFirst)
    _FakeWideNavigation(1, 49)
    _FakeFrameNavigation($pFrame1, 49)
    _SelfTestCheck($bBlind And $__g_iWV2FR_Asked = $iAsked + 2 And $__g_iWV2FR_WideFirst = $iFirst + 1 And $__g_iWV2FR_Lines = 1, _
        "a frame navigation that comes before its wide event counts as asked without the mark; in the right order the counts agree")
    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestUnseenLine

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestFrameName
; Description ...: The name of a frame reaches the callback as the fourth argument, frame for frame
; ===============================================================================================================================
Func _TestFrameName()
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[0], "_CaptureFrame")

    Local $pFrame = _FakeFrame($g_sFrameName)
    _FakeFrameBorn(0, $pFrame)
    $g_sSeenName = "<not called>"
    _FakeFrameNavigation($pFrame, 51)
    _SelfTestSame($g_sSeenName, $g_sFrameName, "the callback gets the name of the frame as the fourth argument, character for character: quotes, line feed, Unicode")

    ; No text at all from get_Name is an empty name, not an error
    Local $pNameless = _FakeFrame("", 3, True)
    _FakeFrameBorn(0, $pNameless)
    $g_sSeenName = "<not called>"
    _FakeFrameNavigation($pNameless, 52)
    _SelfTestCheck($g_sSeenName == "", "a nameless frame hands over an empty name")

    ; The name is no identity: two frames may carry the same one, and each decides
    Local $pTwinA = _FakeFrame("twin")
    Local $pTwinB = _FakeFrame("twin")
    _FakeFrameBorn(0, $pTwinA)
    _FakeFrameBorn(0, $pTwinB)
    $g_iFrameDecisions = 0
    $g_iFakeFrameCancels = 0
    Local $iNameReads = $g_iFakeNameReads

    _FakeFrameNavigation($pTwinA, 53)
    Local $bFirst = ($g_iFrameDecisions = 1 And $g_sSeenName = "twin")
    _FakeFrameNavigation($pTwinB, 54)
    _SelfTestCheck($bFirst And $g_iFrameDecisions = 2 And $g_sSeenName = "twin" And $g_iFakeFrameCancels = 2 And _
        $g_iFakeNameReads = $iNameReads + 2 And _FakeFrameRefsHeld() = 0, _
        "two frames of the same name both decide, the name is read again for each, and no reference to a frame is kept")

    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestFrameName

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestThreeArguments
; Description ...: A callback with three parameters stays valid; the callback of the top-level document gets no fourth
; ===============================================================================================================================
Func _TestThreeArguments()
    Local $pFrameA = _FakeFrame("a-page-name")
    Local $pFrameB = _FakeFrame("a-page-name")
    _FakeFrameBorn(1, $pFrameA)
    _FakeFrameBorn(2, $pFrameB)

    $__g_iWV2FR_Lines = 0
    $g_iThreeDecisions = 0
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[1], "_AnswerThree")

    _FakeWideNavigation(1, 61)
    _FakeFrameNavigation($pFrameA, 61)
    Local $bFirst = ($g_iThreeDecisions = 1 And $__g_iWV2FR_Lines = 1 And $__g_sWV2FR_LastLine = $WV2FR_LINE_THREE And _
        $g_bFakeLastFrameCancel And StringInStr($__g_sWV2FR_LastLine, "a-page-name") = 0)

    ; The line names the instance, not the navigation
    _FakeWideNavigation(1, 62)
    _FakeFrameNavigation($pFrameA, 62)
    Local $bOnce = ($g_iThreeDecisions = 2 And $__g_iWV2FR_Lines = 1)

    ; The other instance gets a line of its own
    _FakeWideNavigation(2, 63)
    _FakeFrameNavigation($pFrameB, 63)
    _SelfTestCheck($bFirst And $bOnce And $g_iThreeDecisions = 3 And $__g_iWV2FR_Lines = 2, _
        "a callback with three parameters is called with three and decides, one console line per instance")

    ; Four parameters are too many for the callback of the top-level document: it is not called at all
    $g_iFrameDecisions = 0
    $__g_vWV2NAV_Policy = "_CaptureFrame"
    Local $bTopCancel = __WV2NAV_Decide("https://example.org/page", True, False)
    Local $iTopError = @error
    _SelfTestCheck($bTopCancel And $iTopError = 1 And $g_iFrameDecisions = 0, "the callback of the top-level document stays at three arguments")

    $__g_vWV2NAV_Policy = "allow"
    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestThreeArguments

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWideNet
; Description ...: The wide event decides without the callback and without the name; the event of a frame writes its decision once
; ===============================================================================================================================
Func _TestWideNet()
    ; Instance 1 has a frame of its own event: that frame is left to the frame handler
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[1], "_CaptureFrame")
    $g_iFakeNameReads = 0
    $g_iFakeWideCancels = 0
    Local $iDecisions = $g_iFrameDecisions

    _FakeWideNavigation(1, 71)
    _SelfTestCheck($g_iFakeWideCancels = 1 And $g_bFakeLastWideCancel And $g_iFrameDecisions = $iDecisions And _
        $g_iFakeNameReads = 0, "the wide event never calls the callback, reads no name and cancels under a callback policy")

    ; The event of a frame under a fixed policy: no callback, the decision written once -
    ; an allow has to lift the cancel of the wide event in writing
    Local $pFrame = _FakeFrame("fixed")
    _FakeFrameBorn(1, $pFrame)
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[1], "deny")
    $g_iFakeFrameCancels = 0
    _FakeFrameNavigation($pFrame, 72)
    Local $bDeny = ($g_iFakeFrameCancels = 1 And $g_bFakeLastFrameCancel)

    _WebView2_SetFrameNavigationPolicy($g_pFakeView[1], "allow")
    $g_iFakeFrameCancels = 0
    _FakeFrameNavigation($pFrame, 73)
    _SelfTestCheck($bDeny And $g_iFakeFrameCancels = 1 And Not $g_bFakeLastFrameCancel And $g_iFrameDecisions = $iDecisions, _
        "under a fixed policy the event of a frame calls no callback and writes the decision exactly once: deny cancels, allow does not")

    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestWideNet

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCapability
; Description ...: A runtime without ICoreWebView2_4 registers nothing
; ===============================================================================================================================
Func _TestCapability()
    Local $iRows = $__g_iWV2FR_Count
    _SelfTestCheck(_SetError($g_pFakeView[3]) = "2/2" And $g_pFakeWideHandler[3] = 0 And _
        $g_pFakeCreatedHandler[3] = 0 And $__g_iWV2FR_Count = $iRows, _
        "an instance whose QueryInterface does not know ICoreWebView2_4 fails with 2/2, nothing is registered")
EndFunc   ; ==> _TestCapability

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestInstanceTable
; Description ...: One row per instance, registered once, forgotten on close, registered anew for a pointer given out again
; ===============================================================================================================================
Func _TestInstanceTable()
    Local $iRows = $__g_iWV2FR_Count
    _WebView2_SetFrameNavigationPolicy($g_pFakeView[0], "deny")
    Local $bOnce = ($__g_iWV2FR_Count = $iRows And $g_iFakeWideAdds[0] = 1 And $g_iFakeCreatedAdds[0] = 1)

    ; What _WebView2_Close does with the row of the instance. The runtime hands the pointer out again.
    _WV2FR_Forget($g_pFakeView[1])
    Local $bForgotten = ($__g_iWV2FR_Count = $iRows - 1 And _FakeFrameMark($g_pFakeView[1]) = -1)

    $g_bFakeRefuseCreated = True
    Local $sRefused = _SetError($g_pFakeView[1])
    $g_bFakeRefuseCreated = False
    Local $bRefused = ($sRefused = "2/1" And $g_iFakeWideAdds[1] = 2 And $g_iFakeCreatedAdds[1] = 1)

    ; The next call registers what is missing, and nothing twice
    _SelfTestCheck($bOnce And $bRefused And _SetError($g_pFakeView[1]) = "0/0" And $bForgotten And _
        $g_iFakeWideAdds[1] = 2 And $g_iFakeCreatedAdds[1] = 2 And $__g_iWV2FR_Count = $iRows And _
        _FakeFrameRefsHeld() = 0 And _FakeFrameViewRefsHeld() = 0, _
        "one row per instance and nothing registered twice; the row of a closed instance is forgotten and a pointer the runtime hands out again registers anew; a refused event is completed by the next call; no reference is kept")

    $__g_vWV2FNAV_Policy = "allow"
EndFunc   ; ==> _TestInstanceTable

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

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeFrameMark
; Description ...: The navigation id an instance remembers (-1 when it has no row)
; ===============================================================================================================================
Func _FakeFrameMark($pWebView2)
    For $i = 0 To $__g_iWV2FR_Count - 1
        If $__g_aWV2FR_Table[$i][$WV2FR_COL_WEBVIEW] = $pWebView2 Then Return $__g_aWV2FR_Table[$i][$WV2FR_COL_MARK]
    Next
    Return -1
EndFunc   ; ==> _FakeFrameMark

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

; The frame callback with its fourth parameter
Func _CaptureFrame($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    $g_sSeenUri = $sUri
    $g_bSeenUserInitiated = $bUserInitiated
    $g_bSeenRedirected = $bIsRedirected
    $g_sSeenName = $sFrameName
    $g_iFrameDecisions += 1
    Return False
EndFunc   ; ==> _CaptureFrame

; A frame callback from before the fourth parameter existed
Func _AnswerThree($sUri, $bUserInitiated, $bIsRedirected)
    $g_iThreeDecisions += 1
    Return False
EndFunc   ; ==> _AnswerThree

; ===============================================================================================================================
; End of FrameNavigationSelfTest.au3
; ===============================================================================================================================
