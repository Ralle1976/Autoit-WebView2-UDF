#include-once
#include "TwoInstances_Actions.au3"
#include "TwoInstances_Page.au3"
#include "PageInteraction_ProofKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: TwoInstances_OwnCallbacks (support file of Example_TwoInstances.au3)
; Description ...: A callback of its own for each instance, and the checks that show it
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The example gives both instances the same three functions,
; because one function for one kind of event is what a script usually wants. The
; callback belongs to the instance all the same: this file gives the left instance
; its callbacks by name and the right instance its callbacks as references to
; functions, lets both navigate at the same time, and counts which function ran.
; ===============================================================================================================================

; What the four functions got since the last look
Global $g_iOwnMsgLeft = 0
Global $g_iOwnMsgRight = 0
Global $g_sOwnMsgLeft = ""
Global $g_sOwnMsgRight = ""
Global $g_iOwnNavLeft = 0
Global $g_iOwnNavRight = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnMessageLeft
; Description ...: The message callback of the left instance, set by name
; ===============================================================================================================================
Func _OnMessageLeft($sMessage)
    $g_iOwnMsgLeft += 1
    $g_sOwnMsgLeft = $sMessage
EndFunc   ; ==> _OnMessageLeft

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnMessageRight
; Description ...: The message callback of the right instance, set as a reference to the function
; ===============================================================================================================================
Func _OnMessageRight($sMessage)
    $g_iOwnMsgRight += 1
    $g_sOwnMsgRight = $sMessage
EndFunc   ; ==> _OnMessageRight

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnNavigationLeft
; Description ...: The navigation callback of the left instance, set by name
; ===============================================================================================================================
Func _OnNavigationLeft($bSuccess)
    $g_iOwnNavLeft += 1
EndFunc   ; ==> _OnNavigationLeft

; #FUNCTION# ====================================================================================================================
; Name ..........: _OnNavigationRight
; Description ...: The navigation callback of the right instance, set as a reference to the function
; ===============================================================================================================================
Func _OnNavigationRight($bSuccess)
    $g_iOwnNavRight += 1
