#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: ScriptDialogs_Proof (support file of Example_ScriptDialogs.au3)
; Description ...: The checks behind the /proof switch of the script dialog example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_ScriptDialogs.au3 loads the demo page and hands the
; WebView2 array and the name of a function that takes one report line to
; _ScriptDialogs_RunProof.
;
; Every check goes through the public function or through a page click; the page itself
; writes what confirm(), prompt() and alert() returned into its readout, so the report
; shows the value the page really saw. Three lines of the report run the same check
; twice, because a second registration must not answer one dialog twice.
;
; A failure line names the check and the place of a difference, never the text: the
; report must not carry page content.
; ===============================================================================================================================

Global $g_iDialogCount = 0
Global $g_aDialogKind[16]
Global $g_aDialogMessage[16]
Global $g_aDialogUri[16]
Global $g_aDialogDefault[16]

; What the page read under each policy: one row for the picture, taken where the
; checks read it. The values stand on the page for everyone to see, so the rows may
; carry them where a report line may not.
Global $g_iPolicyRows = 0
Global $g_aPolicyLabel[8]
Global $g_aPolicyValue[8]

; #FUNCTION# ====================================================================================================================
; Name ..........: _ScriptDialogs_RunProof
; Description ...: Runs every check against the loaded demo page and leaves the result on the page
; Syntax ........: _ScriptDialogs_RunProof($aWebView2, $sSink)
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _ScriptDialogs_RunProof($aWebView2, $sSink)
    $g_sProofSink = $sSink
    $g_iProofFailed = 0
    $g_iProofPassed = 0
    $g_iPolicyRows = 0

    _ProofInvalidInput($aWebView2)
    _ProofDismiss($aWebView2)
    _ProofAccept($aWebView2)
    _ProofCallback($aWebView2)
    _ProofHostileMessage($aWebView2)
    _ProofDuringWait($aWebView2)

    ; Both go to the page for the picture
    _ProofShowPolicies($aWebView2)
    Local $sDetail = "WebView2 " & _WebView2_GetVersion($aWebView2) & " - " & (@AutoItX64 ? "x64" : "x86")
    _WebView2_ExecuteScript($aWebView2, "markDialogs(" & $g_iProofPassed & "," & $g_iProofFailed & "," & _
            _WebView2_JsonQuote($sDetail) & ")")
    Return $g_iProofFailed
EndFunc   ; ==> _ScriptDialogs_RunProof

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofInvalidInput
; Description ...: Broken input is refused before the instance is touched
; ===============================================================================================================================
Func _ProofInvalidInput($aWebView2)
    _ProofSection("invalid input changes nothing")

    _ProofCheck("no WebView2 gives 1/1", _WebView2_SetScriptDialogCallback(0), @error, @extended, False, 1, 1)
    _ProofCheck("a short array gives 1/1", _WebView2_SetScriptDialogCallback(_TwoValues()), @error, @extended, _
            False, 1, 1)
    _ProofCheck("a number as callback gives 1/2", _WebView2_SetScriptDialogCallback($aWebView2, 5), _
            @error, @extended, False, 1, 2)
    _ProofCheck("an undefined function gives 1/2", _WebView2_SetScriptDialogCallback($aWebView2, "NoSuchDialogFunc"), _
            @error, @extended, False, 1, 2)
    _ProofCheck("a name with code gives 1/2", _WebView2_SetScriptDialogCallback($aWebView2, "MsgBox(0)"), _
            @error, @extended, False, 1, 2)
EndFunc   ; ==> _ProofInvalidInput

Func _TwoValues()
    Local $a[2] = [1, 2]
    Return $a
