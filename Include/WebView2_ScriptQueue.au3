#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_ScriptQueue
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: One completion handler per ExecuteScript call and the queue of their answers
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; ICoreWebView2::ExecuteScript takes a completion handler and calls it when the page has
; run the script. A handler that answers late must not be mistaken for the answer of the
; next call, so every call gets its own handler object, and that object carries the
; number of its request:
;
;     the object   ptr vtable; uint request number
;     Invoke       reads the number from the pointer the runtime passes back
;
; The answer of a script can therefore only reach the row of the call that started it.
; A script that ran out of time keeps its row: the late answer fills that row, which
; nobody reads any more, and the next call waits for its own row. A row lives until its
; answer has arrived - the runtime still holds the pointer of the handler object, so a
; row that is dropped early would hand the runtime a freed object.
;
; The handler object is not the one of the helper DLL: the AutoIt callback reads the
; whole result text itself, while the helper keeps 65 536 characters and only reports
; by message.
;
; ===============================================================================================================================

; One row per script that was handed to the WebView2
Global Const $WV2SQ_COL_ID = 0            ; the number of the request, 1 and up
Global Const $WV2SQ_COL_OBJECT = 1        ; the handler object: vtable and number, kept alive for the runtime
Global Const $WV2SQ_COL_DONE = 2          ; the answer has arrived
Global Const $WV2SQ_COL_HRESULT = 3       ; the HRESULT the completion reported
Global Const $WV2SQ_COL_RESULT = 4        ; the result text, JSON
Global Const $WV2SQ_COL_CALLBACK = 5      ; the function an async call wants called, 0 for none
Global Const $WV2SQ_COL_ABANDONED = 6     ; the caller gave up waiting; the row stays for the late answer
Global Const $WV2SQ_COLUMNS = 7
Global $__g_aWV2SQ_Rows[1][$WV2SQ_COLUMNS]
Global $__g_iWV2SQ_Count = 0
Global $__g_iWV2SQ_NextId = 0

; The four COM callbacks are registered once and stay for the process lifetime: the
; vtable is shared, only the objects differ
Global $__g_hWV2SQ_CB_QI = 0
Global $__g_hWV2SQ_CB_AddRef = 0
Global $__g_hWV2SQ_CB_Release = 0
Global $__g_hWV2SQ_CB_Invoke = 0
Global $__g_tWV2SQ_VTable = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_RegisterCallbacks
; Description ...: Internal: register the four COM callbacks once and build the vtable
; Return values .: Success - True
;                  Failure - False and sets @error = 1
; Remarks .......: The handles live in globals of this module: WebView2_Script.au3
;                  registers its own callbacks under the names of WebView2_Callbacks,
;                  and a shared name would make one handler overwrite the other.
; ===============================================================================================================================
Func _WV2SQ_RegisterCallbacks()
    If IsDllStruct($__g_tWV2SQ_VTable) Then Return True

    $__g_hWV2SQ_CB_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2SQ_CB_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2SQ_CB_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2SQ_CB_Invoke = DllCallbackRegister("_WV2SQ_Invoke", "long", "ptr;long;ptr")
    If @error Then Return SetError(1, 0, False)

    $__g_tWV2SQ_VTable = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2SQ_VTable, 1, DllCallbackGetPtr($__g_hWV2SQ_CB_QI), 1)
    DllStructSetData($__g_tWV2SQ_VTable, 1, DllCallbackGetPtr($__g_hWV2SQ_CB_AddRef), 2)
    DllStructSetData($__g_tWV2SQ_VTable, 1, DllCallbackGetPtr($__g_hWV2SQ_CB_Release), 3)
    DllStructSetData($__g_tWV2SQ_VTable, 1, DllCallbackGetPtr($__g_hWV2SQ_CB_Invoke), 4)
    Return True
