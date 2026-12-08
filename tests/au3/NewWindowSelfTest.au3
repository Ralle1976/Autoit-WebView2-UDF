#include "..\..\Include\WebView2_NewWindow.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: NewWindowSelfTest
; Description ...: Self-test of the new window policy (Include/WebView2_NewWindow.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: which texts, names and references are policies,
; the decision of every policy per request, the two texts the callback sees, the
; validation of an address the system browser would receive, and that a refused input
; changes nothing. The wiring to the runtime (event, put_Handled, ShellExecute) is
; covered live by Examples/Example_NewWindow.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/NewWindowSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_sSeenUri = ""
Global $g_bSeenUserInitiated = 0

_TestValidPolicy()
_TestDecidePolicies()
_TestCallbackDecide()
_TestArguments()
_TestWebUri()
_TestInvalidInput()
Exit _SelfTestDone("newwindow-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestValidPolicy
; Description ...: The three texts and defined functions are policies, everything else is refused
; ===============================================================================================================================
Func _TestValidPolicy()
    _SelfTestCheck(__WV2NW_IsValidPolicy("deny"), "deny is a valid policy")
    _SelfTestCheck(__WV2NW_IsValidPolicy("allow"), "allow is a valid policy")
    _SelfTestCheck(__WV2NW_IsValidPolicy("browser"), "browser is a valid policy")
    _SelfTestCheck(__WV2NW_IsValidPolicy("DENY"), "the policy text is case insensitive")
    _SelfTestCheck(__WV2NW_IsValidPolicy("Browser"), "the policy text keeps its case insensitivity")

    _SelfTestCheck(__WV2NW_IsValidPolicy("_CaptureRequest"), "a defined function name is a valid policy")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy("_NoSuchNewWindowFunction"), "an undefined function name is refused")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy(""), "an empty name is refused")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy(5), "a number is refused")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy(Null), "Null is refused")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy("block"), "a text that is not one of the three is refused")
    ; The identifier guard keeps Execute and Call free of code
    _SelfTestCheck(Not __WV2NW_IsValidPolicy("_CaptureRequest()"), "a name with parentheses is refused")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy("_CaptureRequest & ShellExecute"), "a name with an operator is refused")
    _SelfTestCheck(Not __WV2NW_IsValidPolicy("_Capture" & Chr(10) & "Request"), "a name with a line feed is refused")

    ; A reference instead of a name
    Local $fRef = _CaptureRequest
    _SelfTestCheck(__WV2NW_IsValidPolicy($fRef), "a function reference is a valid policy")
EndFunc   ; ==> _TestValidPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDecidePolicies
; Description ...: Every fixed policy decides as specified; only "browser" asks for the system browser
; ===============================================================================================================================
Func _TestDecidePolicies()
    Local $aDecision = _Decision("deny", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 0, "deny blocks")
    _SelfTestCheck($aDecision[1] = False, "deny asks for no browser")

    $aDecision = _Decision("allow", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = False And $aDecision[2] = 0, "allow lets the runtime decide")

    $aDecision = _Decision("browser", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True, "browser blocks the window")
    _SelfTestCheck($aDecision[1] = True, "browser asks for the system browser")

    $aDecision = _Decision("browser", "about:blank")
    _SelfTestCheck($aDecision[0] = True And $aDecision[1] = False, "browser blocks a non-web address without opening one")

    ; A text that __WV2NW_IsValidPolicy refuses cannot be called - if one reaches
    ; Decide anyway it blocks and says so
    $aDecision = _Decision("block", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 1, "an unknown policy blocks and reports")

    $__g_vWV2NW_Policy = "allow"
EndFunc   ; ==> _TestDecidePolicies

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCallbackDecide
; Description ...: Only an explicit True lets the window open; a callback that cannot be called blocks
; ===============================================================================================================================
Func _TestCallbackDecide()
    Local $aDecision = _Decision("_AnswerOpen", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = False And $aDecision[2] = 0, "a callback returning True lets the window open")

    $aDecision = _Decision("_AnswerBlock", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 0, "a callback returning False blocks")

    $aDecision = _Decision("_AnswerNothing", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 0, "a callback without a return value blocks")

    $aDecision = _Decision("_AnswerNumber", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 0, "a number is not True and blocks")

    $aDecision = _Decision("_NoSuchNewWindowFunction", "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 1, "an undefined callback is reported and blocks")

    Local $fRef = _AnswerBlock
    $aDecision = _Decision($fRef, "https://example.org/page")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 0, "a callback reference decides like its name")

    $__g_vWV2NW_Policy = "allow"
EndFunc   ; ==> _TestCallbackDecide

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestArguments
; Description ...: The address arrives first and the user flag second, both unchanged
; ===============================================================================================================================
Func _TestArguments()
    ; Quotes, backslash, line feed, a Unicode line separator and NUL - all in one address
    Local $sHostile = 'a"b\c' & Chr(10) & ChrW(0x2028) & Chr(0) & "z"
    Local $aDecision = _Decision("_CaptureRequest", $sHostile, False)

    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = 0, "the capturing callback blocks")
    _SelfTestSame($g_sSeenUri, $sHostile, "the address arrives unchanged")
    _SelfTestCheck($g_bSeenUserInitiated = False, "the user flag arrives second")

    $aDecision = _Decision("_CaptureRequest", "https://example.org/click", True)
    _SelfTestCheck($g_bSeenUserInitiated = True, "a user initiated request reports so")

    $__g_vWV2NW_Policy = "allow"