EndFunc   ; ==> _TwoValues

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofDismiss
; Description ...: The default policy dismisses: confirm false, prompt null, the page runs on
; ===============================================================================================================================
Func _ProofDismiss($aWebView2)
    _ProofSection("the default policy dismisses")

    _ProofCheck("the default call is accepted", _WebView2_SetScriptDialogCallback($aWebView2), @error, @extended, True, 0)

    Local $hTimer = TimerInit()
    Local $bClick = _WebView2_ClickElement($aWebView2, "#order")
    Local $iError = @error, $iExtended = @extended
    Local $iMs = TimerDiff($hTimer)
    _ProofCheck("a click that opens confirm returns", $bClick, $iError, $iExtended, True, 0)
    _ProofMeasure("the click did not wait for a human", $iMs < 3000, $iMs)
    _ProofCheck("confirm read false", _WebView2_GetElementText($aWebView2, "#confirm-out"), @error, @extended, "false", 0)

    $hTimer = TimerInit()
    $bClick = _WebView2_ClickElement($aWebView2, "#name")
    $iError = @error
    $iExtended = @extended
    $iMs = TimerDiff($hTimer)
    _ProofCheck("a click that opens prompt returns", $bClick, $iError, $iExtended, True, 0)
    _ProofMeasure("the prompt click did not wait for a human", $iMs < 3000, $iMs)
    _ProofCheck("prompt read null", _WebView2_GetElementText($aWebView2, "#prompt-out"), @error, @extended, "null", 0)

    _ProofPolicy("no callback", "confirm " & _WebView2_GetElementText($aWebView2, "#confirm-out") & _
            ", prompt " & _WebView2_GetElementText($aWebView2, "#prompt-out"))
EndFunc   ; ==> _ProofDismiss

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofAccept
; Description ...: True accepts: confirm true, prompt its default text, alert runs on
; ===============================================================================================================================
Func _ProofAccept($aWebView2)
    _ProofSection("True accepts every dialog")

    _ProofCheck("the accept policy is accepted", _WebView2_SetScriptDialogCallback($aWebView2, True), _
            @error, @extended, True, 0)

    _ProofCheck("a confirm click returns", _WebView2_ClickElement($aWebView2, "#order"), @error, @extended, True, 0)
    _ProofCheck("confirm read true", _WebView2_GetElementText($aWebView2, "#confirm-out"), @error, @extended, "true", 0)
    _ProofCheck("a prompt click returns", _WebView2_ClickElement($aWebView2, "#name"), @error, @extended, True, 0)
    _ProofCheck("prompt read its default text", _WebView2_GetElementText($aWebView2, "#prompt-out"), _
            @error, @extended, "Ada", 0)
    _ProofCheck("an alert click returns", _WebView2_ClickElement($aWebView2, "#alert"), @error, @extended, True, 0)
    _ProofCheck("the script after alert ran", _WebView2_GetElementText($aWebView2, "#alert-out"), _
            @error, @extended, "after alert", 0)

    _ProofPolicy("True", "confirm " & _WebView2_GetElementText($aWebView2, "#confirm-out") & _
            ", prompt " & _WebView2_GetElementText($aWebView2, "#prompt-out") & _
            ", alert " & _WebView2_GetElementText($aWebView2, "#alert-out"))
