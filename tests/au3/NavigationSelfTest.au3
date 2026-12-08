#include "..\..\Include\WebView2_Navigation.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: NavigationSelfTest
; Description ...: Self-test of the navigation policy (Include/WebView2_Navigation.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: which texts, lists, names and references are
; policies, the decision of every policy per navigation, the origin an address is
; compared as, the three values the callback sees, and that a refused input changes
; nothing. The wiring to the runtime (event, put_Cancel) is covered live by
; Examples/Example_NavigationPolicy.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/NavigationSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_sSeenUri = ""
Global $g_bSeenUserInitiated = 0
Global $g_bSeenRedirected = 0

_TestValidPolicy()
_TestDecidePolicies()
_TestCallbackDecide()
_TestArguments()
_TestOrigin()
_TestInvalidInput()
Exit _SelfTestDone("navigation-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestValidPolicy
; Description ...: The two texts, lists of origins and defined callbacks are policies, everything else is refused
; ===============================================================================================================================
Func _TestValidPolicy()
    _SelfTestCheck(__WV2NAV_IsValidPolicy("deny"), "deny is a valid policy")
    _SelfTestCheck(__WV2NAV_IsValidPolicy("allow"), "allow is a valid policy")
    _SelfTestSame(__WV2NAV_IsValidPolicy("DENY"), "deny", "the policy text is stored lowered")

    Local $aList[2] = ["https://Example.org:443/page", "data"]
    Local $aStored = __WV2NAV_IsValidPolicy($aList)
    _SelfTestCheck(IsArray($aStored), "a list of origins is a valid policy")
    _SelfTestSame($aStored[0], "https://example.org", "a list entry is stored as its origin")
    _SelfTestSame($aStored[1], "data", "a scheme rule is stored as its word")

    _SelfTestCheck(__WV2NAV_IsValidPolicy("_CaptureNavigation"), "a defined function name is a valid policy")

    _SelfTestCheck(Not __WV2NAV_IsValidPolicy("_NoSuchNavigationFunction"), "an undefined function name is refused")
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy(""), "an empty name is refused")
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy(5), "a number is refused")
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy(Null), "Null is refused")
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy("block"), "a text that is neither is refused")
    ; The identifier guard keeps Execute and Call free of code
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy("_CaptureNavigation()"), "a name with parentheses is refused")
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy("_CaptureNavigation & ShellExecute"), "a name with an operator is refused")
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy("_Capture" & Chr(10) & "Navigation"), "a name with a line feed is refused")

    Local $aEmpty[0]
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy($aEmpty), "an empty list is refused")
    Local $aMatrix[3][2]
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy($aMatrix), "a two-dimensional list is refused")
    Local $aWithEmpty[2] = ["https://example.org", ""]
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy($aWithEmpty), "a list with an empty entry is refused")
    Local $aWithText[2] = ["https://example.org", "not an address"]
    _SelfTestCheck(Not __WV2NAV_IsValidPolicy($aWithText), "a list entry that is no address is refused")

    ; A reference instead of a name: the guard passes it on unchanged; a function
    ; reference reads falsy as a condition, so the result is measured by IsFunc
    Local $fRef = _CaptureNavigation
    Local $vRefPolicy = __WV2NAV_IsValidPolicy($fRef)
    _SelfTestCheck(@error = 0 And IsFunc($vRefPolicy) = 1, "a function reference is a valid policy")
