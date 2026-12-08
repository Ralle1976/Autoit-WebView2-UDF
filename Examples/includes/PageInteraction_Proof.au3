#include-once
#include <WindowsConstants.au3>
#include <WinAPI.au3>
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_Page.au3"
#include "PageInteraction_ProofKit.au3"
#include "PageInteraction_ProofEdges.au3"

; #INDEX# =======================================================================================================================
; Title .........: PageInteraction_Proof (support file of Example_PageInteraction.au3)
; Description ...: The checks behind the /proof switch, part 1: reading and writing
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_PageInteraction.au3 loads the demo page and hands the
; WebView2 array, the window handle and the name of a function that takes one report
; line to _PageInteraction_RunProof.
;
; Three files share the work: this one reads and writes, PageInteraction_ProofEdges.au3
; measures refusals, late answers and a busy page, PageInteraction_ProofKit.au3 counts
; and compares.
;
; Every check talks to the page through the eight page interaction functions. A few
; states can only be produced by the page itself - an element that appears after a
; delay, a throwing getter - so those are prepared with a short script string.
; ===============================================================================================================================

Global $g_iProofTicks = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _PageInteraction_RunProof
; Description ...: Runs every check against the loaded demo page and shows the result on the page
; Syntax ........: _PageInteraction_RunProof($aWebView2, $hGui, $sSink)
; Parameters ....: $aWebView2 - Array returned by _WebView2_Create
;                  $hGui      - Window that hosts the control; one check counts its messages
;                  $sSink     - Name of a function that takes one report line
; Return values .: The number of failed checks
; Remarks .......: Takes about 25 seconds. The page is left filled by the three lines
;                  with the counts of the checks in its readout.
; ===============================================================================================================================
Func _PageInteraction_RunProof($aWebView2, $hGui, $sSink)
    $g_sProofSink = $sSink
    $g_iProofFailed = 0
    $g_iProofPassed = 0
    Local $sNote = "The Analytical Engine has no pretensions to originate anything."

    ; The calls are passed inline so that @error and @extended are read right after them
    _ProofCheck("self-check: arguments are read left to right", _ProofSetError(), @error, @extended, 0, 5, 7)
    _ProofCheck("self-check: equal strings compare equal", _ProofSame("a" & Chr(10) & "b", "a" & Chr(10) & "b"), 0, 0, True, 0)
    _ProofCheck("self-check: a different string is seen", _ProofSame("ab", "ac"), 0, 0, False, 0)
    _ProofCheck("self-check: an empty string is not False", _ProofSame("", False), 0, 0, False, 0)

    _ProofReadingAndWriting($aWebView2, $hGui, $sNote)
    _ProofText($aWebView2)
    _ProofRefusalsAndTiming($aWebView2)

    ; --- the result goes to the page -------------------------------------------
    _WebView2_ExecuteScript($aWebView2, "resetLog()")
    _WebView2_SetElementValue($aWebView2, "#name", "Ada Lovelace")
    _WebView2_SetElementValue($aWebView2, "#notes", $sNote)
    _WebView2_ClickElement($aWebView2, "#send")
    _WebView2_ExecuteScript($aWebView2, "markResult(" & $g_iProofPassed & "," & $g_iProofFailed & "," & _
            _WebView2_JsonQuote(_WebView2_GetVersion($aWebView2)) & ")")
    Return $g_iProofFailed
