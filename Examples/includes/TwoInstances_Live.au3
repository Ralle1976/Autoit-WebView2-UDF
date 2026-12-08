#include-once
#include "TwoInstances_Actions.au3"
#include "TwoInstances_Page.au3"

; #INDEX# =======================================================================================================================
; Title .........: TwoInstances_Live (support file of Example_TwoInstances.au3)
; Description ...: The interactive path of the two-instance example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Without /proof the example runs this path: the three callbacks
; only record what the host received, because the runtime calls them while a page
; waits, and every pass of the main loop turns the records into rows of the readout.
;
; Both instances call the same three functions. A callback gets the event only, not
; the instance it came from, so the navigation callback reads the instance from
; $g_sNavigating, which _TwoInstances_Go sets, and the pages tag their messages. The
; checks of /proof show the other way, a function of its own for each instance, in
; TwoInstances_OwnCallbacks.au3.
; ===============================================================================================================================

; The two instances of the example: the workbench on the left, the readout on the right
Global $g_aLeft = 0
Global $g_aRight = 0
Global $g_sNavigating = ""
Global $g_iPending = 0
Global $g_aPending[16][2]

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnNavigation
; Description ...: The navigation callback of the example; the runtime calls it while a page waits
; ===============================================================================================================================
Func _OnNavigation($bSuccess)
    $g_iNavCount += 1
    _TwoInstances_Pending("navigation", $g_sNavigating & ($bSuccess ? "" : "  failed"))
EndFunc   ; ==> _OnNavigation

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnMessage
; Description ...: The message callback of the example; the message carries the tag of its page
; ===============================================================================================================================
Func _OnMessage($sMessage)
    $g_iMsgCount += 1
    $g_sMsgText = $sMessage
    _TwoInstances_Pending("message", $sMessage)
EndFunc   ; ==> _OnMessage

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnDialog
; Description ...: The dialog callback of the example; it accepts every dialog
; ===============================================================================================================================
Func _OnDialog($sKind, $sMessage, $sUri, $sDefaultText)
    $g_iDlgCount += 1
    $g_sDlgText = $sMessage
    _TwoInstances_Pending("dialog  " & $sKind, $sMessage)
    Return True
EndFunc   ; ==> _OnDialog

Func _TwoInstances_Pending($sKind, $sText)
    If $g_iPending >= UBound($g_aPending) Then Return
    $g_aPending[$g_iPending][0] = $sKind
    $g_aPending[$g_iPending][1] = $sText
    $g_iPending += 1
EndFunc   ; ==> _TwoInstances_Pending

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Flush
; Description ...: Polls the message queue and turns every event since the last pass into one row of the readout
; Remarks .......: A poll returns the messages of one instance, so both are polled,
;                  and the poll count of a row counts the messages that carry the tag
;                  of the row.
; ===============================================================================================================================
Func _TwoInstances_Flush()
    _TwoInstances_DrainBoth($g_aLeft, $g_aRight)
    Local $i, $sKind, $sText
    For $i = 0 To $g_iPending - 1
        $sKind = $g_aPending[$i][0]
        $sText = $g_aPending[$i][1]
        If $sKind = "message" Then
            _TwoInstances_Row("message  " & $sText, "callback x1  poll x" & _TwoInstances_PolledOf($sText))
        ElseIf $sKind = "navigation" Then
            _TwoInstances_Row("navigation  " & $sText, "callback x1")
        Else
            ; What the page asked is the value of the row
            _TwoInstances_Row($sKind, $sText)
        EndIf
    Next
    If $g_iPending = 0 Then Return
    _TwoInstances_ShowRows($g_aRight, $g_iRows - $g_iPending)
    $g_iPending = 0
EndFunc   ; ==> _TwoInstances_Flush

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Round
; Description ...: Six steps: each one instance acts, and every event is one row on the readout
; Syntax ........: _TwoInstances_Round($sRailFunction)
; Parameters ....: $sRailFunction - Name of a function that takes one line for the status rail
; Return values .: "" when every step went through; "left" or "right" when a page did
;                  not load. The round ends at the step that failed.
; ===============================================================================================================================
Func _TwoInstances_Round($sRailFunction)
    _TwoInstances_Step($sRailFunction, "1  the left instance navigates")
    Local $sStuck = _TwoInstances_Go("left")
    ; The steps that follow click and post on the page, so they would only add to the failure
    If $sStuck <> "" Then Return $sStuck
    _TwoInstances_Step($sRailFunction, "2  the left page posts a message - a click on its button")
    _WebView2_ClickElement($g_aLeft, "#post")
    _TwoInstances_Settle($g_aLeft)
    _TwoInstances_Step($sRailFunction, "3  the right page posts a message - a script calls post()")
    _WebView2_ExecuteScript($g_aRight, "post()")
    _TwoInstances_Settle($g_aRight)
    _TwoInstances_Step($sRailFunction, "4  the left page asks alert() - a click on its button")
    _WebView2_ClickElement($g_aLeft, "#alert")
    _TwoInstances_Settle($g_aLeft)
    _TwoInstances_Step($sRailFunction, "5  the right page asks alert() - a script calls ask()")
    _WebView2_ExecuteScript($g_aRight, "ask()")
    _TwoInstances_Settle($g_aRight)
    _TwoInstances_Step($sRailFunction, "6  the left instance navigates again: the callback runs once")
    $sStuck = _TwoInstances_Go("left")
    _TwoInstances_Flush()
    Return $sStuck
EndFunc   ; ==> _TwoInstances_Round

; One step of the round: the rows of the step before, then the line of this step
Func _TwoInstances_Step($sRailFunction, $sLine)
    _TwoInstances_Flush()
    Call($sRailFunction, $sLine)
EndFunc   ; ==> _TwoInstances_Step

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Go
; Description ...: Navigates one instance and waits for its navigation to finish
; Syntax ........: _TwoInstances_Go($sSide)
; Parameters ....: $sSide - "left" for the workbench, anything else for the readout
; Return values .: "" when the page loaded; $sSide when it did not
; Remarks .......: The completion of a navigation belongs to the instance. One at a
;                  time all the same: the shared callback names the instance from
;                  $g_sNavigating, which the next navigation would overwrite.
; ===============================================================================================================================
Func _TwoInstances_Go($sSide)
    $g_sNavigating = $sSide
    If $sSide = "left" Then
        _WebView2_NavigateToString($g_aLeft, _TwoInstances_WorkbenchHtml())
        If @error Or Not _WebView2_WaitForNavigation($g_aLeft, 15000) Then Return $sSide
    Else
        _WebView2_NavigateToString($g_aRight, _TwoInstances_ReadoutHtml())
        If @error Or Not _WebView2_WaitForNavigation($g_aRight, 15000) Then Return $sSide
    EndIf
    Return ""
EndFunc   ; ==> _TwoInstances_Go

; ===============================================================================================================================
; End of TwoInstances_Live.au3
; ===============================================================================================================================