EndFunc   ; ==> _ProofAccept

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofCallback
; Description ...: A function decides per dialog, sees kind, message, address and default text
; ===============================================================================================================================
Func _ProofCallback($aWebView2)
    _ProofSection("a function decides per dialog")

    _ProofCheck("the callback policy is accepted", _WebView2_SetScriptDialogCallback($aWebView2, "_ScriptDialogForProof"), _
            @error, @extended, True, 0)
    ; A second call must not register a second event: one dialog, one callback
    _ProofCheck("a second call is accepted", _WebView2_SetScriptDialogCallback($aWebView2, "_ScriptDialogForProof"), _
            @error, @extended, True, 0)

    $g_iDialogCount = 0
    _ProofCheck("a confirm click returns", _WebView2_ClickElement($aWebView2, "#order"), @error, @extended, True, 0)
    _ProofCheck("one dialog, one callback", _ProofSame($g_iDialogCount, 1), 0, 0, True, 0)
    _ProofCheck("the kind is confirm", _ProofSame($g_aDialogKind[0], "confirm"), 0, 0, True, 0)
    _ProofCheck("the message arrives", _ProofSame($g_aDialogMessage[0], "Place order?"), 0, 0, True, 0)
    _ProofFact("the callback sees a page address", $g_aDialogUri[0] <> "")
    ; NavigateToString runs the page from a data: URL; _WebView2_GetSource reports
    ; about:blank for it, so the address is checked by its scheme, not by equality
    _ProofCheck("the address is the data URL of the page", _ProofSame(StringLeft($g_aDialogUri[0], 5), "data:"), _
            0, 0, True, 0)

    _ProofCheck("a prompt click returns", _WebView2_ClickElement($aWebView2, "#name"), @error, @extended, True, 0)
    _ProofCheck("one more dialog, one more callback", _ProofSame($g_iDialogCount, 2), 0, 0, True, 0)
    _ProofCheck("the kind is prompt", _ProofSame($g_aDialogKind[1], "prompt"), 0, 0, True, 0)
    _ProofCheck("the default text arrives", _ProofSame($g_aDialogDefault[1], "Ada"), 0, 0, True, 0)
    _ProofCheck("the callback text is the result", _WebView2_GetElementText($aWebView2, "#prompt-out"), _
            @error, @extended, "Grace", 0)

    _ProofCheck("an alert click returns", _WebView2_ClickElement($aWebView2, "#alert"), @error, @extended, True, 0)
    _ProofCheck("the alert is the third dialog", _ProofSame($g_iDialogCount, 3), 0, 0, True, 0)
    _ProofCheck("the kind is alert", _ProofSame($g_aDialogKind[2], "alert"), 0, 0, True, 0)
    _ProofCheck("the script after alert ran", _WebView2_GetElementText($aWebView2, "#alert-out"), _
            @error, @extended, "after alert", 0)
    _ProofPolicy("a function", "prompt " & _WebView2_GetElementText($aWebView2, "#prompt-out") & _
            ", alert " & _WebView2_GetElementText($aWebView2, "#alert-out"))

    ; A callback that returns nothing dismisses
    _ProofCheck("a callback without a return value is accepted", _
            _WebView2_SetScriptDialogCallback($aWebView2, "_ScriptDialogNoAnswer"), @error, @extended, True, 0)
    _ProofCheck("a confirm click returns", _WebView2_ClickElement($aWebView2, "#order"), @error, @extended, True, 0)
    _ProofCheck("a callback without a return value dismisses", _
            _WebView2_GetElementText($aWebView2, "#confirm-out"), @error, @extended, "false", 0)
    _ProofPolicy("a function without a return value", _
            "confirm " & _WebView2_GetElementText($aWebView2, "#confirm-out"))
EndFunc   ; ==> _ProofCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofHostileMessage
; Description ...: Quotes, a backslash, a line feed and U+2028 travel to the callback unchanged
; ===============================================================================================================================
Func _ProofHostileMessage($aWebView2)
    _ProofSection("the message reaches the callback unchanged")

    Local $sHostile = 'a"b\c' & Chr(10) & ChrW(0x2028) & "z"
    _ProofCheck("the callback policy is accepted", _WebView2_SetScriptDialogCallback($aWebView2, "_ScriptDialogForProof"), _
            @error, @extended, True, 0)

    $g_iDialogCount = 0
    Local $sScript = "askHostile(" & _WebView2_JsonQuote($sHostile) & ")"
    _ProofCheck("a script that opens confirm returns", _WebView2_ExecuteScript($aWebView2, $sScript), _
            @error, @extended, "null", 0)
    _ProofCheck("one dialog, one callback", _ProofSame($g_iDialogCount, 1), 0, 0, True, 0)
    _ProofCheck("the hostile message arrives unchanged", _ProofSame($g_aDialogMessage[0], $sHostile), 0, 0, True, 0)
    _ProofCheck("a dismissal reaches the page", _WebView2_GetElementText($aWebView2, "#hostile-out"), _
            @error, @extended, "false", 0)
    _ProofPolicy("a function, hostile message", _
            "confirm " & _WebView2_GetElementText($aWebView2, "#hostile-out"))
