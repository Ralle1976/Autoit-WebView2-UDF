#include "..\..\Include\WebView2_Native.au3"
#include "FakeComKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: ArgumentSelfTest
; Description ...: Self-test of the first parameter of the UDF: the array of _WebView2_Create, a pointer, or neither
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Every public function names the instance the same way: with a pointer, or with the
; array of _WebView2_Create. A damaged array (too short, two-dimensional) ended in a
; fatal AutoIt error in most of them instead of error 1. Fakes (FakeComKit.au3) stand
; in for the environment, the controller and the WebView2, so the test needs no browser.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/ArgumentSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global Const $CASES = 36

_TestCreateArrayAccepted()
_TestDamagedArraysRefused()
Exit _SelfTestDone("argument-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCreateArrayAccepted
; Description ...: The array of _WebView2_Create still names the environment, the controller and the WebView2
; ===============================================================================================================================
Func _TestCreateArrayAccepted()
    ; One getter per kind of object, each in a slot the other two do not have: the
    ; wrong element of the array would call an empty slot and end the test
    Local $aEnvironment[8]
    $aEnvironment[5] = DllCallbackRegister("_FakeVersion", "long", "ptr;ptr")   ; get_BrowserVersionString
    Local $pEnvironment = _FakeComObject($aEnvironment)

    Local $aController[26]
    $aController[7] = DllCallbackRegister("_FakeZoom", "long", "ptr;ptr")       ; get_ZoomFactor
    Local $pController = _FakeComObject($aController)

    Local $aWebView[61]
    $aWebView[48] = DllCallbackRegister("_FakeTitle", "long", "ptr;ptr")        ; get_DocumentTitle
    Local $pWebView = _FakeComObject($aWebView)

    Local $aCreate[4] = [$pEnvironment, $pController, $pWebView, 0]

    _SelfTestSame(_Outcome(_WebView2_GetVersion($aCreate), @error, @extended), "158.0.4370.61|0/0", _
            "the array names the environment with its first element")
    _SelfTestSame(_Outcome(_WebView2_GetVersion($pEnvironment), @error, @extended), "158.0.4370.61|0/0", _
            "as a raw environment pointer does")

    _SelfTestSame(_Outcome(_WebView2_GetZoomFactor($aCreate), @error, @extended), "1.5|0/0", _
            "the array names the controller with its second element")
    _SelfTestSame(_Outcome(_WebView2_GetZoomFactor($pController), @error, @extended), "1.5|0/0", _
            "as a raw controller pointer does")

    _SelfTestSame(_Outcome(_WebView2_GetTitle($aCreate), @error, @extended), "Fake title|0/0", _
            "the array names the WebView2 with its third element")
    _SelfTestSame(_Outcome(_WebView2_GetTitle($pWebView), @error, @extended), "Fake title|0/0", _
            "as a raw WebView2 pointer does")
EndFunc   ; ==> _TestCreateArrayAccepted

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDamagedArraysRefused
; Description ...: Every public function refuses a missing instance and a damaged array with its error 1, before any call
; ===============================================================================================================================
Func _TestDamagedArraysRefused()
    ; The pointers of the damaged arrays are 0: an element that is not 0 would be
    ; used as a pointer, and no check can tell such a number from a real address
    Local $aShort[2] = [0, 0]
    Local $aGrid[3][1] = [[0], [0], [0]]
    Local $aZero[4] = [0, 0, 0, 0]
    Local $aInputs[4][2] = [["0", 0], ["an array of _WebView2_Create whose pointers are all 0", $aZero], _
            ["an array of two elements", $aShort], ["a two-dimensional array", $aGrid]]

    ; The function and what it answers; the order is the one of _Refused()
    Local $aCases[$CASES][2] = [ _
            ["_WebView2_Navigate", "False|1/0"], _
            ["_WebView2_NavigateToString", "False|1/0"], _
            ["_WebView2_NavigateAndWait", "False|1/0"], _
            ["_WebView2_WaitForNavigation", "False|1/0"], _
            ["_WebView2_GetSource", "|1/0"], _
            ["_WebView2_GetTitle", "|1/0"], _
            ["_WebView2_GoBack", "False|1/0"], _
            ["_WebView2_GoForward", "False|1/0"], _
            ["_WebView2_Reload", "False|1/0"], _
            ["_WebView2_Stop", "False|1/0"], _
            ["_WebView2_OpenDevTools", "False|1/0"], _
            ["_WebView2_PostMessage", "False|1/0"], _
            ["_WebView2_SetMessageCallback", "False|1/0"], _
            ["_WebView2_SetNavigationCallback", "False|1/0"], _
            ["_WebView2_PollWebMessage", "|1/0"], _
            ["_WebView2_ExecuteScript", "|1/0"], _
            ["_WebView2_ExecuteScriptAsync", "False|1/0"], _
            ["_WebView2_CapturePreview", "False|1/3"], _
            ["_WebView2_AddScriptToExecuteOnDocumentCreated", "|1/1"], _
            ["_WebView2_RemoveScriptToExecuteOnDocumentCreated", "False|1/1"], _
            ["_WebView2_InjectValuePoller", "|1/1"], _
            ["_WebView2_WaitForElement", "False|1/1"], _
            ["_WebView2_ElementExists", "False|1/1"], _
            ["_WebView2_GetElementText", "|1/1"], _
            ["_WebView2_GetElementValue", "|1/1"], _
            ["_WebView2_GetElementAttribute", "|1/1"], _
            ["_WebView2_GetElementProperty", "|1/1"], _
            ["_WebView2_SetElementValue", "False|1/1"], _
            ["_WebView2_ClickElement", "False|1/1"], _
            ["_WebView2_SetScriptDialogCallback", "False|1/1"], _
            ["_WebView2_GetVersion", "|1/0"], _
            ["_WebView2_SetZoomFactor", "False|1/0"], _
            ["_WebView2_GetZoomFactor", "0|1/0"], _
            ["_WebView2_SetFocus", "False|1/0"], _
            ["_WebView2_SetBounds", "False|1/0"], _
            ["_WebView2_Close", "False|1/0"]]

    For $iInput = 0 To UBound($aInputs) - 1
        For $iCase = 0 To $CASES - 1
            _SelfTestSame(_Refused($iCase, $aInputs[$iInput][1]), $aCases[$iCase][1], _
                    $aInputs[$iInput][0] & " - " & $aCases[$iCase][0])
        Next
    Next
EndFunc   ; ==> _TestDamagedArraysRefused

; #FUNCTION# ====================================================================================================================
; Name ..........: _Refused
; Description ...: Result and @error/@extended of public function $iCase, called with $vInstance as its instance
; ===============================================================================================================================
Func _Refused($iCase, $vInstance)
    Local $aPaths[1] = ["speed"]
    Switch $iCase
        Case 0
            Return _Outcome(_WebView2_Navigate($vInstance, "about:blank"), @error, @extended)
        Case 1
            Return _Outcome(_WebView2_NavigateToString($vInstance, "<b>x</b>"), @error, @extended)
        Case 2
            Return _Outcome(_WebView2_NavigateAndWait($vInstance, "about:blank"), @error, @extended)
        Case 3
            Return _Outcome(_WebView2_WaitForNavigation($vInstance, 10), @error, @extended)
        Case 4
            Return _Outcome(_WebView2_GetSource($vInstance), @error, @extended)
        Case 5
            Return _Outcome(_WebView2_GetTitle($vInstance), @error, @extended)
        Case 6
            Return _Outcome(_WebView2_GoBack($vInstance), @error, @extended)
        Case 7
            Return _Outcome(_WebView2_GoForward($vInstance), @error, @extended)
        Case 8
            Return _Outcome(_WebView2_Reload($vInstance), @error, @extended)
        Case 9
            Return _Outcome(_WebView2_Stop($vInstance), @error, @extended)
        Case 10
            Return _Outcome(_WebView2_OpenDevTools($vInstance), @error, @extended)
        Case 11
            Return _Outcome(_WebView2_PostMessage($vInstance, "x"), @error, @extended)
        Case 12
            Return _Outcome(_WebView2_SetMessageCallback($vInstance, ""), @error, @extended)
        Case 13
            Return _Outcome(_WebView2_SetNavigationCallback($vInstance, ""), @error, @extended)
        Case 14
            Return _Outcome(_WebView2_PollWebMessage($vInstance), @error, @extended)
        Case 15
            Return _Outcome(_WebView2_ExecuteScript($vInstance, "1"), @error, @extended)
        Case 16
            Return _Outcome(_WebView2_ExecuteScriptAsync($vInstance, "1"), @error, @extended)
        Case 17
            Return _Outcome(_WebView2_CapturePreview($vInstance, "never-written.png"), @error, @extended)
        Case 18
            Return _Outcome(_WebView2_AddScriptToExecuteOnDocumentCreated($vInstance, "1"), @error, @extended)
        Case 19
            Return _Outcome(_WebView2_RemoveScriptToExecuteOnDocumentCreated($vInstance, "id"), @error, @extended)
        Case 20
            Return _Outcome(_WebView2_InjectValuePoller($vInstance, $aPaths), @error, @extended)
        Case 21
            Return _Outcome(_WebView2_WaitForElement($vInstance, "p", 0), @error, @extended)
        Case 22
            Return _Outcome(_WebView2_ElementExists($vInstance, "p"), @error, @extended)
        Case 23
            Return _Outcome(_WebView2_GetElementText($vInstance, "p"), @error, @extended)
        Case 24
            Return _Outcome(_WebView2_GetElementValue($vInstance, "p"), @error, @extended)
        Case 25
            Return _Outcome(_WebView2_GetElementAttribute($vInstance, "p", "id"), @error, @extended)
        Case 26
            Return _Outcome(_WebView2_GetElementProperty($vInstance, "p", "id"), @error, @extended)
        Case 27
            Return _Outcome(_WebView2_SetElementValue($vInstance, "p", "x"), @error, @extended)
        Case 28
            Return _Outcome(_WebView2_ClickElement($vInstance, "p"), @error, @extended)
        Case 29
            Return _Outcome(_WebView2_SetScriptDialogCallback($vInstance, ""), @error, @extended)
        Case 30
            Return _Outcome(_WebView2_GetVersion($vInstance), @error, @extended)
        Case 31
            Return _Outcome(_WebView2_SetZoomFactor($vInstance, 1), @error, @extended)
        Case 32
            Return _Outcome(_WebView2_GetZoomFactor($vInstance), @error, @extended)
        Case 33
            Return _Outcome(_WebView2_SetFocus($vInstance), @error, @extended)
        Case 34
            Return _Outcome(_WebView2_SetBounds($vInstance, 0, 0, 1, 1), @error, @extended)
        Case 35
            Return _Outcome(_WebView2_Close($vInstance), @error, @extended)
    EndSwitch
    Return "no such case"
EndFunc   ; ==> _Refused

; ===============================================================================================================================
; The getters of the fakes: they answer through the pointer the UDF hands over
; ===============================================================================================================================
Func _FakeVersion($pSelf, $pVersion)
    DllStructSetData(DllStructCreate("ptr", $pVersion), 1, _FakeComWideString("158.0.4370.61"))
    Return 0
EndFunc   ; ==> _FakeVersion

Func _FakeZoom($pSelf, $pZoom)
    DllStructSetData(DllStructCreate("double", $pZoom), 1, 1.5)
    Return 0
EndFunc   ; ==> _FakeZoom

Func _FakeTitle($pSelf, $pTitle)
    DllStructSetData(DllStructCreate("ptr", $pTitle), 1, _FakeComWideString("Fake title"))
    Return 0
EndFunc   ; ==> _FakeTitle

; #FUNCTION# ====================================================================================================================
; Name ..........: _Outcome
; Description ...: Result and @error/@extended of a call as one text: result|error/extended
; Remarks .......: The macros are read in the arguments: a function starts with both at 0.
; ===============================================================================================================================
Func _Outcome($vResult, $iError, $iExtended)
    Return $vResult & "|" & $iError & "/" & $iExtended
EndFunc   ; ==> _Outcome

; ===============================================================================================================================
; End of ArgumentSelfTest.au3
; ===============================================================================================================================
