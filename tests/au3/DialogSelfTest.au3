#include "..\..\Include\WebView2_Dialog.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: DialogSelfTest
; Description ...: Self-test of the script dialog policy (Include/WebView2_Dialog.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: the mapping from the SDK kind number to the
; text the callback sees, the decision of every policy, the pass-through of the four
; texts, and that a refused input changes nothing. The wiring to the runtime (settings,
; event, Accept) is covered live by Examples/Example_ScriptDialogs.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/DialogSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_sSeenKind = ""
Global $g_sSeenMessage = ""
Global $g_sSeenUri = ""
Global $g_sSeenDefault = ""

_TestKindNames()
_TestPolicies()
_TestArguments()
_TestValidCallback()
_TestInvalidInput()
Exit _SelfTestDone("dialog-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestKindNames
; Description ...: The four SDK kinds become the texts the callback sees; anything else is unknown
; ===============================================================================================================================
Func _TestKindNames()
    _SelfTestSame(__WV2DIALOG_KindName($COREWEBVIEW2_SCRIPT_DIALOG_KIND_ALERT), "alert", "kind 0 is alert")
    _SelfTestSame(__WV2DIALOG_KindName($COREWEBVIEW2_SCRIPT_DIALOG_KIND_CONFIRM), "confirm", "kind 1 is confirm")
    _SelfTestSame(__WV2DIALOG_KindName($COREWEBVIEW2_SCRIPT_DIALOG_KIND_PROMPT), "prompt", "kind 2 is prompt")
    _SelfTestSame(__WV2DIALOG_KindName($COREWEBVIEW2_SCRIPT_DIALOG_KIND_BEFOREUNLOAD), "beforeunload", _
            "kind 3 is beforeunload")
    _SelfTestSame(__WV2DIALOG_KindName(99), "unknown", "a kind from a newer runtime stays unknown")
EndFunc   ; ==> _TestKindNames

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestPolicies
; Description ...: Every policy and every return value of a callback decides as specified
; ===============================================================================================================================
Func _TestPolicies()
    ; Fixed policies need no callback
    Local $aDecision = _Decision(False)
    _SelfTestCheck($aDecision[0] = False And $aDecision[3] = 0, "False dismisses")
    _SelfTestCheck($aDecision[1] = "" And $aDecision[2] = False, "a dismissal carries no result text")

    $aDecision = _Decision(True)
    _SelfTestCheck($aDecision[0] = True And $aDecision[3] = 0, "True accepts")
    _SelfTestCheck($aDecision[1] = "" And $aDecision[2] = False, "an acceptance carries no result text by itself")

    ; A function decides per dialog
    $aDecision = _Decision("_AnswerAccept")
    _SelfTestCheck($aDecision[0] = True And $aDecision[3] = 0, "a callback returning True accepts")

    $aDecision = _Decision("_AnswerDismiss")
    _SelfTestCheck($aDecision[0] = False And $aDecision[3] = 0, "a callback returning False dismisses")

    $aDecision = _Decision("_AnswerText")
    _SelfTestCheck($aDecision[0] = True, "a callback returning text accepts")
    _SelfTestSame($aDecision[1], "Grace", "the returned text is the result text")
    _SelfTestCheck($aDecision[2] = True, "the result text is marked as set")

    $aDecision = _Decision("_AnswerEmptyText")
    _SelfTestCheck($aDecision[0] = True And $aDecision[2] = True, "an empty returned text is a result text")
    _SelfTestSame($aDecision[1], "", "an empty result text stays empty")

    $aDecision = _Decision("_AnswerNothing")
    _SelfTestCheck($aDecision[0] = False And $aDecision[3] = 0, "a callback without a return value dismisses")

    $aDecision = _Decision("_AnswerNumber")
    _SelfTestCheck($aDecision[0] = False And $aDecision[3] = 0, "a number is not True and dismisses")

    $aDecision = _Decision("_NoSuchDialogFunction")
    _SelfTestCheck($aDecision[0] = False And $aDecision[3] = 1, "an undefined callback is reported")
    _SelfTestSame($aDecision[1], "", "an undefined callback carries no result text")

    $__g_vWV2DIALOG_Callback = False
EndFunc   ; ==> _TestPolicies

; #FUNCTION# ====================================================================================================================
; Name ..........: _Decision
; Description ...: Run one decision and return [accept, result text, has result text, @error]
; ===============================================================================================================================
Func _Decision($vPolicy, $sKind = "confirm", $sMessage = "m", $sUri = "u", $sDefaultText = "d")
    $__g_vWV2DIALOG_Callback = $vPolicy
    Local $sResultText = "unchanged"
    Local $bHasResultText = True
    Local $bAccept = __WV2DIALOG_Decide($sKind, $sMessage, $sUri, $sDefaultText, $sResultText, $bHasResultText)
    Local $iError = @error
    Local $aReturn[4] = [$bAccept, $sResultText, $bHasResultText, $iError]
    Return $aReturn
EndFunc   ; ==> _Decision

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestArguments
; Description ...: The four texts reach the callback unchanged and in the documented order
; ===============================================================================================================================
Func _TestArguments()
    ; Quotes, backslash, line feed, a Unicode line separator and NUL - all in one text
    Local $sHostile = 'a"b\c' & Chr(10) & ChrW(0x2028) & Chr(0) & "z"
    Local $aDecision = _Decision("_CaptureDialog", "prompt", $sHostile, "https://example.invalid/page", "Ada")

    _SelfTestCheck($aDecision[0] = True And $aDecision[3] = 0, "the capturing callback accepts")
    _SelfTestSame($g_sSeenKind, "prompt", "the kind arrives first")
    _SelfTestSame($g_sSeenMessage, $sHostile, "the message arrives unchanged")
    _SelfTestSame($g_sSeenUri, "https://example.invalid/page", "the address arrives third")
    _SelfTestSame($g_sSeenDefault, "Ada", "the default text arrives fourth")

    $__g_vWV2DIALOG_Callback = False
EndFunc   ; ==> _TestArguments

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestValidCallback
; Description ...: The policy accepts booleans and defined functions, nothing else
; ===============================================================================================================================
Func _TestValidCallback()
    _SelfTestCheck(__WV2DIALOG_IsValidCallback(False), "False is a valid policy")
    _SelfTestCheck(__WV2DIALOG_IsValidCallback(True), "True is a valid policy")
    _SelfTestCheck(__WV2DIALOG_IsValidCallback("_CaptureDialog"), "a defined function name is a valid policy")
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback("_NoSuchDialogFunction"), "an undefined function name is refused")
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback(""), "an empty name is refused")
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback(5), "a number is refused")
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback(Null), "Null is refused")
    ; The identifier guard keeps Execute and Call free of code
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback("_CaptureDialog()"), "a name with parentheses is refused")
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback("_CaptureDialog & MsgBox"), "a name with an operator is refused")
    _SelfTestCheck(Not __WV2DIALOG_IsValidCallback("_Capture" & Chr(10) & "Dialog"), "a name with a line feed is refused")