EndFunc   ; ==> _TestValidPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDecidePolicies
; Description ...: Every fixed policy decides as specified; the list compares origins and scheme rules
; ===============================================================================================================================
Func _TestDecidePolicies()
    Local $aDecision = _Decision("deny", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "deny cancels")

    $aDecision = _Decision("allow", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = False And $aDecision[1] = 0, "allow lets the runtime decide")

    Local $aAllowed[2] = ["https://example.org", "data"]

    $aDecision = _Decision($aAllowed, "https://example.org/page?x=1")
    _SelfTestCheck($aDecision[0] = False, "a listed origin lets its pages through")

    $aDecision = _Decision($aAllowed, "HTTPS://EXAMPLE.ORG:443/other")
    _SelfTestCheck($aDecision[0] = False, "the origin compares without case and default port")

    $aDecision = _Decision($aAllowed, "https://example.org:8443/")
    _SelfTestCheck($aDecision[0] = True, "the same host on another port is another origin")

    $aDecision = _Decision($aAllowed, "https://evil.org/page")
    _SelfTestCheck($aDecision[0] = True, "another origin is canceled")

    $aDecision = _Decision($aAllowed, "about:blank")
    _SelfTestCheck($aDecision[0] = True, "an address without a scheme rule is canceled")

    $aDecision = _Decision($aAllowed, "data:text/html,<b>hi</b>")
    _SelfTestCheck($aDecision[0] = False, "the scheme rule lets every data address through")

    Local $aHttpRule[1] = ["http"]
    $aDecision = _Decision($aHttpRule, "http://anything.example/")
    _SelfTestCheck($aDecision[0] = False, "a bare scheme rule lets every address of the scheme through")

    $aDecision = _Decision($aHttpRule, "https://example.org/")
    _SelfTestCheck($aDecision[0] = True, "a bare scheme rule of one scheme keeps others canceled")

    $__g_vWV2NAV_Policy = "allow"
EndFunc   ; ==> _TestDecidePolicies

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackDecide
; Description ...: Only an explicit True lets the navigation happen; a callback that cannot be called cancels
; ===============================================================================================================================
Func _TestCallbackDecide()
    Local $aDecision = _Decision("_AnswerGo", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = False And $aDecision[1] = 0, "a callback returning True lets the navigation happen")

    $aDecision = _Decision("_AnswerStop", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "a callback returning False cancels")

    $aDecision = _Decision("_AnswerNothing", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "a callback without a return value cancels")

    $aDecision = _Decision("_AnswerNumber", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "a number is not True and cancels")

    $aDecision = _Decision("_NoSuchNavigationFunction", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 1, "an undefined callback is reported and cancels")

    Local $fRef = _AnswerStop
    $aDecision = _Decision($fRef, "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "a callback reference decides like its name")

    $__g_vWV2NAV_Policy = "allow"
EndFunc   ; ==> _TestCallbackDecide

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestArguments
; Description ...: Address, user flag and redirect flag arrive in this order, all unchanged
; ===============================================================================================================================
Func _TestArguments()
    ; Quotes, backslash, line feed, a Unicode line separator and NUL - all in one address
    Local $sHostile = 'a"b\c' & Chr(10) & ChrW(0x2028) & Chr(0) & "z"
    Local $aDecision = _Decision("_CaptureNavigation", $sHostile, False, True)

    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = 0, "the capturing callback cancels")
    _SelfTestSame($g_sSeenUri, $sHostile, "the address arrives unchanged")
    _SelfTestCheck($g_bSeenUserInitiated = False, "the user flag arrives second")
    _SelfTestCheck($g_bSeenRedirected = True, "the redirect flag arrives third")

    $aDecision = _Decision("_CaptureNavigation", "https://example.org/click", True, False)
    _SelfTestCheck($g_bSeenUserInitiated = True, "a navigation started by the user reports so")
    _SelfTestCheck($g_bSeenRedirected = False, "the first start of a chain is no redirect")

    $__g_vWV2NAV_Policy = "allow"