EndFunc   ; ==> _PageInteraction_RunProof

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofReadingAndWriting
; Description ...: Checks what a script does with a page in daily use
; Remarks .......: Quotes, a backslash, markup, a line break, a non-ASCII character
;                  and the names of the placeholders travel as values.
; ===============================================================================================================================
Func _ProofReadingAndWriting($aWebView2, $hGui, $sNote)
    Local $hTimer, $iMs, $sHostile, $sNoBreak, $sLfOnly, $sNul

    ; --- three lines -----------------------------------------------------------
    _ProofSection("three lines fill the form")
    _WebView2_ExecuteScript($aWebView2, "resetLog()")
    _WebView2_SetElementValue($aWebView2, "#name", "Ada Lovelace")
    _WebView2_SetElementValue($aWebView2, "#notes", $sNote)
    _WebView2_ClickElement($aWebView2, "#send")
    _ProofCheck("the click handler read the value set before it", _WebView2_GetElementText($aWebView2, "#status"), @error, @extended, _
            "sent for Ada Lovelace", 0)
    _ProofCheck("readout: the name the page shows", _WebView2_GetElementText($aWebView2, "#r-name"), @error, @extended, "Ada Lovelace", 0)
    _ProofCheck("readout: the length the page counts", _WebView2_GetElementText($aWebView2, "#r-notes"), @error, @extended, _
            StringLen($sNote) & " characters", 0)
    _ProofCheck("readout: the events the page received", _WebView2_GetElementText($aWebView2, "#r-events"), @error, @extended, _
            "input name, change name, input notes, change notes, click send", 0)
    _ProofCheck("readout: no direct write reached the tracker on the page", _WebView2_GetElementText($aWebView2, "#r-direct"), @error, @extended, _
            "none", 0)

    ; --- wait for an element ---------------------------------------------------
    _ProofSection("wait for an element")
    _WebView2_ExecuteScript($aWebView2, "arm('latefield', 700)")
    _ProofCheck("not there yet: False and no error", _WebView2_ElementExists($aWebView2, "#latefield"), @error, @extended, False, 0)
    $hTimer = TimerInit()
    _ProofCheck("a wait that times out: error 3", _WebView2_WaitForElement($aWebView2, "#never", 300), @error, @extended, False, 3)
    $iMs = TimerDiff($hTimer)
    _ProofMeasure("the wait took its budget of 300 ms", $iMs > 280 And $iMs < 2500, $iMs)
    _ProofCheck("the wait finds the element that appears late: True", _WebView2_WaitForElement($aWebView2, "#latefield", 5000), _
            @error, @extended, True, 0)
    _ProofCheck("budget 0 on an element that is there: True", _WebView2_WaitForElement($aWebView2, "#latefield", 0), @error, @extended, True, 0)
    $hTimer = TimerInit()
    _ProofCheck("budget 0 on an element that is missing: error 3", _WebView2_WaitForElement($aWebView2, "#never", 0), @error, @extended, False, 3)
    $iMs = TimerDiff($hTimer)
    _ProofMeasure("budget 0 asks once", $iMs < 400, $iMs)
    $hTimer = TimerInit()
    _ProofCheck("a rejected selector in a wait: error 2/1", _WebView2_WaitForElement($aWebView2, "#", 30000), @error, @extended, False, 2, 1)
    $iMs = TimerDiff($hTimer)
    _ProofMeasure("a rejected selector ends a long wait at once", $iMs < 1000, $iMs)

    ; --- the window stays alive while a wait blocks -----------------------------
    _ProofSection("window messages during a wait")
    $g_iProofTicks = 0
    GUIRegisterMsg($WM_TIMER, "_ProofCountTicks")
    _WinAPI_SetTimer($hGui, 1, 100, 0)
    _WebView2_ExecuteScript($aWebView2, "arm('tickfield', 1200)")
    _ProofCheck("the wait finds the element after a 1.2 s delay: True", _WebView2_WaitForElement($aWebView2, "#tickfield", 5000), _
            @error, @extended, True, 0)
    _WinAPI_KillTimer($hGui, 1)
    GUIRegisterMsg($WM_TIMER, "")
    _ProofFact("window messages were dispatched during the wait", $g_iProofTicks >= 5, $g_iProofTicks & " timer messages")

    ; --- hostile values --------------------------------------------------------
    $sHostile = 'q"uo\te' & @CRLF & '</script><script>x</script>' & ChrW(0xE9) & '__SELECTOR__ __ARG__ {t:"1"}'
    $sNoBreak = StringRegExpReplace($sHostile, '[\r\n]', "")
    _ProofCheck("set an input with a line break: error 5/8", _WebView2_SetElementValue($aWebView2, "#name", $sHostile), @error, @extended, _
            False, 5, 8)
    _ProofCheck("the input holds the text without the line break", _WebView2_GetElementValue($aWebView2, "#name"), @error, @extended, _
            $sNoBreak, 0)
    _ProofCheck("set the input again without the break: True", _WebView2_SetElementValue($aWebView2, "#name", $sNoBreak), @error, @extended, _
            True, 0)
    _ProofCheck("the input keeps the value character for character", _WebView2_GetElementValue($aWebView2, "#name"), @error, @extended, _
            $sNoBreak, 0)
    _ProofCheck("set a textarea with CRLF: error 5/8", _WebView2_SetElementValue($aWebView2, "#notes", $sHostile), @error, @extended, _
            False, 5, 8)
    _ProofCheck("the textarea turned CRLF into LF", _WebView2_GetElementValue($aWebView2, "#notes"), @error, @extended, _
            StringRegExpReplace($sHostile, '\r\n', @LF), 0)
    $sLfOnly = StringRegExpReplace($sHostile, '\r', "")
    _ProofCheck("set the textarea with LF only: True", _WebView2_SetElementValue($aWebView2, "#notes", $sLfOnly), @error, @extended, True, 0)
    _ProofCheck("the textarea keeps the value character for character", _WebView2_GetElementValue($aWebView2, "#notes"), @error, @extended, _
            $sLfOnly, 0)
    $sNul = "a" & Chr(0) & "b"
    _ProofCheck("set a value with NUL: True", _WebView2_SetElementValue($aWebView2, "#notes", $sNul), @error, @extended, True, 0)
    _ProofCheck("NUL comes back", _WebView2_GetElementValue($aWebView2, "#notes"), @error, @extended, $sNul, 0)
    _WebView2_ExecuteScript($aWebView2, 'document.getElementById("name").setAttribute("data-note",' & _WebView2_JsonQuote($sHostile) & ')')
    _ProofCheck("an attribute keeps the value with CRLF character for character", _
            _WebView2_GetElementAttribute($aWebView2, "#name", "data-note"), @error, @extended, $sHostile, 0)
    _WebView2_ExecuteScript($aWebView2, 'document.getElementById("name").setAttribute("data-nul",' & _WebView2_JsonQuote($sNul) & ')')
    _ProofCheck("an attribute keeps a NUL", _WebView2_GetElementAttribute($aWebView2, "#name", "data-nul"), @error, @extended, $sNul, 0)
    _ProofCheck("set empty clears: True", _WebView2_SetElementValue($aWebView2, "#notes", ""), @error, @extended, True, 0)
    _ProofCheck("the cleared textarea is empty", _WebView2_GetElementValue($aWebView2, "#notes"), @error, @extended, "", 0)
    _ProofCheck("the value of a paragraph: error 5/1", _WebView2_GetElementValue($aWebView2, "#status"), @error, @extended, "", 5, 1)
    _ProofCheck("set an output element: True", _WebView2_SetElementValue($aWebView2, "#out", "done"), @error, @extended, True, 0)
    _ProofCheck("the output element reads its value", _WebView2_GetElementValue($aWebView2, "#out"), @error, @extended, "done", 0)
    _ProofCheck("the output element shows its value as text", _WebView2_GetElementText($aWebView2, "#out"), @error, @extended, "done", 0)

    ; --- select, checkbox, file, number, range, disabled ------------------------
    _ProofSection("what a control accepts")
    _ProofCheck("select b: True", _WebView2_SetElementValue($aWebView2, "#choice", "b"), @error, @extended, True, 0)
    _ProofCheck("select reads b", _WebView2_GetElementValue($aWebView2, "#choice"), @error, @extended, "b", 0)
    _ProofCheck("select without that option: error 5/7", _WebView2_SetElementValue($aWebView2, "#choice", "zz"), @error, @extended, False, 5, 7)
    _ProofCheck("select unchanged after the refusal", _WebView2_GetElementValue($aWebView2, "#choice"), @error, @extended, "b", 0)
    _ProofCheck("set a checkbox: error 5/6", _WebView2_SetElementValue($aWebView2, "#ok", "x"), @error, @extended, False, 5, 6)
    _ProofCheck("click checkbox: True", _WebView2_ClickElement($aWebView2, "#ok"), @error, @extended, True, 0)
    _ProofCheck("property checked: true", _WebView2_GetElementProperty($aWebView2, "#ok", "checked"), @error, @extended, "true", 0)
    _ProofCheck("set a file input: error 5/5", _WebView2_SetElementValue($aWebView2, "#file", "x"), @error, @extended, False, 5, 5)
    _ProofCheck("click a disabled button: error 5/4", _WebView2_ClickElement($aWebView2, "#locked"), @error, @extended, False, 5, 4)
    _ProofCheck("set a disabled button: error 5/4", _WebView2_SetElementValue($aWebView2, "#locked", "x"), @error, @extended, False, 5, 4)
    _ProofCheck("property disabled: true", _WebView2_GetElementProperty($aWebView2, "#locked", "disabled"), @error, @extended, "true", 0)
    _ProofCheck("set a number input with text: error 5/8", _WebView2_SetElementValue($aWebView2, "#num", "abc"), @error, @extended, False, 5, 8)
    _ProofCheck("set a number input with 12: True", _WebView2_SetElementValue($aWebView2, "#num", "12"), @error, @extended, True, 0)
    _ProofCheck("number input reads 12", _WebView2_GetElementValue($aWebView2, "#num"), @error, @extended, "12", 0)
    _ProofCheck("set a range input with 3.5: error 5/8", _WebView2_SetElementValue($aWebView2, "#rng", "3.5"), @error, @extended, False, 5, 8)
    _ProofCheck("set a range input with 4: True", _WebView2_SetElementValue($aWebView2, "#rng", "4"), @error, @extended, True, 0)

    ; --- click, text, attribute, property --------------------------------------
    _ProofSection("click, text, attribute, property")
    _ProofCheck("click the send button: True", _WebView2_ClickElement($aWebView2, "#send"), @error, @extended, True, 0)
    _ProofCheck("the click handler ran with the value set before", _WebView2_GetElementText($aWebView2, "#status"), @error, @extended, _
            "sent for " & $sNoBreak, 0)
    _ProofCheck("a click sent this way is untrusted (isTrusted false)", _
            _WebView2_GetElementAttribute($aWebView2, "#send", "data-trusted"), @error, @extended, "false", 0)
    _ProofCheck("the value attribute stays unset after filling: error 5/1", _
            _WebView2_GetElementAttribute($aWebView2, "#name", "value"), @error, @extended, "", 5, 1)
    _ProofCheck("the range input reads its live value 4", _WebView2_GetElementValue($aWebView2, "#rng"), @error, @extended, "4", 0)
    _ProofCheck("the value attribute of the range input is still the markup: 3", _
            _WebView2_GetElementAttribute($aWebView2, "#rng", "value"), @error, @extended, "3", 0)
    _ProofCheck("attribute not set: error 5/1", _WebView2_GetElementAttribute($aWebView2, "#name", "data-none"), @error, @extended, "", 5, 1)
    _ProofCheck("attribute id: send", _WebView2_GetElementAttribute($aWebView2, "#send", "id"), @error, @extended, "send", 0)
    _ProofCheck("property not there: error 5/1", _WebView2_GetElementProperty($aWebView2, "#send", "nope"), @error, @extended, "", 5, 1)
    _ProofCheck("property selectedIndex: 2", _WebView2_GetElementProperty($aWebView2, "#choice", "selectedIndex"), @error, @extended, "2", 0)
    _ProofCheck("the raw ICoreWebView2 pointer works instead of the array", _
            _WebView2_GetElementAttribute($aWebView2[2], "#send", "id"), @error, @extended, "send", 0)

    ; --- a tracker on the page -------------------------------------------------
    _ProofSection("tracker on the page")
    _WebView2_ExecuteScript($aWebView2, "resetLog()")
    _ProofCheck("set the tracked field: True", _WebView2_SetElementValue($aWebView2, "#name", "hello"), @error, @extended, True, 0)
    _ProofCheck("the tracked field reads hello", _WebView2_GetElementValue($aWebView2, "#name"), @error, @extended, "hello", 0)
    _ProofCheck("the tracker did not notice an assignment", _WebView2_GetElementText($aWebView2, "#r-direct"), @error, @extended, "none", 0)
    _ProofCheck("the page received input and change", _WebView2_GetElementText($aWebView2, "#r-events"), @error, @extended, _
            "input name, change name", 0)
    ; For comparison: what a script that assigns the value directly does to the same page
    _WebView2_ExecuteScript($aWebView2, 'document.getElementById("name").value="raw"')
    _ProofCheck("for comparison: the tracker notices a direct assignment", _WebView2_GetElementText($aWebView2, "#r-direct"), @error, @extended, _
            "value = raw", 0)
    _ProofCheck("for comparison: a direct assignment sends no event", _WebView2_GetElementText($aWebView2, "#r-events"), @error, @extended, _
            "input name, change name", 0)
    _WebView2_ExecuteScript($aWebView2, "resetLog()")
    _ProofCheck("set number 42: True", _WebView2_SetElementValue($aWebView2, "#name", 42), @error, @extended, True, 0)
    _ProofCheck("number reads as text 42", _WebView2_GetElementValue($aWebView2, "#name"), @error, @extended, "42", 0)
    _ProofCheck("set float 4.5: True", _WebView2_SetElementValue($aWebView2, "#name", 4.5), @error, @extended, True, 0)
    _ProofCheck("float reads as AutoIt writes it", _WebView2_GetElementValue($aWebView2, "#name"), @error, @extended, "4.5", 0)
    _ProofCheck("value True is not text or a number: error 1/5", _WebView2_SetElementValue($aWebView2, "#name", True), @error, @extended, _
            False, 1, 5)
    _ProofCheck("set number 42 again: True", _WebView2_SetElementValue($aWebView2, "#name", 42), @error, @extended, True, 0)
