#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: PageInteraction_ProofEdges (support file of Example_PageInteraction.au3)
; Description ...: The checks behind the /proof switch, part 2: refusals, late answers, a busy page
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. _PageInteraction_RunProof in PageInteraction_Proof.au3 calls
; _ProofRefusalsAndTiming once the reading and writing checks are through. The report
; kit lives in PageInteraction_ProofKit.au3.
;
; Every check talks to the page through the eight page interaction functions. A few
; states can only be produced by the page itself - a throwing getter, text with a
; lone surrogate, a page that is busy - so those are prepared with a short script
; string.
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofRefusalsAndTiming
; Description ...: Checks what the page refuses, what arrives complete, what broken input does and what time does
; Syntax ........: _ProofRefusalsAndTiming($aWebView2)
; Parameters ....: $aWebView2 - Array returned by _WebView2_Create
; Return values .: None; every check is reported through the sink
; Remarks .......: Takes about 20 seconds. The raw calls with a 200 ms timeout leave
;                  scripts running that answer late; that is what the checks after
;                  them measure.
; ===============================================================================================================================
Func _ProofRefusalsAndTiming($aWebView2)
    Local $hTimer, $iMs, $bFound, $iError, $iExtended, $sText, $sResult, $i

    ; --- what the page refuses -------------------------------------------------
    _ProofSection("what the page refuses")
    _ProofCheck("no such element: error 4/0", _WebView2_GetElementValue($aWebView2, "#nope"), @error, @extended, "", 4, 0)
    _ProofCheck("exists on no such element: False and no error", _WebView2_ElementExists($aWebView2, "#nope"), @error, @extended, False, 0)
    $hTimer = TimerInit()
    _ProofCheck("rejected selector: error 2/1", _WebView2_GetElementValue($aWebView2, "#"), @error, @extended, "", 2, 1)
    $iMs = TimerDiff($hTimer)
    _ProofMeasure("a rejected selector fails fast", $iMs < 1000, $iMs)
    _ProofCheck("accepted selector without a match: error 4/0", _WebView2_GetElementValue($aWebView2, "[unclosed"), @error, @extended, "", 4, 0)
    _ProofCheck("throwing getter: error 2/4", _WebView2_GetElementProperty($aWebView2, "#boom", "boom"), @error, @extended, "", 2, 4)

    ; --- text with surrogates, long text ---------------------------------------
    _ProofSection("surrogates and length")
    ; The trailing void 0 keeps the lone surrogate out of the raw result: such a result never arrives
    _WebView2_ExecuteScript($aWebView2, 'document.getElementById("lone").textContent="a\ud800b";void 0;')
    _ProofCheck("lone surrogate in page text comes back as U+FFFD", _WebView2_GetElementText($aWebView2, "#lone"), @error, @extended, _
            "a" & ChrW(0xFFFD) & "b", 0)
    _ProofCheck("surrogate pair in page text stays", _WebView2_GetElementText($aWebView2, "#pair"), @error, @extended, _
            "a" & ChrW(0xD83D) & ChrW(0xDE00) & "b", 0)
    _WebView2_ExecuteScript($aWebView2, 'document.getElementById("long").textContent="ab".repeat(35000);')
    $sText = _WebView2_GetElementText($aWebView2, "#long")
    $iError = @error
    _ProofFact("a 70000 character text arrives complete", $iError = 0 And StringLen($sText) = 70000, _
            "error " & $iError & ", length " & StringLen($sText))
    $sResult = _WebView2_ExecuteScript($aWebView2, '"x".repeat(100000)', 30000)
    _ProofFact("a raw 100000 character result arrives complete", StringLen($sResult) = 100002, "length " & StringLen($sResult))
    _ProofCheck("set a value with a lone surrogate: True", _WebView2_SetElementValue($aWebView2, "#notes", "a" & ChrW(0xD800) & "b"), _
            @error, @extended, True, 0)
    _ProofCheck("lone surrogate in a value comes back as U+FFFD", _WebView2_GetElementValue($aWebView2, "#notes"), @error, @extended, _
            "a" & ChrW(0xFFFD) & "b", 0)

    ; --- invalid input ---------------------------------------------------------
    _ProofSection("invalid input")
    _ProofCheck("empty selector: error 1/2", _WebView2_GetElementText($aWebView2, ""), @error, @extended, "", 1, 2)
    _ProofCheck("timeout not a number: error 1/3", _WebView2_WaitForElement($aWebView2, "#name", "abc"), @error, @extended, False, 1, 3)
    _ProofCheck("negative timeout: error 1/3", _WebView2_WaitForElement($aWebView2, "#name", -1), @error, @extended, False, 1, 3)
    _ProofCheck("empty attribute name: error 1/4", _WebView2_GetElementAttribute($aWebView2, "#name", ""), @error, @extended, "", 1, 4)
    _ProofCheck("empty property name: error 1/4", _WebView2_GetElementProperty($aWebView2, "#name", ""), @error, @extended, "", 1, 4)
    _ProofCheck("value Null: error 1/5", _WebView2_SetElementValue($aWebView2, "#name", Null), @error, @extended, False, 1, 5)
    _ProofCheck("no WebView2: error 1/1", _WebView2_GetElementText(0, "#name"), @error, @extended, "", 1, 1)
    _ProofCheck("wait with no WebView2: error 1/1", _WebView2_WaitForElement(0, "#name"), @error, @extended, False, 1, 1)
    _ProofCheck("click with no WebView2: error 1/1", _WebView2_ClickElement(0, "#name"), @error, @extended, False, 1, 1)
    Local $aShort[2] = [1, 2]
    _ProofCheck("array with two elements: error 1/1", _WebView2_GetElementText($aShort, "#name"), @error, @extended, "", 1, 1)
    Local $aWide[3][2]
    _ProofCheck("two-dimensional array: error 1/1", _WebView2_GetElementText($aWide, "#name"), @error, @extended, "", 1, 1)
    _ProofCheck("text instead of a WebView2: error 1/1", _WebView2_GetElementText("x", "#name"), @error, @extended, "", 1, 1)

    ; --- console stays quiet ---------------------------------------------------
    ; The number of console lines between the two marks is read from the console output
    _ProofSection("console stays quiet")
    _ProofInfo("MARK-A: 20 successful calls and one raw call follow, no console line may appear before MARK-B")
    For $i = 1 To 10
        _WebView2_GetElementValue($aWebView2, "#name")
        _WebView2_ElementExists($aWebView2, "#name")
    Next
    _WebView2_ExecuteScript($aWebView2, "'raw'")
    _ProofInfo("MARK-B")

    ; --- a late answer from a script that timed out -----------------------------
    _ProofSection("a late answer from a script that timed out")
    ; The calls after each timeout must return this value, never the late answer
    _ProofCheck("set number 42: True", _WebView2_SetElementValue($aWebView2, "#name", 42), @error, @extended, True, 0)
    $sResult = _WebView2_ExecuteScript($aWebView2, "block(1500);'old'", 200)
    $iError = @error
    _ProofInfo("a raw call that timed out: error " & $iError & ", " & StringLen($sResult) & " characters returned")
    _ProofCheck("after a pause the next call returns its own value", _WebView2_GetElementValue($aWebView2, "#name"), @error, @extended, "42", 0)
    $sResult = _WebView2_ExecuteScript($aWebView2, "'fresh'")
    _ProofFact("a raw call after that returns its own value", $sResult == '"fresh"', "length " & StringLen($sResult))
    _WebView2_ExecuteScript($aWebView2, "block(1500);'old2'", 200)
    _ProofCheck("a call right after the timeout returns its own value", _WebView2_ClickElement($aWebView2, "#send"), @error, @extended, True, 0)
    $sResult = _WebView2_ExecuteScript($aWebView2, "'fresh2'")
    _ProofFact("a raw call after that returns its own value, again", $sResult == '"fresh2"', "length " & StringLen($sResult))
    _WebView2_ExecuteScript($aWebView2, "block(1500);'old3'", 200)
    _ProofCheck("a wait that sees the late answer arrive returns its own value", _
            _WebView2_WaitForElement($aWebView2, "#name", 5000), @error, @extended, True, 0)

    ; --- a busy page: the wait keeps asking while time is left ------------------
    _ProofSection("a busy page")
    _WebView2_ExecuteScript($aWebView2, "block(7000)", 100)
    $hTimer = TimerInit()
    $bFound = _WebView2_WaitForElement($aWebView2, "#name", 20000)
    $iError = @error
    $iExtended = @extended
    $iMs = TimerDiff($hTimer)
    _ProofCheck("busy for 7 s, budget 20 s: True", $bFound, $iError, $iExtended, True, 0)
    _ProofMeasure("found when the page came back", $iMs > 6500 And $iMs < 9500, $iMs)
    _ProofCheck("the page works again", _WebView2_ElementExists($aWebView2, "#name"), @error, @extended, True, 0)
    _WebView2_ExecuteScript($aWebView2, "block(4000)", 100)
    $hTimer = TimerInit()
    $bFound = _WebView2_WaitForElement($aWebView2, "#name", 1500)
    $iError = @error
    $iExtended = @extended
    $iMs = TimerDiff($hTimer)
    _ProofCheck("busy longer than the budget: error 2/2", $bFound, $iError, $iExtended, False, 2, 2)
    _ProofMeasure("2/2 only after the budget ran out", $iMs > 1400 And $iMs < 3500, $iMs)
    _ProofCheck("the page works again after that", _WebView2_ElementExists($aWebView2, "#name"), @error, @extended, True, 0)
EndFunc   ; ==> _ProofRefusalsAndTiming

; ===============================================================================================================================
; End of PageInteraction_ProofEdges.au3
; ===============================================================================================================================
