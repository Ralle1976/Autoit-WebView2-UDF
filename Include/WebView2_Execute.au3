#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Events.au3"
#include "WebView2_ScriptQueue.au3"
#include "WebView2_Reentrancy.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Execute
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Script execution (ICoreWebView2::ExecuteScript)
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Every function that talks to a page goes through here. Each call gets its own
; completion handler and its own row in the queue of WebView2_ScriptQueue.au3, so the
; answer of a script can only reach the call that started it: a script that ran out of
; time answers late into its own row, which nobody reads any more.
;
; A waiting call from inside a callback of the UDF is refused before it opens a request
; (WebView2_Reentrancy.au3): no answer can arrive there.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_ExecuteScript
; _WebView2_ExecuteScriptAsync
; ===============================================================================================================================
;
; The two functions of this module are listed above. The helpers below start with
; _WV2EXE and stay internal.
;

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ExecuteScript
; Description ...: Execute JavaScript code and return result (synchronous)
; Syntax ........: _WebView2_ExecuteScript($pWebView2, $sScript, [$iTimeout = 5000])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sScript   - JavaScript code to execute
;                  $iTimeout  - [optional] Timeout in milliseconds. Default is 5000.
; Return values .: Success - JSON result string
;                  Failure - Empty string and sets @error:
;                  |1 - no WebView2, 2 - the handler could not be created, 3 - ExecuteScript failed
;                  |4 - no result: the timeout ran out (@extended = 0), the completion
;                  |    reported a failure (@extended = the HRESULT it reported), or the
;                  |    call came from inside a callback of the UDF and was refused at
;                  |    once (@extended = 0x80010001, RPC_E_CALL_REJECTED)
; Author ........: Ralle1976
; Remarks .......: Text results are JSON string literals including the quotes; decode
;                  them with _WebView2_JsonUnquote. A script that returns undefined or
;                  throws yields "null". If a call times out, the script still runs;
;                  its answer arrives later and reaches nobody. The next call waits for
;                  its own answer, so a late answer can never be mistaken for the result
;                  of another script. _WebView2_ScriptQueuePending counts the request as
;                  open until its answer has arrived.
;                  A result is cut at 16 777 216 characters. A result that holds an
;                  unpaired surrogate never arrives; the call ends with error 4.
;                  No answer can arrive while a callback of the UDF is running: from
;                  inside one this function and the page functions of WebView2_Dom.au3
;                  answer error 4 at once, and the process gets one console line. What
;                  a callback wants from the page it gets from an event instead;
;                  _WebView2_ExecuteScriptAsync is not refused, but its answer arrives
;                  after the callback has returned.
; ===============================================================================================================================
Func _WebView2_ExecuteScript($pWebView2, $sScript, $iTimeout = 5000)
    ; Refused before a request is opened: nobody could read its answer
    If _WV2RE_Refused() Then Return SetError(4, @extended, "")
    Local $iId = _WV2EXE_Start($pWebView2, $sScript, 0)
    If @error Then Return SetError(@error, @extended, "")

    Local $sResult = _WV2SQ_Wait($iId, $iTimeout)
    ; The wait answers 2 for a timeout and 3 for a completion that failed; both are
    ; "no result", and the HRESULT of the second one is worth keeping.
    Local $iError = @error, $iExtended = @extended
    If $iError Then Return SetError(4, $iExtended, "")
    Return SetError(0, 0, $sResult)