EndFunc   ; ==> _TestValidCallback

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

    _SelfTestCheck($__g_vWV2DIALOG_Callback = False, "a refused call leaves the policy alone")
    _SelfTestCheck($__g_iWV2DIALOG_EventCount = 0, "a refused call registers no event")
EndFunc   ; ==> _TestInvalidInput

; #FUNCTION# ====================================================================================================================
; Name ..........: _SetError
; Description ...: Call the public function and return "@error/@extended" as text
; ===============================================================================================================================
Func _SetError($vWebView2)
    _WebView2_SetScriptDialogCallback($vWebView2)
    Local $iError = @error, $iExtended = @extended
    Return $iError & "/" & $iExtended
EndFunc   ; ==> _SetError

; --- callbacks used by the policy checks (never called by the runtime here) -----------------

Func _AnswerAccept($sKind, $sMessage, $sUri, $sDefaultText)
    Return True
EndFunc   ; ==> _AnswerAccept

Func _AnswerDismiss($sKind, $sMessage, $sUri, $sDefaultText)
    Return False
EndFunc   ; ==> _AnswerDismiss

Func _AnswerText($sKind, $sMessage, $sUri, $sDefaultText)
    Return "Grace"
EndFunc   ; ==> _AnswerText

Func _AnswerEmptyText($sKind, $sMessage, $sUri, $sDefaultText)
    Return ""
EndFunc   ; ==> _AnswerEmptyText

Func _AnswerNothing($sKind, $sMessage, $sUri, $sDefaultText)
    ; no Return on purpose: a forgotten answer dismisses
EndFunc   ; ==> _AnswerNothing

Func _AnswerNumber($sKind, $sMessage, $sUri, $sDefaultText)
    Return 1
EndFunc   ; ==> _AnswerNumber

Func _CaptureDialog($sKind, $sMessage, $sUri, $sDefaultText)
    $g_sSeenKind = $sKind
    $g_sSeenMessage = $sMessage
    $g_sSeenUri = $sUri
    $g_sSeenDefault = $sDefaultText
    Return True
EndFunc   ; ==> _CaptureDialog

; ===============================================================================================================================
; End of DialogSelfTest.au3
; ===============================================================================================================================
