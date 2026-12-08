#include <String.au3>
#include "..\..\Include\WebView2_Json.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: JsonSelfTest
; Description ...: Self-test of the JSON string literals (Include/WebView2_Json.au3)
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Runs the three functions for real. tests/lib/js-bridge-tests.js only reads their
; source, and the page interaction tests run in a browser: this is the only place
; where escaping, decoding and the position of a defect are measured.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/JsonSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

_TestEscape()
_TestDecode()
_TestDefects()
_TestRoundTrip()
_TestSpeed()
Exit _SelfTestDone("json-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestEscape
; Description ...: _WebView2_JsonEscape and _WebView2_JsonQuote
; ===============================================================================================================================
Func _TestEscape()
    ; JSON forbids every control character below U+0020: each one gets its short or \u form
    For $i = 0 To 31
        Local $sExpected = "a\u" & Hex($i, 4) & "b"
        Switch $i
            Case 8
                $sExpected = "a\bb"
            Case 9
                $sExpected = "a\tb"
            Case 10
                $sExpected = "a\nb"
            Case 12
                $sExpected = "a\fb"
            Case 13
                $sExpected = "a\rb"
        EndSwitch
        _SelfTestSame(_WebView2_JsonEscape("a" & Chr($i) & "b"), $sExpected, "control character " & $i & " is escaped")
    Next

    _SelfTestSame(_WebView2_JsonEscape("a\b"), "a\\b", "a backslash is doubled")
    _SelfTestSame(_WebView2_JsonEscape('a"b'), 'a\"b', "a double quote is escaped")
    _SelfTestSame(_WebView2_JsonEscape("a'b"), "a'b", "a single quote stays")
    _SelfTestSame(_WebView2_JsonEscape("a/b"), "a/b", "a slash stays")
    _SelfTestSame(_WebView2_JsonEscape("a" & ChrW(0x2028) & ChrW(0x2029) & "b"), "a\u2028\u2029b", _
            "the line separators are escaped")
    Local $sRest = "a" & ChrW(0x7F) & ChrW(0xE9) & ChrW(0xD83D) & ChrW(0xDE00) & " z"
    _SelfTestSame(_WebView2_JsonEscape($sRest), $sRest, "everything else stays as it is")
    _SelfTestSame(_WebView2_JsonEscape(""), "", "empty text stays empty")
    _SelfTestSame(_WebView2_JsonEscape(12.5), "12.5", "a number is escaped as its text")
    _SelfTestSame(_WebView2_JsonQuote("a" & Chr(10) & 'b'), '"a\nb"', "JsonQuote wraps the escaped text in quotes")
EndFunc   ; ==> _TestEscape

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDecode
; Description ...: _WebView2_JsonUnquote with well-formed literals
; ===============================================================================================================================
Func _TestDecode()
    _SelfTestSame(_WebView2_JsonUnquote('""'), "", "an empty literal")
    _SelfTestSame(_WebView2_JsonUnquote('"abc"'), "abc", "plain text")
    _SelfTestSame(_WebView2_JsonUnquote('"\""'), '"', "an escaped double quote")
    _SelfTestSame(_WebView2_JsonUnquote('"\\"'), "\", "an escaped backslash")
    _SelfTestSame(_WebView2_JsonUnquote('"\/"'), "/", "an escaped slash")
    _SelfTestSame(_WebView2_JsonUnquote('"\b\f\n\r\t"'), Chr(8) & Chr(12) & Chr(10) & Chr(13) & Chr(9), _
            "the short escapes")
    _SelfTestSame(_WebView2_JsonUnquote('"\u0041"'), "A", "four upper case hex digits")
    _SelfTestSame(_WebView2_JsonUnquote('"\u00e9"'), ChrW(0xE9), "lower case hex digits")
    _SelfTestSame(_WebView2_JsonUnquote('"\uD83D\uDE00"'), ChrW(0xD83D) & ChrW(0xDE00), "a surrogate pair")
    _SelfTestSame(_WebView2_JsonUnquote('"\u0000"'), Chr(0), "NUL")
    _SelfTestSame(_WebView2_JsonUnquote('"pre\\post\"x\ty\u0042"'), "pre" & "\" & "post" & '"' & "x" & Chr(9) & "yB", _
            "escapes between text")
    _SelfTestSame(_WebView2_JsonUnquote('"a\\"'), "a\", "a backslash before the closing quote")
EndFunc   ; ==> _TestDecode

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestDefects
; Description ...: Every broken literal names the position of its first defect
; Remarks .......: The position counts from 1 in the literal itself, quotes included.
; ===============================================================================================================================
Func _TestDefects()
    Local $aCases[][2] = [ _
            ["", "1/1"], _
            ["abc", "1/1"], _
            ["null", "1/1"], _
            ["12", "1/1"], _
            ["true", "1/1"], _
            ['"abc', "1/5"], _
            ['"ab"c"', "1/4"], _
            ['"ab""', "1/4"], _
            ['"a\qb"', "1/4"], _
            ['"a\"', "1/4"], _
            ['"\N"', "1/3"], _
            ['"\u"', "1/4"], _
            ['"\u1"', "1/5"], _
            ['"\u12"', "1/6"], _
            ['"\u12G4"', "1/6"]]
    For $iCase = 0 To UBound($aCases) - 1
        _SelfTestSame(_JsonError($aCases[$iCase][0]), $aCases[$iCase][1], _
                "defect " & ($iCase + 1) & " must give " & $aCases[$iCase][1])
    Next

    ; StringIsXDigit accepts fullwidth digits; a literal must not
    _SelfTestSame(_JsonError('"\u' & ChrW(0xFF12) & '23"'), "1/4", "a fullwidth digit as the first hex digit")
    _SelfTestSame(_JsonError('"\u1' & ChrW(0xFF12) & '23"'), "1/5", "a fullwidth digit as the second hex digit")
    _SelfTestSame(_JsonError('"abc"'), "0/0", "a well-formed literal gives no error")
EndFunc   ; ==> _TestDefects

; #FUNCTION# ====================================================================================================================
; Name ..........: _JsonError
; Description ...: Decode a literal and return "@error/@extended" of the call
; ===============================================================================================================================
Func _JsonError($sJson)
    Local $sValue = _WebView2_JsonUnquote($sJson)
    Local $iError = @error
    Local $iExtended = @extended
    If $iError Then _SelfTestSame($sValue, "", "a defect leaves no value")
    Return $iError & "/" & $iExtended
EndFunc   ; ==> _JsonError

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestRoundTrip
; Description ...: Quote and unquote give back the text
; ===============================================================================================================================
Func _TestRoundTrip()
    Local $sHostile = "plain " & ChrW(0xC4) & ChrW(0xF6) & ChrW(0xDF) & ' "double" ' & "'single'" & _
            " back\slash " & @CRLF & Chr(8) & Chr(9) & Chr(12) & Chr(0) & Chr(1) & Chr(31) & ChrW(0x7F) & _
            ChrW(0x2028) & ChrW(0x2029) & " " & ChrW(0xD83D) & ChrW(0xDE00) & " end"
    Local $sBack = _WebView2_JsonUnquote(_WebView2_JsonQuote($sHostile))
    Local $iError = @error
    _SelfTestCheck($iError = 0, "the round trip of hostile text ends without error")
    _SelfTestSame($sBack, $sHostile, "the round trip of hostile text returns the text")
EndFunc   ; ==> _TestRoundTrip

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestSpeed
; Description ...: A long page text decodes quickly
; ===============================================================================================================================
Func _TestSpeed()
    ; 10 000 lines with CRLF make 20 000 escape sequences
    Local $sText = _StringRepeat("ab" & @CRLF, 10000)
    Local $sJson = _WebView2_JsonQuote($sText)
    Local $sCounted = StringReplace($sJson, "\", "\", 0, 1)
    Local $iEscapes = @extended
    _SelfTestCheck($iEscapes = 20000, "the speed sample holds 20 000 escape sequences (" & $iEscapes & ")")

    Local $hTimer = TimerInit()
    Local $sBack = _WebView2_JsonUnquote($sJson)
    Local $iError = @error
    Local $fMilliseconds = TimerDiff($hTimer)
    ConsoleWrite("[json-selftest] " & $iEscapes & " escape sequences decoded in " & Round($fMilliseconds) & " ms" & @CRLF)
    _SelfTestCheck($iError = 0 And $fMilliseconds < 1000, _
            "20 000 escape sequences decode in under a second (" & Round($fMilliseconds) & " ms)")
    _SelfTestSame($sBack, $sText, "the speed sample decodes correctly")
EndFunc   ; ==> _TestSpeed

; ===============================================================================================================================
; End of JsonSelfTest.au3
; ===============================================================================================================================