EndFunc   ; ==> _ProofHostileMessage

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofDuringWait
; Description ...: A dialog that opens while the DOM wait pumps messages is answered, not waited out
; ===============================================================================================================================
Func _ProofDuringWait($aWebView2)
    _ProofSection("a dialog during a wait is answered")

    _ProofCheck("the dismiss policy is accepted", _WebView2_SetScriptDialogCallback($aWebView2), @error, @extended, True, 0)
    _WebView2_ExecuteScript($aWebView2, "startTimedDialog()")
    If @error Then
        _ProofFact("the page starts its timed dialog", False)
        Return
    EndIf
    _ProofFact("the page starts its timed dialog", True)

    Local $hTimer = TimerInit()
    Local $bFound = _WebView2_WaitForElement($aWebView2, "#never", 1500)
    Local $iError = @error, $iExtended = @extended
    Local $iMs = TimerDiff($hTimer)
    _ProofCheck("the wait ends with its timeout", $bFound, $iError, $iExtended, False, 3, 0)
    _ProofMeasure("the wait used its budget", $iMs >= 1400 And $iMs < 4000, $iMs)
    _ProofCheck("the dialog was dismissed, the page ran on", _WebView2_GetElementText($aWebView2, "#timed-out"), _
            @error, @extended, "false", 0)
    _ProofPolicy("no callback, during a wait", _
            "confirm " & _WebView2_GetElementText($aWebView2, "#timed-out"))
EndFunc   ; ==> _ProofDuringWait

; ===============================================================================================================================
; The rows of the picture: what the page read under each policy, in the order the
; checks set them.
; ===============================================================================================================================
Func _ProofPolicy($sLabel, $sValue)
    If $g_iPolicyRows >= UBound($g_aPolicyLabel) Then Return
    $g_aPolicyLabel[$g_iPolicyRows] = $sLabel
    $g_aPolicyValue[$g_iPolicyRows] = $sValue
    $g_iPolicyRows += 1
EndFunc   ; ==> _ProofPolicy

; policyRows() of the page takes pairs of label and value
Func _ProofShowPolicies($aWebView2)
    Local $sRows = "", $i
    For $i = 0 To $g_iPolicyRows - 1
        If $i > 0 Then $sRows &= ","
        $sRows &= "[" & _WebView2_JsonQuote($g_aPolicyLabel[$i]) & "," & _WebView2_JsonQuote($g_aPolicyValue[$i]) & "]"
    Next
    _WebView2_ExecuteScript($aWebView2, "policyRows([" & $sRows & "])")
EndFunc   ; ==> _ProofShowPolicies

; ===============================================================================================================================
; The callback the checks register. It records every dialog and decides by message:
; "Place order?" and "Saved" are accepted, "Your name?" returns "Grace", the rest is
; dismissed. Recording into globals keeps the callback trivial - it never calls WebView2.
; ===============================================================================================================================
Func _ScriptDialogForProof($sKind, $sMessage, $sUri, $sDefaultText)
    If $g_iDialogCount < UBound($g_aDialogKind) Then
        $g_aDialogKind[$g_iDialogCount] = $sKind
        $g_aDialogMessage[$g_iDialogCount] = $sMessage
        $g_aDialogUri[$g_iDialogCount] = $sUri
        $g_aDialogDefault[$g_iDialogCount] = $sDefaultText
    EndIf
    $g_iDialogCount += 1

    Switch $sMessage
        Case "Place order?", "Saved"
            Return True
        Case "Your name?"
            Return "Grace"
    EndSwitch
    Return False
EndFunc   ; ==> _ScriptDialogForProof

Func _ScriptDialogNoAnswer($sKind, $sMessage, $sUri, $sDefaultText)
    ; no Return on purpose: a forgotten answer dismisses
EndFunc   ; ==> _ScriptDialogNoAnswer

; ===============================================================================================================================
; End of ScriptDialogs_Proof.au3
; ===============================================================================================================================
