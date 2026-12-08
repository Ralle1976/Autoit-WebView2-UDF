#include-once
#include "..\..\Include\WebView2_Native.au3"

; #INDEX# =======================================================================================================================
; Title .........: TwoInstances_Actions (support file of Example_TwoInstances.au3)
; Description ...: Lets one instance act and counts what the host received
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The three callbacks of the example count into the variables
; below and copy the last text they got. An action resets what it measures, lets one
; page act and returns the count: once is right, twice or three times is a shared
; handler that was registered twice.
;
; The message queue and the completion of a navigation belong to the instance: a
; poll returns the messages of the instance it is given, and a wait ends with the
; navigation of the instance it waits for.
; ===============================================================================================================================

; What the callbacks recorded since the last look
Global $g_iNavCount = 0
Global $g_iMsgCount = 0
Global $g_sMsgText = ""
Global $g_iDlgCount = 0
Global $g_sDlgText = ""

; The messages the last poll pass returned, oldest first
Global $g_iPolled = 0
Global $g_aPolled[64]

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Navigate
; Description ...: Navigates one instance to a page and returns how often the navigation callback ran
; Syntax ........: _TwoInstances_Navigate($aWebView2, $sHtml)
; Return values .: The number of callbacks, -1 when the navigation did not finish
; ===============================================================================================================================
Func _TwoInstances_Navigate($aWebView2, $sHtml)
    $g_iNavCount = 0
    _WebView2_NavigateToString($aWebView2, $sHtml)
    If Not _WebView2_WaitForNavigation($aWebView2, 15000) Then Return -1
    Return $g_iNavCount
EndFunc   ; ==> _TwoInstances_Navigate

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Post
; Description ...: Lets one page post once and leaves the message in the queue
; Syntax ........: _TwoInstances_Post($aWebView2, $bClick)
; Parameters ....: $bClick - True lets the page click its button, False calls post() by script
; Return values .: How often the message callback ran
; Remarks .......: The runtime hands a message over a moment after the page posted, and
;                  a second copy of the same message would follow right behind: the
;                  function pumps until the count stands still.
; ===============================================================================================================================
Func _TwoInstances_Post($aWebView2, $bClick)
    $g_iMsgCount = 0
    If $bClick Then
        _WebView2_ClickElement($aWebView2, "#post")
    Else
        _WebView2_ExecuteScript($aWebView2, "post()")
    EndIf
    _TwoInstances_Settle($aWebView2)
    Return $g_iMsgCount
EndFunc   ; ==> _TwoInstances_Post

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Settle
; Description ...: Pumps until the callbacks have gone quiet
; Syntax ........: _TwoInstances_Settle($aWebView2)
; Remarks .......: The runtime hands an event over a moment after the page acted. A
;                  short script waits for the runtime and pumps the events on the way.
;                  Three rounds without a new event can lie within a few milliseconds
;                  on a fast machine, so the count also has to stand still for
;                  250 ms: a second copy of an event that follows later is seen, and
;                  a count of one means one. Three seconds end the wait at the latest.
; ===============================================================================================================================
Func _TwoInstances_Settle($aWebView2)
    Local $iSeen = $g_iNavCount + $g_iMsgCount + $g_iDlgCount, $iStill = 0, $iEvents
    Local $hStart = TimerInit(), $hQuiet = $hStart
    While TimerDiff($hStart) < 3000
        _WebView2_ExecuteScript($aWebView2, "0")
        $iEvents = $g_iNavCount + $g_iMsgCount + $g_iDlgCount
        If $iEvents <> $iSeen Then
            $iSeen = $iEvents
            $iStill = 0
            $hQuiet = TimerInit()
        EndIf
        $iStill += 1
        If $iStill >= 3 And TimerDiff($hQuiet) >= 250 Then ExitLoop
    WEnd
EndFunc   ; ==> _TwoInstances_Settle

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Posted
; Description ...: Lets one page post once and polls afterwards
; Return values .: Array [how often the callback ran, how many messages the poll returned]
; ===============================================================================================================================
Func _TwoInstances_Posted($aWebView2, $bClick)
    Local $aResult[2] = [_TwoInstances_Post($aWebView2, $bClick), 0]
    $aResult[1] = _TwoInstances_Drain($aWebView2)
    Return $aResult
EndFunc   ; ==> _TwoInstances_Posted

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Asked
; Description ...: Lets one page open its alert and returns how often the dialog callback ran
; Remarks .......: The example answers the dialog, so the action returns after the page ran on.
; ===============================================================================================================================
Func _TwoInstances_Asked($aWebView2, $bClick)
    $g_iDlgCount = 0
    If $bClick Then
        _WebView2_ClickElement($aWebView2, "#alert")
    Else
        _WebView2_ExecuteScript($aWebView2, "ask()")
    EndIf
    Return $g_iDlgCount
EndFunc   ; ==> _TwoInstances_Asked

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Drain
; Description ...: Polls until no message waits and returns how many came back
; Syntax ........: _TwoInstances_Drain($aWebView2)
; Remarks .......: $g_aPolled holds the messages of the pass, oldest first.
; ===============================================================================================================================
Func _TwoInstances_Drain($aWebView2)
    $g_iPolled = _TwoInstances_Take($aWebView2, 0)
    Return $g_iPolled
EndFunc   ; ==> _TwoInstances_Drain

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_DrainBoth
; Description ...: The same for both instances, the messages of the left one first
; Syntax ........: _TwoInstances_DrainBoth($aLeft, $aRight)
; Remarks .......: A poll returns the messages of one instance. A pass over the left
;                  instance alone leaves the messages of the right one in its queue.
; ===============================================================================================================================
Func _TwoInstances_DrainBoth($aLeft, $aRight)
    $g_iPolled = _TwoInstances_Take($aRight, _TwoInstances_Take($aLeft, 0))
    Return $g_iPolled
EndFunc   ; ==> _TwoInstances_DrainBoth

; Polls one instance into $g_aPolled from $iFrom on; returns how many the array holds
Func _TwoInstances_Take($aWebView2, $iFrom)
    Local $sMessage
    While $iFrom < UBound($g_aPolled)
        $sMessage = _WebView2_PollWebMessage($aWebView2)
        If @error Then ExitLoop
        $g_aPolled[$iFrom] = $sMessage
        $iFrom += 1
    WEnd
    Return $iFrom
EndFunc   ; ==> _TwoInstances_Take

; How often one message was returned by the last poll pass
Func _TwoInstances_PolledOf($sMessage)
    Local $iCount = 0, $i
    For $i = 0 To $g_iPolled - 1
        If $g_aPolled[$i] = $sMessage Then $iCount += 1
    Next
    Return $iCount
EndFunc   ; ==> _TwoInstances_PolledOf

; ===============================================================================================================================
; End of TwoInstances_Actions.au3
; ===============================================================================================================================
