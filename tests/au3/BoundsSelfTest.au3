#include "..\..\Include\WebView2_Native.au3"
#include "FakeComKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: BoundsSelfTest
; Description ...: Self-test of _WebView2_SetBounds on a fake controller that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; put_Bounds takes a RECT by value, and that differs between the architectures:
; x64 hands over a pointer to it, x86 pushes its four LONGs. The fake controller
; (FakeComKit.au3) answers the way the runtime does on the architecture this runs on.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/BoundsSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

Global $g_pFakeController = 0
Global $g_sFakeBounds = ""    ; the RECT the controller received: left|top|right|bottom
Global $g_iFakePutBounds = 0  ; what put_Bounds answers

_TestBoundsSet()
_TestBoundsRefused()
Exit _SelfTestDone("bounds-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestBoundsSet
; Description ...: The bounds reach the controller as a RECT, by pointer and by the array of _WebView2_Create
; ===============================================================================================================================
Func _TestBoundsSet()
    Local $sCallback = "_FakePutBounds86", $sParameters = "ptr;long;long;long;long"
    If @AutoItX64 Then
        $sCallback = "_FakePutBounds64"
        $sParameters = "ptr;ptr"
    EndIf

    ; put_Bounds is slot 6; the UDF reads 26 slots of the vtable, so the table has them
    Local $aSlots[26]
    $aSlots[6] = DllCallbackRegister($sCallback, "long", $sParameters)
    $g_pFakeController = _FakeComObject($aSlots)

    _SelfTestSame(_Outcome(_WebView2_SetBounds($g_pFakeController, 10, 20, 300, 400), @error, @extended), "True|0/0", _
            "the bounds are set through a controller pointer")
    _SelfTestSame($g_sFakeBounds, "10|20|310|420", "as a RECT: right and bottom in place of width and height")

    Local $aWebView[4] = [0, $g_pFakeController, 0, 0]
    _SelfTestSame(_Outcome(_WebView2_SetBounds($aWebView, 0, 45, 800, 555), @error, @extended), "True|0/0", _
            "the array of _WebView2_Create names the controller")
    _SelfTestSame($g_sFakeBounds, "0|45|800|600", "with its second element")
EndFunc   ; ==> _TestBoundsSet

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestBoundsRefused
; Description ...: A controller that refuses answers its HRESULT; a missing one is refused before a call
; ===============================================================================================================================
Func _TestBoundsRefused()
    $g_iFakePutBounds = -2147467259
    _SelfTestSame(_Outcome(_WebView2_SetBounds($g_pFakeController, 0, 0, 1, 1), @error, @extended), "False|2/-2147467259", _
            "a controller that refuses answers error 2 with its HRESULT")
    _SelfTestSame(_Outcome(_WebView2_SetBounds(0, 0, 0, 1, 1), @error, @extended), "False|1/0", _
            "no controller gives error 1")
EndFunc   ; ==> _TestBoundsRefused

; ===============================================================================================================================
; put_Bounds of the fake controller, once per architecture
; ===============================================================================================================================
Func _FakePutBounds64($pSelf, $pRect)
    Local $tRect = DllStructCreate("long left;long top;long right;long bottom", $pRect)
    $g_sFakeBounds = DllStructGetData($tRect, "left") & "|" & DllStructGetData($tRect, "top") & "|" & _
            DllStructGetData($tRect, "right") & "|" & DllStructGetData($tRect, "bottom")
    Return $g_iFakePutBounds
EndFunc   ; ==> _FakePutBounds64

Func _FakePutBounds86($pSelf, $iLeft, $iTop, $iRight, $iBottom)
    $g_sFakeBounds = $iLeft & "|" & $iTop & "|" & $iRight & "|" & $iBottom
    Return $g_iFakePutBounds
EndFunc   ; ==> _FakePutBounds86

; #FUNCTION# ====================================================================================================================
; Name ..........: _Outcome
; Description ...: Result and @error/@extended of a call as one text: result|error/extended
; Remarks .......: The macros are read in the arguments: a function starts with both at 0.
; ===============================================================================================================================
Func _Outcome($vResult, $iError, $iExtended)
    Return $vResult & "|" & $iError & "/" & $iExtended
EndFunc   ; ==> _Outcome

; ===============================================================================================================================
; End of BoundsSelfTest.au3
; ===============================================================================================================================