EndFunc   ; ==> _TestArguments

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestOrigin
; Description ...: What an address is compared as: scheme and host lowered, default port left out
; ===============================================================================================================================
Func _TestOrigin()
    _SelfTestSame(__WV2NAV_Origin("https://Example.org/P/a?x=1#f"), "https://example.org", "the path is no part of the origin")
    _SelfTestSame(__WV2NAV_Origin("http://example.org:80/"), "http://example.org", "the default port of http is left out")
    _SelfTestSame(__WV2NAV_Origin("https://example.org:443"), "https://example.org", "the default port of https is left out")
    _SelfTestSame(__WV2NAV_Origin("https://example.org:8443/"), "https://example.org:8443", "another port is kept")
    _SelfTestSame(__WV2NAV_Origin("HTTPS://EXAMPLE.ORG"), "https://example.org", "scheme and host compare lowered")
    _SelfTestSame(__WV2NAV_Origin("https://[::1]:8080/x"), "https://[::1]:8080", "an IPv6 host keeps its port")
    _SelfTestSame(__WV2NAV_Origin("https://[::1]/"), "https://[::1]", "an IPv6 host without a port stays bare")
    _SelfTestSame(__WV2NAV_Origin("ftp://example.org:21/"), "ftp://example.org:21", "only http and https have a default port")
    _SelfTestSame(__WV2NAV_Origin("data"), "data", "a single word is a scheme rule")
    _SelfTestSame(__WV2NAV_Origin("DATA"), "data", "a scheme rule compares lowered")

    _SelfTestSame(__WV2NAV_Origin("about:blank"), "", "about is no origin and no scheme rule")
    _SelfTestSame(__WV2NAV_Origin("file:///C:/x"), "", "a file address with an empty host is no origin")
    _SelfTestSame(__WV2NAV_Origin("data:text/html,<b>x</b>"), "", "a data address is no origin")
    _SelfTestSame(__WV2NAV_Origin(""), "", "an empty text is no origin")
    _SelfTestSame(__WV2NAV_Origin(5), "", "a number is no origin")
    _SelfTestSame(__WV2NAV_Origin("https://"), "", "a scheme without a host is no origin")
    _SelfTestSame(__WV2NAV_Origin("https://exa mple.org/"), "", "a host with a space is no origin")
    _SelfTestSame(__WV2NAV_Origin(" https://example.org/"), "", "whitespace before the scheme stops it")
EndFunc   ; ==> _TestOrigin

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

    ; Ptr(1) passes the pointer check but is no instance: the policy check runs
    ; before the instance is touched, so these never reach a real WebView2 call
    _SelfTestSame(_SetError(Ptr(1), 5), "1/2", "a number instead of a policy is refused")
    _SelfTestSame(_SetError(Ptr(1), ""), "1/2", "an empty policy is refused")
    _SelfTestSame(_SetError(Ptr(1), "block"), "1/2", "a policy that is neither is refused")
    _SelfTestSame(_SetError(Ptr(1), "_NoSuchNavigationFunction"), "1/2", "an undefined callback name is refused")
    _SelfTestSame(_SetError(Ptr(1), $aEmpty), "1/2", "an empty list is refused")
    _SelfTestSame(_SetError(Ptr(1), $aMatrix), "1/2", "a two-dimensional list is refused")

    _SelfTestCheck($__g_vWV2NAV_Policy = "allow", "a refused call leaves the policy alone")
    _SelfTestCheck($__g_iWV2EV_Count = 0, "a refused call registers no event")
EndFunc   ; ==> _TestInvalidInput

; #FUNCTION# ====================================================================================================================
; Name ..........: _SetError
; Description ...: Call the public function and return "@error/@extended" as text
; ===============================================================================================================================
Func _SetError($vWebView2, $vPolicy = Default)
    If $vPolicy = Default Then
        _WebView2_SetNavigationPolicy($vWebView2)
    Else
        _WebView2_SetNavigationPolicy($vWebView2, $vPolicy)
    EndIf
    Local $iError = @error, $iExtended = @extended
    Return $iError & "/" & $iExtended
EndFunc   ; ==> _SetError

; #FUNCTION# ====================================================================================================================
; Name ..........: _Decision
; Description ...: Run one decision and return [cancel, @error]
; ===============================================================================================================================
Func _Decision($vPolicy, $sUri = "https://example.org/page", $bUserInitiated = True, $bIsRedirected = False)
    $__g_vWV2NAV_Policy = $vPolicy
    Local $bCancel = __WV2NAV_Decide($sUri, $bUserInitiated, $bIsRedirected)
    Local $iError = @error
    Local $aReturn[2] = [$bCancel, $iError]
    Return $aReturn
EndFunc   ; ==> _Decision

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

Func _CaptureNavigation($sUri, $bUserInitiated, $bIsRedirected)
    $g_sSeenUri = $sUri
    $g_bSeenUserInitiated = $bUserInitiated
    $g_bSeenRedirected = $bIsRedirected
    Return False
EndFunc   ; ==> _CaptureNavigation

; ===============================================================================================================================
; End of NavigationSelfTest.au3
; ===============================================================================================================================
