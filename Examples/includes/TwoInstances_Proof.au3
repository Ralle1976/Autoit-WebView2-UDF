#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"
#include "TwoInstances_Actions.au3"
#include "TwoInstances_Page.au3"
#include "TwoInstances_Live.au3"
#include "TwoInstances_OwnCallbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: TwoInstances_Proof (support file of Example_TwoInstances.au3)
; Description ...: The checks behind the /proof switch of the two-instance example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The example installs its three callbacks on both pages and
; hands the two WebView2 arrays, the parent window and the name of a function that
; takes one report line to _TwoInstances_RunProof.
;
; The callbacks, the completion of a navigation and the message queue belong to the
; instance, and the host has one handler object per event for the whole process: the
; runtime calls that object once per instance it is registered on. So every check
; lets one instance act at a time and counts how often the host was called: once is
; right, twice or three times is the bug this proof guards. The counts are taken
; with the callbacks of the example, then with a callback of its own for each
; instance, then again after every callback was set a second time on both instances.
; Every check goes through a public function or through a page click. The proof
; opens with the path of the "Run one round" button: six steps, six rows of the
; readout, in order.
;
; A failure line names the check and the place of a difference, never the text: the
; report must not carry page content.
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_RunProof
; Description ...: Runs every check against the two loaded pages and collects the rows of the picture
; Syntax ........: _TwoInstances_RunProof($aLeft, $aRight, $sSink, $hParent)
; Parameters ....: $aLeft, $aRight - The two WebView2 arrays, both pages loaded, callbacks installed
;                  $sSink - Name of a function that takes one report line
;                  $hParent - The window; a third instance is created in it, outside the visible area
; Return values .: The number of failed checks
; Remarks .......: Both pages are navigated again. The rows of the picture are collected
;                  with _TwoInstances_Row; the example puts them on the readout.
; ===============================================================================================================================
Func _TwoInstances_RunProof($aLeft, $aRight, $sSink, $hParent)
    $g_sProofSink = $sSink
    $g_iProofFailed = 0
    $g_iProofPassed = 0
    _ProofRound()
    _ProofRefusedInput()
    _ProofStage($aLeft, $aRight, "first pass")
    _ProofSharedCallbacks($aLeft, $aRight)
    _ProofOwnCallbacks($aLeft, $aRight)
    _ProofStage($aLeft, $aRight, "second pass")
    _ProofWaitingMessage($aLeft, $hParent)
    Return $g_iProofFailed
EndFunc   ; ==> _TwoInstances_RunProof

; Broken input is refused before an instance is touched
Func _ProofRefusedInput()
    _ProofSection("refused input changes nothing")
    _ProofCheck("no WebView2 for the message callback gives 1/0", _WebView2_SetMessageCallback(0, "_OnMessage"), _
            @error, @extended, False, 1)
    _ProofCheck("no WebView2 for the navigation callback gives 1/0", _
            _WebView2_SetNavigationCallback(0, "_OnNavigation"), @error, @extended, False, 1)
    _ProofCheck("no WebView2 for the dialog callback gives 1/1", _WebView2_SetScriptDialogCallback(0), _
            @error, @extended, False, 1, 1)
    _ProofCheck("no WebView2 to poll gives 1/0", _WebView2_PollWebMessage(0), @error, @extended, "", 1)
    _ProofCheck("no WebView2 to close gives 1/0", _WebView2_Close(0), @error, @extended, False, 1)
EndFunc   ; ==> _ProofRefusedInput