EndFunc   ; ==> _ProofReadingAndWriting

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofText
; Description ...: Checks how text is read: as displayed, and as written where nothing is displayed
; Remarks .......: The browser gives an empty innerText for everything inside a closed
;                  details element. The labels of the collapsed section are read all the
;                  same, and as displayed once the section is open.
; ===============================================================================================================================
Func _ProofText($aWebView2)
    _ProofSection("text as displayed and as written")
    _ProofCheck("a label inside a collapsed section is read", _WebView2_GetElementText($aWebView2, "#collapsed"), @error, @extended, _
            "checkbox", 0)
    _ProofCheck("a hidden element is read as written", _WebView2_GetElementText($aWebView2, "#notehidden"), @error, @extended, _
            " This part is hidden.", 0)
    _ProofCheck("a displayed element leaves its hidden part out", _WebView2_GetElementText($aWebView2, "#note"), @error, @extended, _
            _PageInteraction_NoteText(), 0)
    _WebView2_ExecuteScript($aWebView2, 'document.querySelector("details").open = true')
    _ProofCheck("the label reads the same in the open section", _WebView2_GetElementText($aWebView2, "#collapsed"), @error, @extended, _
            "checkbox", 0)
    _ProofCheck("the output element displays its value as text", _WebView2_GetElementText($aWebView2, "#out"), @error, @extended, _
            "done", 0)
    _WebView2_ExecuteScript($aWebView2, 'document.querySelector("details").open = false')
    _ProofCheck("the output element is read again in the collapsed section", _
            _WebView2_GetElementText($aWebView2, "#out"), @error, @extended, "done", 0)
EndFunc   ; ==> _ProofText

Func _ProofCountTicks($hWnd, $iMsg, $wParam, $lParam)
    $g_iProofTicks += 1
    Return 0
EndFunc   ; ==> _ProofCountTicks

; ===============================================================================================================================
; End of PageInteraction_Proof.au3
; ===============================================================================================================================
