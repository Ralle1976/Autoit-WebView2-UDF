#include-once

; #INDEX# =======================================================================================================================
; Title .........: PageInteraction_ProofKit (support file of Example_PageInteraction.au3)
; Description ...: The report kit of the proof: counting, comparing and describing
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The kit knows nothing about the page. Every line it reports
; goes to the function whose name was handed to _PageInteraction_RunProof.
;
; A failure line names the check, the error codes and the place of the difference,
; never the text itself: the report must not carry page content.
; ===============================================================================================================================

Global $g_sProofSink = ""
Global $g_iProofFailed = 0
Global $g_iProofPassed = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofCheck
; Description ...: Compares the return value and the macros of one call with what is expected
; Syntax ........: _ProofCheck($sName, $bGot, $iError, $iExtended, $bWant, $iWantError [, $iWantExtended])
; Remarks .......: The call is passed inline: AutoIt reads the arguments from left to
;                  right, so @error and @extended are read right after the call.
; ===============================================================================================================================
Func _ProofCheck($sName, $bGot, $iError, $iExtended, $bWant, $iWantError, $iWantExtended = 0)
    If _ProofSame($bGot, $bWant) And $iError = $iWantError And $iExtended = $iWantExtended Then
        _ProofPass("PASS " & $sName)
    Else
        _ProofPass("FAIL " & $sName & " - got error " & $iError & "/" & $iExtended & " and " & _ProofShown($bGot, $bWant) & _
                ", want " & $iWantError & "/" & $iWantExtended & " and " & _ProofShown($bWant, $bGot), False)
    EndIf
EndFunc   ; ==> _ProofCheck

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofFact
; Description ...: Reports a fact that was measured around a call
; ===============================================================================================================================
Func _ProofFact($sName, $bOk, $sDetail = "")
    Local $sLine = $sName & ($sDetail <> "" ? " - " & $sDetail : "")
    _ProofPass(($bOk ? "PASS " : "FAIL ") & $sLine, $bOk)
EndFunc   ; ==> _ProofFact

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofMeasure
; Description ...: Reports a duration in milliseconds and whether it lies in its window
; ===============================================================================================================================
Func _ProofMeasure($sName, $bOk, $iMs)
    _ProofFact($sName & " (" & Int($iMs) & " ms)", $bOk)
EndFunc   ; ==> _ProofMeasure

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofSection
; Description ...: Names the group of checks that follows; it becomes the step line of the example window
; ===============================================================================================================================
Func _ProofSection($sTitle)
    _ProofLine("--- " & $sTitle & " ---")
EndFunc   ; ==> _ProofSection

Func _ProofInfo($sText)
    _ProofLine("INFO " & $sText)
EndFunc   ; ==> _ProofInfo

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofSame
; Description ...: Two values are the same when they are of the same kind (text or True/False) and equal
; Remarks .......: An empty string is not False, and the number 1 is not True.
; ===============================================================================================================================
Func _ProofSame($bGot, $bWant)
    If IsBool($bGot) <> IsBool($bWant) Then Return False
    Return $bGot == $bWant
EndFunc   ; ==> _ProofSame

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofShown
; Description ...: Describes a value for a failure line: its length and the place of the difference, never the text
; ===============================================================================================================================
Func _ProofShown($bGot, $bWant)
    If IsString($bGot) Then
        If Not IsString($bWant) Then Return "a string of " & StringLen($bGot) & " characters"
        Return "a string of " & StringLen($bGot) & " characters, difference at " & _ProofFirstDiff($bGot, $bWant)
    EndIf
    If IsBool($bGot) Then Return ($bGot ? "True" : "False")
    Return VarGetType($bGot)
EndFunc   ; ==> _ProofShown

Func _ProofFirstDiff($sA, $sB)
    Local $iMax = StringLen($sA)
    If StringLen($sB) < $iMax Then $iMax = StringLen($sB)
    Local $i
    For $i = 1 To $iMax
        If StringMid($sA, $i, 1) <> StringMid($sB, $i, 1) Then Return $i
    Next
    Return $iMax + 1
EndFunc   ; ==> _ProofFirstDiff

Func _ProofSetError()
    Return SetError(5, 7, 0)
EndFunc   ; ==> _ProofSetError

; Counts and hands the line to the sink
Func _ProofPass($sLine, $bOk = True)
    If $bOk Then
        $g_iProofPassed += 1
    Else
        $g_iProofFailed += 1
    EndIf
    _ProofLine($sLine)
EndFunc   ; ==> _ProofPass

Func _ProofLine($sLine)
    Call($g_sProofSink, $sLine)
EndFunc   ; ==> _ProofLine

; ===============================================================================================================================
; End of PageInteraction_ProofKit.au3
; ===============================================================================================================================
