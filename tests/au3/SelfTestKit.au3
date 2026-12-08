#include-once

; #INDEX# =======================================================================================================================
; Title .........: SelfTestKit
; Description ...: Counting, comparing and reporting for the AutoIt self-tests
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A self-test ends with Exit _SelfTestDone("<name>"): that prints the summary and the
; line scripts/run_checks.py looks for, and returns the exit code.
;
; A failed check names its case and the position of the difference, never the text:
; the texts under test are hostile on purpose, and a check must not put them on the
; console.
; ===============================================================================================================================

Global $__g_iStPass = 0
Global $__g_iStFail = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _SelfTestCheck
; Description ...: Count one condition
; Syntax ........: _SelfTestCheck($bCondition, $sCase)
; ===============================================================================================================================
Func _SelfTestCheck($bCondition, $sCase)
    If $bCondition Then
        $__g_iStPass += 1
    Else
        _SelfTestFail($sCase, "condition is false")
    EndIf
EndFunc   ; ==> _SelfTestCheck

; #FUNCTION# ====================================================================================================================
; Name ..........: _SelfTestSame
; Description ...: Count one text comparison
; Remarks .......: Compares code unit by code unit, so a NUL in the text does not end
;                  the comparison and a lone surrogate is told apart from another one.
; ===============================================================================================================================
Func _SelfTestSame($sActual, $sExpected, $sCase)
    Local $iLen = StringLen($sActual)
    If $iLen <> StringLen($sExpected) Then
        _SelfTestFail($sCase, "lengths " & $iLen & " and " & StringLen($sExpected))
        Return
    EndIf

    Local $i = 1
    While $i <= $iLen
        If AscW(StringMid($sActual, $i, 1)) <> AscW(StringMid($sExpected, $i, 1)) Then ExitLoop
        $i += 1
    WEnd
    If $i > $iLen Then
        $__g_iStPass += 1
    Else
        _SelfTestFail($sCase, "different at position " & $i)
    EndIf
EndFunc   ; ==> _SelfTestSame

; #FUNCTION# ====================================================================================================================
; Name ..........: _SelfTestFail
; Description ...: Count one failure and print it
; ===============================================================================================================================
Func _SelfTestFail($sCase, $sDetail)
    $__g_iStFail += 1
    ConsoleWrite("FAIL  " & $sCase & " (" & $sDetail & ")" & @CRLF)
EndFunc   ; ==> _SelfTestFail

; #FUNCTION# ====================================================================================================================
; Name ..........: _SelfTestDone
; Description ...: Print the summary; returns the exit code of the self-test
; Remarks .......: A self-test that ran no check has proved nothing and fails.
; ===============================================================================================================================
Func _SelfTestDone($sName)
    ConsoleWrite("[" & $sName & "] " & $__g_iStPass & " passed, " & $__g_iStFail & " failed" & @CRLF)
    If $__g_iStFail = 0 And $__g_iStPass > 0 Then
        ConsoleWrite("RESULT: ALL CHECKS PASSED" & @CRLF)
        Return 0
    EndIf
    If $__g_iStFail = 0 Then
        ConsoleWrite("RESULT: NO CHECK RAN" & @CRLF)
    Else
        ConsoleWrite("RESULT: " & $__g_iStFail & " CHECK(S) FAILED" & @CRLF)
    EndIf
    ; Windows keeps 8 bits of an exit code: 256 failures must not read as success
    If $__g_iStFail > 255 Then Return 1
    Return $__g_iStFail
EndFunc   ; ==> _SelfTestDone

; ===============================================================================================================================
; End of SelfTestKit.au3
; ===============================================================================================================================
