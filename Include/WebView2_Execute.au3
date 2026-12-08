#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Execute
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Script execution (ICoreWebView2::ExecuteScript)
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Every function that talks to a page goes through here. All calls share one completion
; handler, so a script that times out leaves an answer behind that would otherwise be
; taken for the result of the next call. Scripts that label their result can ask for the
; labelled answer with _WV2EXE_ExecuteScriptMatching; a foreign answer is dropped.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_ExecuteScript
; _WebView2_ExecuteScriptAsync
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ExecuteScript
; Description ...: Execute JavaScript code and return result (synchronous)
; Syntax ........: _WebView2_ExecuteScript($pWebView2, $sScript, [$iTimeout = 5000])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sScript   - JavaScript code to execute
;                  $iTimeout  - [optional] Timeout in milliseconds. Default is 5000.
; Return values .: Success - JSON result string
;                  Failure - Empty string and sets @error
; Author ........: Ralle1976
; Remarks .......: Text results are JSON string literals including the quotes; decode
;                  them with _WebView2_JsonUnquote. A script that returns undefined or
;                  throws yields "null". If a call times out, the script still runs and
;                  its answer arrives later. The next call returns that late answer as
;                  its own result when the late answer gets there while that call waits
;                  and before its own answer. Avoid long-running scripts, or use the
;                  page interaction functions of WebView2_Dom.au3, which are safe
;                  against this.
;                  A result is cut at 16 777 216 characters. A result that holds an
;                  unpaired surrogate never arrives; the call ends with error 4.
; ===============================================================================================================================
Func _WebView2_ExecuteScript($pWebView2, $sScript, $iTimeout = 5000)
    _WV2EXE_Start($pWebView2, $sScript, 0)
    If @error Then Return SetError(@error, @extended, "")

    ; Wait for result
    Local $sResult = _WV2CB_WaitForScript($iTimeout)
    If @error Then Return SetError(4, 0, "")

    Return $sResult
EndFunc   ; ==> _WebView2_ExecuteScript

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ExecuteScriptAsync
; Description ...: Execute JavaScript code asynchronously (returns before the page runs it)
; Syntax ........: _WebView2_ExecuteScriptAsync($pWebView2, $sScript, [$fCallback = 0])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sScript   - JavaScript code to execute
;                  $fCallback - [optional] Unused. The parameter exists for compatibility;
;                               the function never calls it.
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; Remarks .......: The script is handed to the WebView2 and the function returns at once.
;                  No result is collected. To read a result, use _WebView2_ExecuteScript.
; ===============================================================================================================================
Func _WebView2_ExecuteScriptAsync($pWebView2, $sScript, $fCallback = 0)
    _WV2EXE_Start($pWebView2, $sScript, $fCallback)
    If @error Then Return SetError(@error, @extended, False)

    Return True
EndFunc   ; ==> _WebView2_ExecuteScriptAsync

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EXE_Start
; Description ...: Internal: hand a script to the WebView2 and return before it runs
; Syntax ........: _WV2EXE_Start($pWebView2, $sScript, $fCallback)
; Return values .: Success - The ICoreWebView2 pointer and sets @error = 0
;                  Failure - 0 and sets @error: 1 no WebView2, 2 no handler, 3 ExecuteScript failed
; ===============================================================================================================================
Func _WV2EXE_Start($pWebView2, $sScript, $fCallback)
    ; Handle array input
    If IsArray($pWebView2) Then $pWebView2 = $pWebView2[2]
    If $pWebView2 = 0 Then Return SetError(1, 0, 0)

    ; Create script handler
    Local $pHandler = _WV2CB_CreateExecuteScriptHandler($fCallback)
    If $pHandler = 0 Then Return SetError(2, 0, 0)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; ExecuteScript is at index 29
    Local $pExecuteScript = DllStructGetData($tMethods, 1, 30)

    ; Reset script complete flag
    $__g_bWV2_ScriptComplete = False

    ; Call ExecuteScript(script, handler)
    Local $aResult = DllCallAddress("long", $pExecuteScript, "ptr", $pWebView2, "wstr", $sScript, "ptr", $pHandler)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(3, $aResult[0], 0)
    EndIf

    Return SetError(0, 0, $pWebView2)
EndFunc   ; ==> _WV2EXE_Start

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EXE_ExecuteScriptMatching
; Description ...: Internal: like _WebView2_ExecuteScript, but waits for a result that starts with $sPrefix
; Syntax ........: _WV2EXE_ExecuteScriptMatching($pWebView2, $sScript, $sPrefix, [$iTimeout = 5000])
; Return values .: Success - The result that carries the prefix
;                  Failure - Empty string and sets @error: 1 to 3 see _WV2EXE_Start, 4 timeout
; Remarks .......: The answer to a script that timed out earlier arrives while this call
;                  waits. It does not carry the prefix, so it is dropped and the wait goes
;                  on until the own answer or the timeout. $iTimeout bounds the whole wait.
; ===============================================================================================================================
Func _WV2EXE_ExecuteScriptMatching($pWebView2, $sScript, $sPrefix, $iTimeout = 5000)
    Local $pWebView = _WV2EXE_Start($pWebView2, $sScript, 0)
    If @error Then Return SetError(@error, @extended, "")

    Local $hTimer = TimerInit()
    While 1
        Local $sResult = _WV2CB_WaitForScript(Int($iTimeout - TimerDiff($hTimer)))
        If @error Then Return SetError(4, 0, "")
        ; A failed completion has no result text; it is never the answer to a labelled script
        If $sResult == "" Then Return ""
        If StringLeft($sResult, StringLen($sPrefix)) = $sPrefix Then Return $sResult

        ; The answer to a script that timed out earlier: drop it and keep waiting. Its
        ; text is page content, so it is not printed.
        $__g_bWV2_ScriptComplete = False
        ConsoleWrite("[WebView2] Dropped the late result of a script that timed out" & @CRLF)
    WEnd
EndFunc   ; ==> _WV2EXE_ExecuteScriptMatching

; ===============================================================================================================================
; End of WebView2_Execute.au3
; ===============================================================================================================================