EndFunc   ; ==> _WV2SQ_RegisterCallbacks

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_New
; Description ...: Internal: open a request and build its handler object
; Syntax ........: _WV2SQ_New([$vCallback = 0])
; Parameters ....: $vCallback - [optional] the function that gets the answer of an
;                               asynchronous call: YourFunc($sResult, $bSuccess)
; Return values .: Success - the number of the request
;                  Failure - 0 and sets @error = 1
; Remarks .......: The number is never 0 and never repeats, so an answer can always be
;                  told apart from an answer to an unknown object.
; ===============================================================================================================================
Func _WV2SQ_New($vCallback = 0)
    If Not _WV2SQ_RegisterCallbacks() Then Return SetError(1, 0, 0)
    _WV2SQ_Prune()

    $__g_iWV2SQ_NextId += 1
    If $__g_iWV2SQ_NextId > 4294967295 Then $__g_iWV2SQ_NextId = 1
    Local $iId = $__g_iWV2SQ_NextId

    Local $iRow = $__g_iWV2SQ_Count
    If $iRow >= UBound($__g_aWV2SQ_Rows) Then ReDim $__g_aWV2SQ_Rows[$iRow + 1][$WV2SQ_COLUMNS]

    ; The object the runtime gets: the vtable in the first field, the number of the
    ; request in the second. Invoke reads the number back from this pointer.
    Local $tObject = DllStructCreate("ptr;uint")
    DllStructSetData($tObject, 1, DllStructGetPtr($__g_tWV2SQ_VTable))
    DllStructSetData($tObject, 2, $iId)

    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_OBJECT] = $tObject
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_DONE] = False
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT] = 0
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = ""
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK] = $vCallback
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] = False
    $__g_iWV2SQ_Count += 1
    Return SetError(0, 0, $iId)
EndFunc   ; ==> _WV2SQ_New

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Handler
; Description ...: Internal: the pointer of the handler object of a request
; Syntax ........: _WV2SQ_Handler($iId)
; Return values .: The pointer to hand to ExecuteScript, 0 when the request is unknown
; ===============================================================================================================================
Func _WV2SQ_Handler($iId)
    Local $iRow = _WV2SQ_Row($iId)
    If $iRow < 0 Then Return 0
    Return DllStructGetPtr($__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_OBJECT])
EndFunc   ; ==> _WV2SQ_Handler

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Row
; Description ...: Internal: position of a request in the queue, -1 when it is not there
; ===============================================================================================================================
Func _WV2SQ_Row($iId)
    For $i = 0 To $__g_iWV2SQ_Count - 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID] = $iId Then Return $i
    Next
    Return -1
EndFunc   ; ==> _WV2SQ_Row

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Answer
; Description ...: Internal: file the answer of the runtime under its request
; Syntax ........: _WV2SQ_Answer($iId, $hResult, $pResultJson)
; Parameters ....: $iId          - the number the handler object carries
;                  $hResult      - the HRESULT of the completion
;                  $pResultJson  - the result text the runtime owns, or 0
; Return values .: True when the answer belongs to a request of the queue
; Remarks .......: The text is copied here: the runtime frees it when Invoke returns.
;                  An answer to an unknown request is dropped, an answer to a request
;                  nobody waits for any more ends in its row and is dropped with it.
; ===============================================================================================================================
Func _WV2SQ_Answer($iId, $hResult, $pResultJson)
    Local $iRow = _WV2SQ_Row($iId)
    If $iRow < 0 Then Return False

    Local $sResult = ""
    If $hResult = $WV2_S_OK Then $sResult = _WV2COM_PtrToWStr($pResultJson)

    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT] = $hResult
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = $sResult
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_DONE] = True

    ; 0 and "" mean "no callback"; a name or a reference is called
    Local $vCallback = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK]
    Local $bHasCallback = (IsString($vCallback) And $vCallback <> "") Or IsFunc($vCallback) = 1
    If $bHasCallback And Not $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] Then
        ; The callback of an asynchronous call runs here, on the UI thread inside the
        ; completion handler: keep it short and do not call WebView2 functions in it.
        Call($vCallback, $sResult, ($hResult = $WV2_S_OK))
    EndIf

    ; The row of an abandoned request stays until the next call prunes it: freeing the
    ; handler object inside the callback of the runtime would be the one place where
    ; the object is still in use.
    Return True