EndFunc   ; ==> _WebView2_ExecuteScript

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ExecuteScriptAsync
; Description ...: Execute JavaScript code asynchronously (returns before the page runs it)
; Syntax ........: _WebView2_ExecuteScriptAsync($pWebView2, $sScript, [$fCallback = 0])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sScript   - JavaScript code to execute
;                  $fCallback - [optional] The function that gets the answer:
;                               YourFunc($sResult, $bSuccess). 0 (default) collects no answer.
; Return values .: Success - True
;                  Failure - False and sets @error:
;                  |1 - no WebView2, 2 - the handler could not be created, 3 - ExecuteScript failed
;                  |4 - $fCallback is neither 0 nor a function
; Author ........: Ralle1976
; Remarks .......: The script is handed to the WebView2 and the function returns at once.
;                  The answer arrives without the script doing anything: AutoIt
;                  dispatches the messages in Sleep and between its statements. It does
;                  not arrive while the script stays inside a native call, and not for
;                  a control that closes before the answer. The callback runs on the UI
;                  thread inside the completion handler: keep it short and do not call
;                  WebView2 functions inside it. A waiting script call from inside the
;                  callback is refused at once (error 4, @extended = 0x80010001);
;                  this function itself is not refused there. Without a callback the
;                  answer is dropped as soon as it arrives.
; ===============================================================================================================================
Func _WebView2_ExecuteScriptAsync($pWebView2, $sScript, $fCallback = 0)
    ; 0 means "no callback". A name, a reference and everything else has to pass the
    ; guard: a text that is no function name compares equal to 0 in AutoIt, so the
    ; number is checked for its type first.
    Local $bNoCallback = IsNumber($fCallback) And $fCallback = 0
    If Not $bNoCallback And Not _WV2EV_IsCallback($fCallback) Then Return SetError(4, 0, False)

    Local $iId = _WV2EXE_Start($pWebView2, $sScript, $fCallback, Not $bNoCallback)
    If @error Then Return SetError(@error, @extended, False)

    Return True
EndFunc   ; ==> _WebView2_ExecuteScriptAsync

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EXE_Start
; Description ...: Internal: open a request, hand the script to the WebView2 and return before it runs
; Syntax ........: _WV2EXE_Start($pWebView2, $sScript, $fCallback [, $bRead = True])
; Parameters ....: $bRead - [optional] False when nobody reads the answer
; Return values .: Success - the number of the request in the queue and sets @error = 0
;                  Failure - 0 and sets @error: 1 no WebView2, 2 no handler, 3 ExecuteScript failed
; ===============================================================================================================================
Func _WV2EXE_Start($pWebView2, $sScript, $fCallback, $bRead = True)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, 0)

    ; One request and one handler object per call: the answer of this script can only
    ; reach this request. The request carries the WebView2, so that closing that one
    ; is told apart from closing another.
    Local $iId = _WV2SQ_New($fCallback, $pWebView2, $bRead)
    If @error Then Return SetError(2, 0, 0)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; ExecuteScript is at index 29
    Local $pExecuteScript = DllStructGetData($tMethods, 1, 30)

    ; Call ExecuteScript(script, handler)
    Local $aResult = DllCallAddress("long", $pExecuteScript, "ptr", $pWebView2, "wstr", $sScript, "ptr", _WV2SQ_Handler($iId))
    If @error Or $aResult[0] <> $WV2_S_OK Then
        ; The runtime never took the handler, so its object can go at once
        _WV2SQ_Drop($iId)
        Return SetError(3, $aResult[0], 0)
    EndIf

    Return SetError(0, 0, $iId)
EndFunc   ; ==> _WV2EXE_Start

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EXE_ExecuteScriptMatching
; Description ...: Internal: like _WebView2_ExecuteScript, but the result has to start with $sPrefix
; Syntax ........: _WV2EXE_ExecuteScriptMatching($pWebView2, $sScript, $sPrefix, [$iTimeout = 5000])
; Return values .: Success - The result that carries the prefix
;                  Failure - Empty string and sets @error: 1 to 3 see _WV2EXE_Start,
;                  4 no result (see _WebView2_ExecuteScript), 5 the answer does not carry the prefix
; Remarks .......: The queue already keeps the answer of an earlier script away from
;                  this call. The prefix is the second line of defence: the scripts of
;                  WebView2_Dom.au3 label their result, and an answer without the label
;                  is not theirs.
; ===============================================================================================================================
Func _WV2EXE_ExecuteScriptMatching($pWebView2, $sScript, $sPrefix, $iTimeout = 5000)
    If _WV2RE_Refused() Then Return SetError(4, @extended, "")
    Local $iId = _WV2EXE_Start($pWebView2, $sScript, 0)
    If @error Then Return SetError(@error, @extended, "")

    Local $sResult = _WV2SQ_Wait($iId, $iTimeout)
    Local $iError = @error, $iExtended = @extended
    If $iError Then Return SetError(4, $iExtended, "")

    If StringLeft($sResult, StringLen($sPrefix)) <> $sPrefix Then Return SetError(5, 0, "")
    Return SetError(0, 0, $sResult)
EndFunc   ; ==> _WV2EXE_ExecuteScriptMatching

; ===============================================================================================================================
; End of WebView2_Execute.au3
; ===============================================================================================================================
