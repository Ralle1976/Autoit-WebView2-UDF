#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: NewWindow_Proof (support file of Example_NewWindow.au3)
; Description ...: The checks behind the /proof switch of the new window example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_NewWindow.au3 loads the demo page and hands the
; WebView2 array and the name of a function that takes one report line to
; _NewWindow_RunProof.
;
; Every check goes through the public function or through a page click; the page itself
; writes what window.open() returned into its readout, so the report shows the value
; the page really saw. No check lets a window open and no check opens the system
; browser: a blocked request is the observable, and the non-web address of the
; browser policy is the one address that may never reach it.
;
; A failure line names the check and the place of a difference, never the text: the
; report must not carry page content.
; ===============================================================================================================================

Global $g_iNewWindowCount = 0
Global $g_aNewWindowUri[16]
Global $g_aNewWindowUser[16]

; What the page read under each policy: one row for the picture, taken where the
; checks read it. The values stand on the page for everyone to see, so the rows may
; carry them where a report line may not.
Global $g_iPolicyRows = 0
Global $g_aPolicyLabel[8]
Global $g_aPolicyValue[8]

; #FUNCTION# ====================================================================================================================
; Name ..........: _NewWindow_RunProof
; Description ...: Runs every check against the loaded demo page and leaves the result on the page
; Syntax ........: _NewWindow_RunProof($aWebView2, $sSink)
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _NewWindow_RunProof($aWebView2, $sSink)
    $g_sProofSink = $sSink
    $g_iProofFailed = 0
    $g_iProofPassed = 0
    $g_iPolicyRows = 0

    _ProofInvalidInput($aWebView2)
    _ProofDeny($aWebView2)
    _ProofCallback($aWebView2)
    _ProofBrowserPolicy($aWebView2)
    _ProofDuringWait($aWebView2)

    ; Both go to the page for the picture
    _ProofShowPolicies($aWebView2)
    Local $sDetail = "WebView2 " & _WebView2_GetVersion($aWebView2) & " - " & (@AutoItX64 ? "x64" : "x86")
    _WebView2_ExecuteScript($aWebView2, "markNewWindows(" & $g_iProofPassed & "," & $g_iProofFailed & "," & _
            _WebView2_JsonQuote($sDetail) & ")")
    Return $g_iProofFailed
EndFunc   ; ==> _NewWindow_RunProof

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofInvalidInput
; Description ...: Broken input is refused before the instance is touched
; ===============================================================================================================================
Func _ProofInvalidInput($aWebView2)
    _ProofSection("invalid input changes nothing")

    _ProofCheck("no WebView2 gives 1/1", _WebView2_SetNewWindowPolicy(0), @error, @extended, False, 1, 1)
    _ProofCheck("a short array gives 1/1", _WebView2_SetNewWindowPolicy(_TwoValues()), @error, @extended, _
            False, 1, 1)
    _ProofCheck("a number as policy gives 1/2", _WebView2_SetNewWindowPolicy($aWebView2, 5), _
            @error, @extended, False, 1, 2)
    _ProofCheck("an undefined function gives 1/2", _WebView2_SetNewWindowPolicy($aWebView2, "NoSuchNewWindowFunc"), _
            @error, @extended, False, 1, 2)
    _ProofCheck("a name with code gives 1/2", _WebView2_SetNewWindowPolicy($aWebView2, "MsgBox(0)"), _
            @error, @extended, False, 1, 2)
EndFunc   ; ==> _ProofInvalidInput

Func _TwoValues()
    Local $a[2] = [1, 2]
    Return $a
EndFunc   ; ==> _TwoValues

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofDeny
; Description ...: The default policy blocks: window.open returns null, twice in a row
; ===============================================================================================================================
Func _ProofDeny($aWebView2)
    _ProofSection("the default policy blocks")

    _ProofCheck("the default call is accepted", _WebView2_SetNewWindowPolicy($aWebView2), @error, @extended, True, 0)

    Local $hTimer = TimerInit()
    Local $bClick = _WebView2_ClickElement($aWebView2, "#open")
    Local $iError = @error, $iExtended = @extended
    Local $iMs = TimerDiff($hTimer)
    _ProofCheck("a click that asks for a window returns", $bClick, $iError, $iExtended, True, 0)
    _ProofMeasure("the click did not wait for a human", $iMs < 3000, $iMs)
    _ProofCheck("window.open read null", _WebView2_GetElementText($aWebView2, "#open-out"), _
            @error, @extended, "null", 0)

    Local $bAgain = _WebView2_ClickElement($aWebView2, "#open")
    _ProofCheck("a second click returns", $bAgain, @error, @extended, True, 0)
    _ProofCheck("the second window.open read null too", _WebView2_GetElementText($aWebView2, "#open-out"), _
            @error, @extended, "null", 0)

    _ProofPolicy("block every window", "window.open " & _WebView2_GetElementText($aWebView2, "#open-out"))