EndFunc   ; ==> _WV2SQ_Answer

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Wait
; Description ...: Internal: pump messages until the answer of one request arrives
; Syntax ........: _WV2SQ_Wait($iId, [$iTimeout = 5000])
; Return values .: Success - the result text of the request
;                  Failure - empty text and sets @error:
;                  |1 - the request is unknown
;                  |2 - the answer did not arrive in time (@extended = 0)
;                  |3 - the completion reported a failure (@extended = the HRESULT)
; Remarks .......: The wait pumps the messages of the thread, so the answers of other
;                  requests arrive meanwhile - they go into their own rows. The row of
;                  the waiting request is looked up by its number before every access:
;                  a callback that ran during the dispatch may have removed a row.
; ===============================================================================================================================
Func _WV2SQ_Wait($iId, $iTimeout = 5000)
    If _WV2SQ_Row($iId) < 0 Then Return SetError(1, 0, "")

    Local $iRow = 0
    Local $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")

    While 1
        While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
            _WV2CB_TranslateMessage($tMSG)
            _WV2CB_DispatchMessage($tMSG)
        WEnd

        ; Looked up by number after every dispatch and every sleep: a callback that
        ; ran meanwhile may have removed a row before this one, and an index that
        ; survived would read the row behind it
        $iRow = _WV2SQ_Row($iId)
        If $iRow < 0 Then Return SetError(1, 0, "")
        If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_DONE] Then ExitLoop

        If TimerDiff($hTimer) > $iTimeout Then
            ; The script keeps running in the page. Its answer will arrive later and
            ; ends in this row, which nobody reads any more.
            $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] = True
            Return SetError(2, 0, "")
        EndIf
        Sleep(10)
    WEnd

    Local $hResult = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT]
    Local $sResult = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT]
    _WV2SQ_Drop($iId)

    If $hResult <> $WV2_S_OK Then Return SetError(3, $hResult, "")
    Return SetError(0, 0, $sResult)
EndFunc   ; ==> _WV2SQ_Wait

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Drop
; Description ...: Internal: take a request out of the queue
; Syntax ........: _WV2SQ_Drop($iId)
; Remarks .......: Only for a request whose answer has arrived: the runtime still holds
;                  the pointer of the handler object until then.
; ===============================================================================================================================
Func _WV2SQ_Drop($iId)
    Local $iRow = _WV2SQ_Row($iId)
    If $iRow < 0 Then Return

    For $i = $iRow To $__g_iWV2SQ_Count - 2
        For $j = 0 To $WV2SQ_COLUMNS - 1
            $__g_aWV2SQ_Rows[$i][$j] = $__g_aWV2SQ_Rows[$i + 1][$j]
        Next
    Next
    For $j = 0 To $WV2SQ_COLUMNS - 1
        $__g_aWV2SQ_Rows[$__g_iWV2SQ_Count - 1][$j] = 0
    Next
    $__g_iWV2SQ_Count -= 1
EndFunc   ; ==> _WV2SQ_Drop

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Prune
; Description ...: Internal: drop the rows nobody can read any more
; Remarks .......: A row whose answer arrived is dropped by its own wait. What stays is
;                  a row without an answer: the runtime may still call its handler, so
;                  the object must not be freed. They are counted, not removed.
; ===============================================================================================================================
Func _WV2SQ_Prune()
    Local $i = 0
    While $i < $__g_iWV2SQ_Count
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_DONE] And $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ABANDONED] Then
            _WV2SQ_Drop($__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID])
        Else
            $i += 1
        EndIf
    WEnd
EndFunc   ; ==> _WV2SQ_Prune

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Pending
; Description ...: Internal: how many requests are still open
; Return values .: The number of rows in the queue
; Remarks .......: A row stays for a script that never answers; the number is what a
;                  caller can look at to see that.
; ===============================================================================================================================
Func _WV2SQ_Pending()
    Return $__g_iWV2SQ_Count
EndFunc   ; ==> _WV2SQ_Pending

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2SQ_Invoke
; Description ...: Internal Invoke of the ICoreWebView2ExecuteScriptCompletedHandler
; Remarks .......: Reads the number of the request from the handler object the runtime
;                  passes back and files the answer under it. An answer to an object
;                  that is not in the queue is dropped.
; ===============================================================================================================================
Func _WV2SQ_Invoke($pSelf, $hResult, $pResultJson)
    If $pSelf = 0 Then Return $WV2_S_OK

    Local $tObject = DllStructCreate("ptr;uint", $pSelf)
    Local $iId = DllStructGetData($tObject, 2)
    _WV2SQ_Answer($iId, $hResult, $pResultJson)
    Return $WV2_S_OK
EndFunc   ; ==> _WV2SQ_Invoke

; ===============================================================================================================================
; End of WebView2_ScriptQueue.au3
; ===============================================================================================================================