; One pass: each instance navigates, posts and asks, one at a time, and every count is one
Func _ProofStage($aLeft, $aRight, $sStage)
    _ProofSection($sStage & ": one instance at a time, every event once")
    Local $aNav = _ProofNavigation($aLeft, $aRight, $sStage)
    Local $aMsg = _ProofMessages($aLeft, $aRight, $sStage)
    Local $aDlg = _ProofDialogs($aLeft, $aRight, $sStage)
    If $sStage <> "second pass" Then Return 0

    ; The rows of the picture show the counts of the second pass. The message and
    ; dialog rows are every one the pages posted and asked since they loaded, so the
    ; counters of the left page agree with them.
    _TwoInstances_Row("navigation  left", _TwoInstances_Counts($aNav[0], -1))
    _TwoInstances_Row("navigation  right", _TwoInstances_Counts($aNav[1], -1))
    _TwoInstances_Row("message  left#1", _TwoInstances_Counts($aMsg[0], $aMsg[1]))
    _TwoInstances_Row("message  left#2", _TwoInstances_Counts($aMsg[4], $aMsg[5]))
    _TwoInstances_Row("message  right#1", _TwoInstances_Counts($aMsg[2], $aMsg[3]))
    _TwoInstances_Row("dialog  left", _TwoInstances_Counts($aDlg[0], -1))
    _TwoInstances_Row("dialog  right", _TwoInstances_Counts($aDlg[1], -1))
    _TwoInstances_Row("dialog  left again", _TwoInstances_Counts($aDlg[2], -1))
    Return 0
EndFunc   ; ==> _ProofStage

; The same function on both instances, and a second call for an instance that already has it
Func _ProofSharedCallbacks($aLeft, $aRight)
    _ProofSection("the same function on both instances")
    _ProofCheck("the navigation callback is accepted for the left instance", _
            _WebView2_SetNavigationCallback($aLeft, "_OnNavigation"), @error, @extended, True, 0)
    _ProofCheck("a second call for the same instance is accepted", _
            _WebView2_SetNavigationCallback($aLeft, "_OnNavigation"), @error, @extended, True, 0)
    _ProofCheck("the navigation callback is accepted for the right instance", _
            _WebView2_SetNavigationCallback($aRight, "_OnNavigation"), @error, @extended, True, 0)
    _ProofCheck("the message callback is accepted for the left instance", _
            _WebView2_SetMessageCallback($aLeft, "_OnMessage"), @error, @extended, True, 0)
    _ProofCheck("a second call for the same instance is accepted", _
            _WebView2_SetMessageCallback($aLeft, "_OnMessage"), @error, @extended, True, 0)
    _ProofCheck("the message callback is accepted for the right instance", _
            _WebView2_SetMessageCallback($aRight, "_OnMessage"), @error, @extended, True, 0)
    _ProofCheck("the dialog callback is accepted for the left instance", _
            _WebView2_SetScriptDialogCallback($aLeft, "_OnDialog"), @error, @extended, True, 0)
    _ProofCheck("a second call for the same instance is accepted", _
            _WebView2_SetScriptDialogCallback($aLeft, "_OnDialog"), @error, @extended, True, 0)
    _ProofCheck("the dialog callback is accepted for the right instance", _
            _WebView2_SetScriptDialogCallback($aRight, "_OnDialog"), @error, @extended, True, 0)
EndFunc   ; ==> _ProofSharedCallbacks

; Returns Array [callbacks of the left instance, callbacks of the right instance]
Func _ProofNavigation($aLeft, $aRight, $sStage)
    Local $iLeft = _TwoInstances_Navigate($aLeft, _TwoInstances_WorkbenchHtml())
    _ProofFact($sStage & ": the left instance navigates and calls back once - " & _TwoInstances_Shown($iLeft), _
            $iLeft = 1)
    _ProofCheck($sStage & ": the left instance shows the workbench", _WebView2_GetTitle($aLeft), @error, @extended, _
            "Two instances: left", 0)
    Local $iRight = _TwoInstances_Navigate($aRight, _TwoInstances_ReadoutHtml())
    _ProofFact($sStage & ": the right instance navigates and calls back once - " & _TwoInstances_Shown($iRight), _
            $iRight = 1)
    _ProofCheck($sStage & ": the right instance shows the readout", _WebView2_GetTitle($aRight), @error, @extended, _
            "Two instances: right", 0)
    $iLeft = _TwoInstances_Navigate($aLeft, _TwoInstances_WorkbenchHtml())
    _ProofFact($sStage & ": the left instance calls back once after the right one navigated - " & _
            _TwoInstances_Shown($iLeft), $iLeft = 1)
    Local $aResult[2] = [$iLeft, $iRight]
    Return $aResult
EndFunc   ; ==> _ProofNavigation