EndFunc   ; ==> _ProofDeny

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofCallback
; Description ...: A function decides per request, sees the address and the user flag
; ===============================================================================================================================
Func _ProofCallback($aWebView2)
    _ProofSection("a function decides per request")

    _ProofCheck("the callback policy is accepted", _WebView2_SetNewWindowPolicy($aWebView2, "_NewWindowForProof"), _
            @error, @extended, True, 0)
    ; A second call must not register a second event: one request, one callback
    _ProofCheck("a second call is accepted", _WebView2_SetNewWindowPolicy($aWebView2, "_NewWindowForProof"), _
            @error, @extended, True, 0)

    $g_iNewWindowCount = 0
    _ProofCheck("a click that asks for a window returns", _WebView2_ClickElement($aWebView2, "#open"), _
            @error, @extended, True, 0)
    _ProofCheck("one request, one callback", _ProofSame($g_iNewWindowCount, 1), 0, 0, True, 0)
    _ProofCheck("the address is the one the page asked for", _
            _ProofSame($g_aNewWindowUri[0], "https://example.org/new-window-demo"), 0, 0, True, 0)
    ; Measured, not assumed: the click helper dispatches an untrusted click
    ; (isTrusted = false), but the runtime still reports it as user initiated
    _ProofCheck("a scripted click reports a user gesture", _ProofSame($g_aNewWindowUser[0], True), 0, 0, True, 0)
    _ProofCheck("the callback blocked, window.open read null", _WebView2_GetElementText($aWebView2, "#open-out"), _
            @error, @extended, "null", 0)

    _ProofCheck("a second click returns", _WebView2_ClickElement($aWebView2, "#open"), @error, @extended, True, 0)
    _ProofCheck("one more request, one more callback", _ProofSame($g_iNewWindowCount, 2), 0, 0, True, 0)

    _ProofPolicy("a function", "window.open " & _WebView2_GetElementText($aWebView2, "#open-out"))
EndFunc   ; ==> _ProofCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofBrowserPolicy
; Description ...: The browser policy takes only a web address; anything else is just blocked
; ===============================================================================================================================
Func _ProofBrowserPolicy($aWebView2)
    _ProofSection("the browser policy takes only web addresses")

    _ProofCheck("the browser policy is accepted", _WebView2_SetNewWindowPolicy($aWebView2, "browser"), _
            @error, @extended, True, 0)

    _ProofCheck("a click that asks for a non-web address returns", _WebView2_ClickElement($aWebView2, "#scheme"), _
            @error, @extended, True, 0)
    _ProofCheck("about:blank read null", _WebView2_GetElementText($aWebView2, "#open-out"), _
            @error, @extended, "null", 0)
    _ProofInfo("the system browser was not asked on purpose: the address is not a web address")

    _ProofPolicy("a web address goes to the browser", "about:blank " & _WebView2_GetElementText($aWebView2, "#open-out"))
EndFunc   ; ==> _ProofBrowserPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofDuringWait
; Description ...: A window request while the DOM wait pumps messages is blocked, not waited out
; ===============================================================================================================================
Func _ProofDuringWait($aWebView2)
    _ProofSection("a window request during a wait is blocked")

    _ProofCheck("the block policy is accepted", _WebView2_SetNewWindowPolicy($aWebView2), @error, @extended, True, 0)
    _WebView2_ExecuteScript($aWebView2, "startTimedWindow()")
    If @error Then
        _ProofFact("the page starts its timed window request", False)
        Return
    EndIf
    _ProofFact("the page starts its timed window request", True)

    Local $hTimer = TimerInit()
    Local $bFound = _WebView2_WaitForElement($aWebView2, "#never", 1500)
    Local $iError = @error, $iExtended = @extended
    Local $iMs = TimerDiff($hTimer)
    _ProofCheck("the wait ends with its timeout", $bFound, $iError, $iExtended, False, 3, 0)
    _ProofMeasure("the wait used its budget", $iMs >= 1400 And $iMs < 4000, $iMs)
    _ProofCheck("the window was blocked, the page ran on", _WebView2_GetElementText($aWebView2, "#late-out"), _
            @error, @extended, "null", 0)
    _ProofPolicy("block, during a wait", _
            "window.open " & _WebView2_GetElementText($aWebView2, "#late-out"))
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
; The callback the checks register. It records every request and blocks. Recording
; into globals keeps the callback trivial - it never calls WebView2 and never opens
; a browser, so no check has a window or a browser to close behind it.
; ===============================================================================================================================
Func _NewWindowForProof($sUri, $bUserInitiated)
    If $g_iNewWindowCount < UBound($g_aNewWindowUri) Then
        $g_aNewWindowUri[$g_iNewWindowCount] = $sUri
        $g_aNewWindowUser[$g_iNewWindowCount] = $bUserInitiated
    EndIf
    $g_iNewWindowCount += 1
    Return False
EndFunc   ; ==> _NewWindowForProof

; ===============================================================================================================================
; End of NewWindow_Proof.au3
; ===============================================================================================================================