EndFunc   ; ==> _OnNavigationRight

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofOwnCallbacks
; Description ...: Gives each instance callbacks of its own and checks that every event reaches one function, once
; Syntax ........: _ProofOwnCallbacks($aLeft, $aRight)
; Parameters ....: $aLeft, $aRight - The two WebView2 arrays, both pages loaded
; Remarks .......: Both pages are navigated again. The three functions of the example
;                  are set again on both instances at the end. The left page posted
;                  twice and the right page once before this runs.
; ===============================================================================================================================
Func _ProofOwnCallbacks($aLeft, $aRight)
    _ProofSection("a callback of its own for each instance")
    ; The first row of the picture: everything it shows goes on in one process
    _TwoInstances_Row("instances in one process", "2")
    Local $bMsgLeft = _WebView2_SetMessageCallback($aLeft, "_OnMessageLeft")
    Local $iError = @error, $iExtended = @extended
    _ProofCheck("the left instance takes a message callback by name", $bMsgLeft, $iError, $iExtended, True, 0)
    Local $bMsgRight = _WebView2_SetMessageCallback($aRight, _OnMessageRight)
    $iError = @error
    $iExtended = @extended
    _ProofCheck("the right instance takes a message callback as a reference to a function", $bMsgRight, $iError, $iExtended, _
            True, 0)
    If $bMsgLeft And $bMsgRight Then
        ; _TwoInstances_Post counts the shared callback of the example: it has to stay at zero
        Local $iShared = _TwoInstances_Post($aLeft, True)
        Local $iPoll = _TwoInstances_Drain($aLeft)
        Local $iLeftBefore = $g_iOwnMsgLeft
        _ProofFact("the message of the left instance reaches its own callback once and no other - " & _
                _TwoInstances_OwnShown($g_iOwnMsgLeft, $g_iOwnMsgRight, $iShared), _
                $g_iOwnMsgLeft = 1 And $g_iOwnMsgRight = 0 And $iShared = 0)
        _ProofCheck("and it carries the tag of the left page", $g_sOwnMsgLeft, 0, 0, "left#3", 0)
        _TwoInstances_Row("own callback  left", "own x" & $g_iOwnMsgLeft & "  other x" & $g_iOwnMsgRight & "  poll x" & $iPoll)

        $iShared = _TwoInstances_Post($aRight, False)
        _ProofFact("the message of the right instance reaches its own callback once and no other - " & _
                _TwoInstances_OwnShown($g_iOwnMsgRight, $g_iOwnMsgLeft - $iLeftBefore, $iShared), _
                $g_iOwnMsgRight = 1 And $g_iOwnMsgLeft = $iLeftBefore And $iShared = 0)
        _ProofCheck("and it carries the tag of the right page", $g_sOwnMsgRight, 0, 0, "right#2", 0)
        ; The queue of the instance keeps the message until it is polled: the pass that
        ; follows would count it
        $iPoll = _TwoInstances_Drain($aRight)
        _ProofFact("and the poll of the right instance returns it once - poll x" & $iPoll, $iPoll = 1)
        _TwoInstances_Row("own callback  right", "own x" & $g_iOwnMsgRight & "  other x" & _
                ($g_iOwnMsgLeft - $iLeftBefore) & "  poll x" & $iPoll)
    EndIf

    Local $bNavLeft = _WebView2_SetNavigationCallback($aLeft, "_OnNavigationLeft")
    $iError = @error
    $iExtended = @extended
    _ProofCheck("the left instance takes a navigation callback by name", $bNavLeft, $iError, $iExtended, True, 0)
    Local $bNavRight = _WebView2_SetNavigationCallback($aRight, _OnNavigationRight)
    $iError = @error
    $iExtended = @extended
    _ProofCheck("the right instance takes a navigation callback as a reference to a function", $bNavRight, $iError, _
            $iExtended, True, 0)
    If $bNavLeft And $bNavRight Then
        ; Both start before one of them is waited for
        $g_iNavCount = 0
        _WebView2_NavigateToString($aLeft, _TwoInstances_WorkbenchHtml())
        _WebView2_NavigateToString($aRight, _TwoInstances_ReadoutHtml())
        _ProofCheck("the navigation of the left instance completes", _
                _WebView2_WaitForNavigation($aLeft, 15000), @error, @extended, True, 0)
        _ProofCheck("and the one of the right instance", _
                _WebView2_WaitForNavigation($aRight, 15000), @error, @extended, True, 0)
        _ProofFact("each instance calls its own navigation callback once and the shared one never - " & _
                _TwoInstances_OwnShown($g_iOwnNavLeft, $g_iOwnNavRight, $g_iNavCount), _
                $g_iOwnNavLeft = 1 And $g_iOwnNavRight = 1 And $g_iNavCount = 0)
        _TwoInstances_Row("two navigations at once", "left x" & $g_iOwnNavLeft & "  right x" & $g_iOwnNavRight)
    EndIf

    ; The example goes on with its three functions
    _WebView2_SetNavigationCallback($aLeft, "_OnNavigation")
    _WebView2_SetNavigationCallback($aRight, "_OnNavigation")
    _WebView2_SetMessageCallback($aLeft, "_OnMessage")
    _WebView2_SetMessageCallback($aRight, "_OnMessage")
    Return 0
EndFunc   ; ==> _ProofOwnCallbacks

; "own x1, other x0, shared x0": the function of the instance, a callback of another instance, a function both share
Func _TwoInstances_OwnShown($iOwn, $iOther, $iShared)
    Return "own x" & $iOwn & ", other x" & $iOther & ", shared x" & $iShared
EndFunc   ; ==> _TwoInstances_OwnShown

; ===============================================================================================================================
; End of TwoInstances_OwnCallbacks.au3
; ===============================================================================================================================