; Returns Array [callbacks left#1, polled left#1, callbacks right#1, polled right#1, callbacks left#2, polled left#2]
Func _ProofMessages($aLeft, $aRight, $sStage)
    Local $aPosted = _TwoInstances_Posted($aLeft, True)
    _ProofCheck($sStage & ": the message of the left instance carries its tag", $g_sMsgText, 0, 0, "left#1", 0)
    _ProofFact($sStage & ": one message of the left instance - " & _TwoInstances_Counts($aPosted[0], $aPosted[1]), _
            _TwoInstances_IsOne($aPosted))
    Local $aResult[6] = [$aPosted[0], $aPosted[1], 0, 0, 0, 0]

    $aPosted = _TwoInstances_Posted($aRight, False)
    _ProofCheck($sStage & ": the message of the right instance carries its tag", $g_sMsgText, 0, 0, "right#1", 0)
    _ProofFact($sStage & ": one message of the right instance - " & _TwoInstances_Counts($aPosted[0], $aPosted[1]), _
            _TwoInstances_IsOne($aPosted))
    $aResult[2] = $aPosted[0]
    $aResult[3] = $aPosted[1]

    ; The left page numbers its messages on: the second message is left#2
    $aPosted = _TwoInstances_Posted($aLeft, True)
    _ProofCheck($sStage & ": the second message of the left instance carries its number", $g_sMsgText, 0, 0, _
            "left#2", 0)
    _ProofFact($sStage & ": the left instance after the right one posted - " & _
            _TwoInstances_Counts($aPosted[0], $aPosted[1]), _TwoInstances_IsOne($aPosted))
    $aResult[4] = $aPosted[0]
    $aResult[5] = $aPosted[1]
    Return $aResult
EndFunc   ; ==> _ProofMessages

; Returns Array [callbacks of the left instance for its first alert, of the right instance, of the left instance again]
Func _ProofDialogs($aLeft, $aRight, $sStage)
    Local $iLeft = _TwoInstances_Asked($aLeft, True)
    _ProofFact($sStage & ": one dialog of the left instance - " & _TwoInstances_Counts($iLeft, -1), $iLeft = 1)
    _ProofCheck($sStage & ": the callback sees the alert of the left page", $g_sDlgText, 0, 0, "Left instance asks", 0)
    _ProofCheck($sStage & ": the left page ran on after its alert", _WebView2_GetElementText($aLeft, "#after"), _
            @error, @extended, "after alert", 0)

    Local $iRight = _TwoInstances_Asked($aRight, False)
    _ProofFact($sStage & ": one dialog of the right instance - " & _TwoInstances_Counts($iRight, -1), $iRight = 1)
    _ProofCheck($sStage & ": the callback sees the alert of the right page", $g_sDlgText, 0, 0, _
            "Right instance asks", 0)

    Local $iAgain = _TwoInstances_Asked($aLeft, True)
    _ProofFact($sStage & ": the left instance after the right one asked - " & _TwoInstances_Counts($iAgain, -1), _
            $iAgain = 1)
    _ProofCheck($sStage & ": it is the alert of the left page again", $g_sDlgText, 0, 0, "Left instance asks", 0)
    Local $aResult[3] = [$iLeft, $iRight, $iAgain]
    Return $aResult
EndFunc   ; ==> _ProofDialogs

; A message that waits in the queue survives the creation of another instance
Func _ProofWaitingMessage($aLeft, $hParent)
    _ProofSection("another instance is created while a message waits")
    Local $iCb = _TwoInstances_Post($aLeft, True)
    _ProofFact("the left instance posted and called back once - callback x" & $iCb, $iCb = 1)

    ; Outside the visible area of the window: the third instance must not cover the two
    Local $aThird = _WebView2_Create($hParent, 1200, 0, 200, 200)
    Local $iError = @error, $iExtended = @extended
    Local $bCreated = False, $pOld = 0
    If IsArray($aThird) Then
        $bCreated = ($aThird[2] <> 0)
        $pOld = $aThird[2]
    EndIf
    _ProofCheck("a third instance is created beside the two", $bCreated, $iError, $iExtended, True, 0)
    If Not $bCreated Then Return 0

    Local $iPolled = _TwoInstances_Drain($aLeft)
    _ProofCheck("the message that waited is returned by the poll", $g_aPolled[0], 0, 0, "left#3", 0)
    _ProofFact("and only once - poll x" & $iPolled, $iPolled = 1)
    _TwoInstances_Row("waiting message  left#3", _TwoInstances_Counts($iCb, $iPolled))

    _ProofCheck("the third instance is closed", _WebView2_Close($aThird), @error, @extended, True, 0)
    $aThird = _WebView2_Create($hParent, 1200, 0, 200, 200)
    $iError = @error
    $iExtended = @extended
    $bCreated = False
    If IsArray($aThird) Then $bCreated = ($aThird[2] <> 0)
    _ProofCheck("a new instance takes the place of the closed one", $bCreated, $iError, $iExtended, True, 0)
    If Not $bCreated Then Return 0
    _ProofInfo("the new instance " & ($aThird[2] = $pOld ? "got the address of the closed one" : "got another address"))

    ; A callback belongs to the instance it is set on: a new one has none until it gets one
    Local $sPage = "<!doctype html><html><body>new instance</body></html>"
    Local $iCalls = _TwoInstances_Navigate($aThird, $sPage)
    _ProofFact("a callback of another instance does not serve the new one - " & _TwoInstances_Shown($iCalls), $iCalls = 0)
    _ProofCheck("the new instance takes a navigation callback as a reference to a function", _
            _WebView2_SetNavigationCallback($aThird, _OnNavigation), @error, @extended, True, 0)
    $iCalls = _TwoInstances_Navigate($aThird, $sPage)
    _ProofFact("the new instance navigates and calls back once - " & _TwoInstances_Shown($iCalls), $iCalls = 1)
    _ProofCheck("the new instance is closed", _WebView2_Close($aThird), @error, @extended, True, 0)
    _TwoInstances_Row("new instance after a close", "navigation " & _TwoInstances_Counts($iCalls, -1))
    Return 0
EndFunc   ; ==> _ProofWaitingMessage

; The path of the "Run one round" button: six steps, and every step is one row of the readout
Func _ProofRound()
    _ProofSection("one round, as the Run button runs it")
    $g_iRows = 0
    Local $sStuck = _TwoInstances_Round("_ProofReport")
    _ProofFact("the round ran from its first step to its last", $sStuck = "")
    Local $aWant[6] = ["navigation  left | callback x1", "message  left#1 | callback x1  poll x1", _
            "message  right#1 | callback x1  poll x1", "dialog  alert | Left instance asks", _
            "dialog  alert | Right instance asks", "navigation  left | callback x1"]
    Local $i
    For $i = 0 To 5
        _ProofCheck("step " & ($i + 1) & " of the round is one row", _TwoInstances_RowText($i), 0, 0, $aWant[$i], 0)
    Next
    _ProofFact("the round is six rows - " & $g_iRows & " row(s)", $g_iRows = 6)
    ; The rows of the picture are the rows of the checks that follow
    $g_iRows = 0
    Return 0
EndFunc   ; ==> _ProofRound

; ===============================================================================================================================
; How a measured value is shown
; ===============================================================================================================================

Func _TwoInstances_IsOne($aPosted)
    Return ($aPosted[0] = 1 And $aPosted[1] = 1)
EndFunc   ; ==> _TwoInstances_IsOne

; "callback x1  poll x1"; a negative poll count is left out
Func _TwoInstances_Counts($iCb, $iPoll)
    Local $sCounts = "callback x" & $iCb
    If $iPoll >= 0 Then $sCounts &= "  poll x" & $iPoll
    Return $sCounts
EndFunc   ; ==> _TwoInstances_Counts

Func _TwoInstances_Shown($iCalls)
    If $iCalls < 0 Then Return "navigation failed"
    Return $iCalls & " call(s)"
EndFunc   ; ==> _TwoInstances_Shown

; "label | value" of one row of the readout, "" when the row is missing
Func _TwoInstances_RowText($iRow)
    If $iRow >= $g_iRows Then Return ""
    Return $g_aRowLabel[$iRow] & " | " & $g_aRowValue[$iRow]
EndFunc   ; ==> _TwoInstances_RowText

; ===============================================================================================================================
; End of TwoInstances_Proof.au3
; ===============================================================================================================================
