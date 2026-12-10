#include-once

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Reentrancy
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: The counter of the handlers that run user code, and the refusal of a waiting script call from inside one
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A waiting script call pumps messages until its answer arrives, and the answer can
; only arrive after the callback that made the call has returned. From inside a
; callback of the UDF such a call therefore ran into its timeout: 1002 to 1007 ms
; for a limit of 1000 ms, measured in the script callback and in the message callback.
;
; Every handler of the UDF that calls user code goes through _WV2RE_Call. It raises a
; counter for the time of the call and hands on what Call() answers: the return value,
; @error and @extended. The counter is a depth and not a flag: a callback that pumps
; messages itself runs other handlers inside it, and those are inside a callback too.
;
; _WebView2_ExecuteScript and the page functions of WebView2_Dom.au3 ask _WV2RE_Refused
; before they open a request. Inside a callback they answer error 4 with
; @extended = 0x80010001 (RPC_E_CALL_REJECTED) at once, and the process gets one
; console line: the first refusal writes it, the ones after it stay silent.
;
; ===============================================================================================================================

; How many handlers that run user code are on the stack
Global $__g_iWV2RE_Depth = 0
; How many console lines this module wrote: the first refusal writes one, the ones
; after it stay silent
Global $__g_iWV2RE_Lines = 0

Global Const $WV2RE_REFUSED = 0x80010001   ; RPC_E_CALL_REJECTED

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2RE_Refused
; Description ...: Internal: is this a waiting script call from inside a callback of the UDF?
; Return values .: True and sets @error = 4 with @extended = 0x80010001 inside a callback;
;                  False with both macros at 0 outside every callback
; Remarks .......: Ask before a request is opened: a refused call must not leave a
;                  request behind whose answer reaches nobody.
; ===============================================================================================================================
Func _WV2RE_Refused()
    If $__g_iWV2RE_Depth = 0 Then Return SetError(0, 0, False)
    If $__g_iWV2RE_Lines = 0 Then
        $__g_iWV2RE_Lines += 1
        ConsoleWrite("[WebView2] A waiting script call was refused: it came from inside a callback, where no answer can arrive (@error = 4, @extended = 0x80010001)" & @CRLF)
    EndIf
    Return SetError(4, $WV2RE_REFUSED, True)
EndFunc   ; ==> _WV2RE_Refused

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2RE_Call
; Description ...: Internal: call user code from a handler of the UDF, counted
; Syntax ........: _WV2RE_Call($vCallback, $iArgs, $vArg1 [, $vArg2 [, $vArg3 [, $vArg4]]])
; Parameters ....: $vCallback - the function: its name or a reference to it
;                  $iArgs     - how many of the four arguments the callback takes, 1 to 4
; Return values .: What Call() answers for the callback: its return value with the
;                  @error and @extended it set, or 0 with @error = 0xDEAD and
;                  @extended = 0xBEEF when the signature does not fit or $iArgs is
;                  not 1 to 4. The counter stands where it stood before the call.
; Remarks .......: The switch keeps the number of arguments a number, so a handler
;                  changes one line when it comes here. EndSwitch does not reset the
;                  macros (measured on both interpreters), and they are read before
;                  anything else can.
; ===============================================================================================================================
Func _WV2RE_Call($vCallback, $iArgs, $vArg1 = 0, $vArg2 = 0, $vArg3 = 0, $vArg4 = 0)
    If $iArgs < 1 Or $iArgs > 4 Then Return SetError(0xDEAD, 0xBEEF, 0)
    $__g_iWV2RE_Depth += 1
    Local $vAnswer = 0
    Switch $iArgs
        Case 1
            $vAnswer = Call($vCallback, $vArg1)
        Case 2
            $vAnswer = Call($vCallback, $vArg1, $vArg2)
        Case 3
            $vAnswer = Call($vCallback, $vArg1, $vArg2, $vArg3)
        Case Else
            $vAnswer = Call($vCallback, $vArg1, $vArg2, $vArg3, $vArg4)
    EndSwitch
    Local $iError = @error, $iExtended = @extended
    $__g_iWV2RE_Depth -= 1
    Return SetError($iError, $iExtended, $vAnswer)
EndFunc   ; ==> _WV2RE_Call

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2RE_CallFewer
; Description ...: Internal: like _WV2RE_Call, and a callback with one argument less still runs
; Syntax ........: _WV2RE_CallFewer($vCallback, $iArgs, $vArg1, $vArg2 [, $vArg3 [, $vArg4]])
; Return values .: What Call() answers for the callback. @extended = 1 when the callback
;                  ran with $iArgs - 1 arguments, 0 when it ran with all of them.
;                  0 with @error = 0xDEAD and @extended = 0xBEEF when neither count fits.
; Remarks .......: Call() answers a signature that does not fit with 0xDEAD/0xBEEF and
;                  runs nothing, so the second call has no side effect. An error the
;                  callback set itself belongs to its answer and is handed on as it is.
; ===============================================================================================================================
Func _WV2RE_CallFewer($vCallback, $iArgs, $vArg1, $vArg2, $vArg3 = 0, $vArg4 = 0)
    Local $vAnswer = _WV2RE_Call($vCallback, $iArgs, $vArg1, $vArg2, $vArg3, $vArg4)
    Local $iError = @error, $iExtended = @extended
    ; Only the signature error means that nothing ran
    If $iError <> 0xDEAD Or $iExtended <> 0xBEEF Then Return SetError($iError, $iExtended, $vAnswer)
    ; A callback from before the last argument existed
    $vAnswer = _WV2RE_Call($vCallback, $iArgs - 1, $vArg1, $vArg2, $vArg3)
    $iError = @error
    $iExtended = @extended
    If $iError = 0xDEAD And $iExtended = 0xBEEF Then Return SetError($iError, $iExtended, $vAnswer)
    Return SetError($iError, 1, $vAnswer)
EndFunc   ; ==> _WV2RE_CallFewer

; ===============================================================================================================================
; End of WebView2_Reentrancy.au3
; ===============================================================================================================================