EndFunc   ; ==> _TestArguments

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWebUri
; Description ...: http and https are web addresses; everything a page could smuggle in is not
; ===============================================================================================================================
Func _TestWebUri()
    _SelfTestCheck(__WV2NW_IsWebUri("http://example.org/"), "http is a web address")
    _SelfTestCheck(__WV2NW_IsWebUri("https://example.org/a/b?x=1#f"), "https with path, query and fragment is one")
    _SelfTestCheck(__WV2NW_IsWebUri("HTTPS://EXAMPLE.ORG/"), "the scheme is case insensitive")
    _SelfTestCheck(__WV2NW_IsWebUri("https://example.org:8080/path"), "a port does not stop it")

    _SelfTestCheck(Not __WV2NW_IsWebUri("about:blank"), "about is not a web address")
    _SelfTestCheck(Not __WV2NW_IsWebUri("ftp://example.org/"), "ftp is not a web address")
    _SelfTestCheck(Not __WV2NW_IsWebUri("mailto:someone@example.org"), "mailto is not a web address")
    _SelfTestCheck(Not __WV2NW_IsWebUri("javascript:alert(1)"), "a script scheme is not a web address")
    _SelfTestCheck(Not __WV2NW_IsWebUri("https://"), "a scheme without an address is not a web address")
    _SelfTestCheck(Not __WV2NW_IsWebUri(""), "an empty text is not a web address")
    _SelfTestCheck(Not __WV2NW_IsWebUri("https://example.org/a b"), "whitespace in the address stops it")
    _SelfTestCheck(Not __WV2NW_IsWebUri('https://example.org/a"b'), "a quote in the address stops it")
    _SelfTestCheck(Not __WV2NW_IsWebUri("https://example.org/a" & Chr(10) & "b"), "a line feed in the address stops it")
    _SelfTestCheck(Not __WV2NW_IsWebUri("https://example.org/a" & Chr(1) & "b"), "a control character stops it")

    ; One character more than the address limit allows
    Local $sLong = "https://"
    For $i = 1 To 2049
        $sLong &= "a"
    Next
    _SelfTestCheck(Not __WV2NW_IsWebUri($sLong), "an address past the length limit stops it")
EndFunc   ; ==> _TestWebUri

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestInvalidInput
; Description ...: Broken WebView2 input is refused with the documented code and changes nothing
; ===============================================================================================================================
Func _TestInvalidInput()
    Local $aShort[2] = [1, 2]
    Local $aMatrix[3][2]

    _SelfTestSame(_SetError(0), "1/1", "a number instead of a WebView2 is refused")
    _SelfTestSame(_SetError($aShort), "1/1", "an array with two elements is refused")
    _SelfTestSame(_SetError($aMatrix), "1/1", "a two-dimensional array is refused")
    _SelfTestSame(_SetError("text"), "1/1", "a string instead of a WebView2 is refused")

    ; Ptr(1) passes the pointer check but is no instance: the policy check runs
    ; before the instance is touched, so these never reach a real WebView2 call
    _SelfTestSame(_SetError(Ptr(1), 5), "1/2", "a number instead of a policy is refused")
    _SelfTestSame(_SetError(Ptr(1), ""), "1/2", "an empty policy is refused")
    _SelfTestSame(_SetError(Ptr(1), "block"), "1/2", "a policy that is not one of the three is refused")
    _SelfTestSame(_SetError(Ptr(1), "_NoSuchNewWindowFunction"), "1/2", "an undefined callback name is refused")

    _SelfTestCheck($__g_vWV2NW_Policy = "allow", "a refused call leaves the policy alone")
    _SelfTestCheck($__g_iWV2EV_Count = 0, "a refused call registers no event")
EndFunc   ; ==> _TestInvalidInput

; #FUNCTION# ====================================================================================================================
; Name ..........: _SetError
; Description ...: Call the public function and return "@error/@extended" as text
; ===============================================================================================================================
Func _SetError($vWebView2, $vPolicy = Default)
    If $vPolicy = Default Then
        _WebView2_SetNewWindowPolicy($vWebView2)
    Else
        _WebView2_SetNewWindowPolicy($vWebView2, $vPolicy)
    EndIf
    Local $iError = @error, $iExtended = @extended
    Return $iError & "/" & $iExtended
EndFunc   ; ==> _SetError

; #FUNCTION# ====================================================================================================================
; Name ..........: _Decision
; Description ...: Run one decision and return [block, asks for the browser, @error]
; ===============================================================================================================================
Func _Decision($vPolicy, $sUri, $bUserInitiated = True)
    $__g_vWV2NW_Policy = $vPolicy
    Local $bOpenBrowser = True
    Local $bBlock = __WV2NW_Decide($sUri, $bUserInitiated, $bOpenBrowser)
    Local $iError = @error
    Local $aReturn[3] = [$bBlock, $bOpenBrowser, $iError]
    Return $aReturn
EndFunc   ; ==> _Decision

; --- callbacks used by the policy checks (never called by the runtime here) -----------------

Func _AnswerOpen($sUri, $bUserInitiated)
    Return True
EndFunc   ; ==> _AnswerOpen

Func _AnswerBlock($sUri, $bUserInitiated)
    Return False
EndFunc   ; ==> _AnswerBlock

Func _AnswerNothing($sUri, $bUserInitiated)
    ; no Return on purpose: a forgotten answer blocks
EndFunc   ; ==> _AnswerNothing

Func _AnswerNumber($sUri, $bUserInitiated)
    Return 1
EndFunc   ; ==> _AnswerNumber

Func _CaptureRequest($sUri, $bUserInitiated)
    $g_sSeenUri = $sUri
    $g_bSeenUserInitiated = $bUserInitiated
    Return False
EndFunc   ; ==> _CaptureRequest

; ===============================================================================================================================
; End of NewWindowSelfTest.au3
; ===============================================================================================================================
