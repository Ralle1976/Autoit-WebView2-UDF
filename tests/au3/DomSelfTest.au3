#include "..\..\Include\WebView2_Dom.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: DomSelfTest
; Description ...: Self-test of the page interaction helpers (Include/WebView2_Dom*.au3) that need no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: how selector and value enter a script
; template, how the result of a page script becomes a value or an error, and that a
; broken input stops every public function before it runs a script, with the error
; arriving at the caller. The scripts themselves are covered offline by
; tests/lib/page-interaction-tests.js and live by Examples/Example_PageInteraction.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/DomSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
;
; The lines "[WebView2] unexpected result" and the like are printed on purpose: the
; classification of such results is what _TestClassify measures.
; ===============================================================================================================================

_TestFill()
_TestTemplates()
_TestClassify()
_TestInvalidInput()
Exit _SelfTestDone("dom-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestFill
; Description ...: _WV2DOM_Fill puts selector and argument into a template
; ===============================================================================================================================
Func _TestFill()
    ; The placeholder words are ordinary text when they come from the page or the script
    Local $sTemplate = "find(__SELECTOR__, __ARG__)"
    _SelfTestSame(_WV2DOM_Fill($sTemplate, "x __SELECTOR__ y", "v __ARG__ w"), 'find("x __SELECTOR__ y", "v __ARG__ w")', _
            "placeholder words in selector and value stay")
    ; A replace instead of a split would rewrite the word inside the selector
    _SelfTestSame(_WV2DOM_Fill($sTemplate, "x __ARG__ y", "v"), 'find("x __ARG__ y", "v")', _
            "the second placeholder word in a selector stays")
    _SelfTestSame(_WV2DOM_Fill("find(__SELECTOR__)", "s", "ignored"), 'find("s")', _
            "a template without __ARG__ ignores the argument")
    _SelfTestSame(_WV2DOM_Fill($sTemplate, "s", ""), 'find("s", "")', "an empty argument is a value")
    _SelfTestSame(_WV2DOM_Fill($sTemplate, 'a"b\c' & Chr(10), "5"), 'find("a\"b\\c\n", "5")', _
            "selector and value travel as JSON string literals")
    _SelfTestSame(_WV2DOM_Fill($sTemplate, "s", 5), 'find("s", "5")', "a number travels as text")

    ; A damaged template is refused instead of producing a broken script
    _SelfTestSame(_FillError("no placeholder", "s", ""), "1", "a template without __SELECTOR__ is refused")
    _SelfTestSame(_FillError("a __SELECTOR__ b __SELECTOR__ c", "s", ""), "1", "a repeated __SELECTOR__ is refused")
    _SelfTestSame(_FillError("a __SELECTOR__ b __ARG__ c __ARG__ d", "s", ""), "1", "a repeated __ARG__ is refused")
    _SelfTestSame(_FillError($sTemplate, "s", ""), "0", "a healthy template gives no error")
    _SelfTestSame(_WV2DOM_Fill("no placeholder", "s", ""), "", "a refused template gives no script")
EndFunc   ; ==> _TestFill

; #FUNCTION# ====================================================================================================================
; Name ..........: _FillError
; Description ...: Fill a template and return @error of the call
; ===============================================================================================================================
Func _FillError($sTemplate, $sSelector, $sArg)
    _WV2DOM_Fill($sTemplate, $sSelector, $sArg)
    Return @error
EndFunc   ; ==> _FillError

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestTemplates
; Description ...: Every shipped template takes a hostile selector and argument
; ===============================================================================================================================
Func _TestTemplates()
    Local $aTemplates[] = [_WV2DOM_JsFind(), _WV2DOM_JsText(), _WV2DOM_JsValue(), _WV2DOM_JsAttribute(), _
            _WV2DOM_JsProperty(), _WV2DOM_JsSetValue(), _WV2DOM_JsClick()]
    Local $sSelector = 'a"b\c' & Chr(10) & ChrW(0x2028)
    Local $sValue = "x" & Chr(13) & Chr(0)
    For $i = 0 To UBound($aTemplates) - 1
        Local $sScript = _WV2DOM_Fill($aTemplates[$i], $sSelector, $sValue)
        Local $iError = @error
        _SelfTestCheck($iError = 0, "template " & ($i + 1) & " fills without error")
        _SelfTestCheck(StringInStr($sScript, "__SELECTOR__") = 0 And StringInStr($sScript, "__ARG__") = 0, _
                "template " & ($i + 1) & " has no placeholder left")
        _SelfTestCheck(StringInStr($sScript, '"a\"b\\c\n\u2028"') > 0, _
                "template " & ($i + 1) & " holds the selector as a JSON string literal")
    Next
EndFunc   ; ==> _TestTemplates

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestClassify
; Description ...: _WV2DOM_Classify turns every result of a page script into a value or an error
; ===============================================================================================================================
Func _TestClassify()
    For $n = 1 To 8
        _SelfTestSame(_Classify(String($n)), "5/" & $n & "=0|", "the refusal " & $n & " arrives as 5/" & $n)
    Next

    Local $aCases[][2] = [ _
            ["true", "0/0=1|"], _
            ["false", "4/0=0|"], _
            ['"abc"', "0/0=1|abc"], _
            ['""', "0/0=1|"], _
            ['"a\nbA"', "0/0=1|a" & Chr(10) & "bA"], _
            ['{"s":"# is not a valid selector"}', "2/1=0|"], _
            ['{"e":"TypeError: x is null"}', "2/4=0|"], _
            ['{"s":"a\"b"}', "2/1=0|"], _
            ['{"e":"x"}', "2/4=0|"], _
            ["null", "2/3=0|"], _
            ["12", "2/3=0|"], _
            ["0", "2/3=0|"], _
            ["9", "2/3=0|"], _
            ["19", "2/3=0|"], _
            ["truex", "2/3=0|"], _
            ["{}", "2/3=0|"], _
            ['{"x":"y"}', "2/3=0|"], _
            ['{"s":5}', "2/3=0|"], _
            ['{"s":"unterminated}', "2/3=0|"], _
            ['{"e":"x"} tail', "2/3=0|"], _
            ['"unterminated', "2/3=0|"], _
            ['"ab"c"', "2/3=0|"], _
            ["", "2/3=0|"]]
    For $iCase = 0 To UBound($aCases) - 1
        _SelfTestSame(_Classify($aCases[$iCase][0]), $aCases[$iCase][1], _
                "result " & ($iCase + 1) & " must give " & $aCases[$iCase][1])
    Next
EndFunc   ; ==> _TestClassify

; #FUNCTION# ====================================================================================================================
; Name ..........: _Classify
; Description ...: Classify a result and return "@error/@extended=return value|value"
; Remarks .......: The value starts as "untouched": every line must show whether the
;                  classification wrote it or cleared it.
; ===============================================================================================================================
Func _Classify($sRaw)
    Local $sValue = "untouched"
    Local $iFound = _WV2DOM_Classify($sRaw, $sValue)
    Local $iError = @error
    Return $iError & "/" & @extended & "=" & $iFound & "|" & $sValue
EndFunc   ; ==> _Classify

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestInvalidInput
; Description ...: Broken input stops every public function before a script runs
; ===============================================================================================================================
Func _TestInvalidInput()
    Local $sSelector = "#a"
    Local $aTwo[2] = [1, 2]
    Local $aGrid[3][1] = [[1], [2], [3]]
    Local $aNoPointer[3] = [1, 2, "not a pointer"]
    Local $aPointer[3] = [1, 2, Ptr(1)]
    Local $aReturns[] = ["False", "False", "", "", "", "", "False", "False"]

    ; The pointer check comes first for all eight functions, then the selector check.
    ; Ptr(1) is never used: every call below stops before a script is sent to the page.
    For $iFunction = 0 To 7
        Local $sNothing = $aReturns[$iFunction]
        _SelfTestSame(_DomError($iFunction, 0, $sSelector), "1/1|" & $sNothing, _Case($iFunction, "no pointer"))
        _SelfTestSame(_DomError($iFunction, "text", $sSelector), "1/1|" & $sNothing, _Case($iFunction, "a text instead of a pointer"))
        _SelfTestSame(_DomError($iFunction, 12.5, $sSelector), "1/1|" & $sNothing, _Case($iFunction, "a number instead of a pointer"))
        _SelfTestSame(_DomError($iFunction, $aTwo, $sSelector), "1/1|" & $sNothing, _Case($iFunction, "an array of two"))
        _SelfTestSame(_DomError($iFunction, $aGrid, $sSelector), "1/1|" & $sNothing, _Case($iFunction, "a two-dimensional array"))
        _SelfTestSame(_DomError($iFunction, $aNoPointer, $sSelector), "1/1|" & $sNothing, _Case($iFunction, "an array without a pointer"))
        _SelfTestSame(_DomError($iFunction, $aPointer, ""), "1/2|" & $sNothing, _Case($iFunction, "an empty selector"))
        _SelfTestSame(_DomError($iFunction, Ptr(1), 0), "1/2|" & $sNothing, _Case($iFunction, "a number instead of a selector"))
    Next

    _SelfTestSame(_DomError(0, Ptr(1), $sSelector, "abc"), "1/3|False", _Case(0, "a text as timeout"))
    _SelfTestSame(_DomError(0, Ptr(1), $sSelector, -1), "1/3|False", _Case(0, "a negative timeout"))
    _SelfTestSame(_DomError(0, $aPointer, $sSelector, -1), "1/3|False", _Case(0, "a negative timeout behind a good array"))
    _SelfTestSame(_DomError(4, Ptr(1), $sSelector, ""), "1/4|", _Case(4, "an empty attribute name"))
    _SelfTestSame(_DomError(4, Ptr(1), $sSelector, 5), "1/4|", _Case(4, "a number as attribute name"))
    _SelfTestSame(_DomError(5, Ptr(1), $sSelector, ""), "1/4|", _Case(5, "an empty property name"))
    _SelfTestSame(_DomError(5, Ptr(1), $sSelector, 5), "1/4|", _Case(5, "a number as property name"))
    _SelfTestSame(_DomError(6, Ptr(1), $sSelector, $aTwo), "1/5|False", _Case(6, "an array as value"))
    _SelfTestSame(_DomError(6, Ptr(1), $sSelector, Default), "1/5|False", _Case(6, "the Default keyword as value"))
EndFunc   ; ==> _TestInvalidInput

; #FUNCTION# ====================================================================================================================
; Name ..........: _DomError
; Description ...: Call one of the eight public functions and return "@error/@extended|return value"
; Syntax ........: _DomError($iFunction, $vWebView2, $v1 [, $v2])
; ===============================================================================================================================
Func _DomError($iFunction, $vWebView2, $v1, $v2 = 0)
    Local $vResult = ""
    Switch $iFunction
        Case 0
            $vResult = _WebView2_WaitForElement($vWebView2, $v1, $v2)
        Case 1
            $vResult = _WebView2_ElementExists($vWebView2, $v1)
        Case 2
            $vResult = _WebView2_GetElementText($vWebView2, $v1)
        Case 3
            $vResult = _WebView2_GetElementValue($vWebView2, $v1)
        Case 4
            $vResult = _WebView2_GetElementAttribute($vWebView2, $v1, $v2)
        Case 5
            $vResult = _WebView2_GetElementProperty($vWebView2, $v1, $v2)
        Case 6
            $vResult = _WebView2_SetElementValue($vWebView2, $v1, $v2)
        Case 7
            $vResult = _WebView2_ClickElement($vWebView2, $v1)
    EndSwitch
    Local $iError = @error
    Local $iExtended = @extended
    Return $iError & "/" & $iExtended & "|" & $vResult
EndFunc   ; ==> _DomError

; #FUNCTION# ====================================================================================================================
; Name ..........: _Case
; Description ...: The name of a check: the function counts from 0 in the order of the #CURRENT# block
; ===============================================================================================================================
Func _Case($iFunction, $sWhat)
    Local $aNames[] = ["WaitForElement", "ElementExists", "GetElementText", "GetElementValue", "GetElementAttribute", _
            "GetElementProperty", "SetElementValue", "ClickElement"]
    Return $aNames[$iFunction] & ": " & $sWhat
EndFunc   ; ==> _Case

; ===============================================================================================================================
; End of DomSelfTest.au3
; ===============================================================================================================================
