#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Reentrancy.au3"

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
;     the object   ptr vtable; int64 request number
;     Invoke       reads the number from the pointer the runtime passes back
;
; The answer of a script can therefore only reach the row of the call that started it.
;
; A row lives from its call to the hand-over of its answer - to the waiting call, to the
; callback of an asynchronous call, or to nobody when the caller gave the request up or
; the control is closing. After the hand-over the content of the row is free at once; the
; row itself goes at the next cleanup point, together with its handler object: at the
; entry of the next request, at the end of any other answer, or at the end of
; _WebView2_Close. What stays is a row without an answer - the runtime may still call
; its handler, and _WebView2_ScriptQueuePending keeps counting it - and a row whose
; answer is being processed at that moment.
;
; The answer of a request can arrive between any two lines of this module, also between
; the lines of one function, but not inside a line that calls no function of the script -
; also not inside a line broken with "_" (measured on the runtime, x64 and x86). So
; every check and its change are one such line, rows never move, a number belongs to
; one request only, and a function that was given a number or a row and ran other code
; looks it up again before it changes anything.
;
; The handler object is not the one of the helper DLL: this one hands the whole result
; text to AutoIt, the helper keeps 65 536 characters and only reports by message.
;
; ===============================================================================================================================

; One row per script that was handed to a WebView2
Global Const $WV2SQ_COL_ID = 0            ; the number of the request, 1 and up; 0 when the row belongs to nobody
Global Const $WV2SQ_COL_OBJECT = 1        ; the handler object: vtable and number, kept alive for the runtime
Global Const $WV2SQ_COL_STATE = 2         ; free, open, answered or finished - see the four states below
Global Const $WV2SQ_COL_HRESULT = 3       ; the HRESULT the completion reported
Global Const $WV2SQ_COL_RESULT = 4        ; the result text, JSON; free once the answer is handed over
Global Const $WV2SQ_COL_CALLBACK = 5      ; the function an async call wants called, 0 for none
Global Const $WV2SQ_COL_ABANDONED = 6     ; the answer reaches nobody: the waiting call gave up, or the call never wanted it
Global Const $WV2SQ_COL_INSTANCE = 7      ; the WebView2 that runs the script, 0 when unknown
Global Const $WV2SQ_COL_CLOSED = 8        ; that WebView2 is closing: its requests get no callback any more
Global Const $WV2SQ_COL_BUSY = 9          ; 1 while an answer is filed, 2 while a waiting call takes its answer over
Global Const $WV2SQ_COLUMNS = 10

; The four states of a row: it belongs to nobody or is on its way out, the answer has
; not arrived, it has arrived and waits to be taken over, or it was handed over
Global Const $WV2SQ_STATE_FREE = 0
Global Const $WV2SQ_STATE_OPEN = 1
Global Const $WV2SQ_STATE_ANSWERED = 2
Global Const $WV2SQ_STATE_FINISHED = 3

Global $__g_aWV2SQ_Rows[1][$WV2SQ_COLUMNS]
Global $__g_iWV2SQ_Count = 0
Global $__g_iWV2SQ_NextId = 0
; The WebView2 that is being announced as closing, 0 when none
Global $__g_pWV2SQ_Closing = 0

; The four COM callbacks are registered once and stay for the process lifetime: the
; vtable is shared, only the objects differ
Global $__g_hWV2SQ_CB_QI = 0
Global $__g_hWV2SQ_CB_AddRef = 0
Global $__g_hWV2SQ_CB_Release = 0
Global $__g_hWV2SQ_CB_Invoke = 0
Global $__g_tWV2SQ_VTable = 0

; #CURRENT# =====================================================================================================================
; _WebView2_ScriptQueuePending
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ScriptQueuePending
; Description ...: Count the script calls that have not answered yet, over every WebView2 of the script
; Syntax ........: _WebView2_ScriptQueuePending()
; Return values .: The number of requests without an answer. Sets @error = 0 and @extended = 0.
; Remarks .......: A request is open from _WebView2_ExecuteScript or _WebView2_ExecuteScriptAsync
;                  until the page has run the script - also when the call itself has run
;                  out of time long before. Closing a control answers its open requests.
;                  A script that never answers, an endless loop in the page for example,
;                  stays counted until the control is closed.
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_ScriptQueuePending()
    Local $iOpen = 0
    For $i = 0 To $__g_iWV2SQ_Count - 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN Then $iOpen += 1
    Next
    Return SetError(0, 0, $iOpen)
EndFunc   ; ==> _WebView2_ScriptQueuePending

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

; The number of the next request, one that no request had before. The counter is taken
; optimistically: read, count up, and only when nobody counted in between the number is
; this one's. A request that starts in between gets another one.
Func _WV2SQ_NextNumber()
    Local $iBase = 0, $iId = 0
    While $iId = 0
        $iBase = $__g_iWV2SQ_NextId
        $__g_iWV2SQ_NextId += 1
        If $__g_iWV2SQ_NextId = $iBase + 1 Then $iId = $iBase + 1
    WEnd
    Return $iId
EndFunc   ; ==> _WV2SQ_NextNumber

; The lowest row that belongs to nobody, for one request; returns its position. The
; number goes in first and marks the row as taken: until _WV2SQ_New has filled the row
; in, nothing counts it, cleans it or takes it.
Func _WV2SQ_Claim($iId)
    Local $i = 0
    While 1
        While $i < $__g_iWV2SQ_Count And $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID] <> 0
            $i += 1
        WEnd
        ; The capacity doubles: growing by one row would copy the whole array on every call
        If $i >= UBound($__g_aWV2SQ_Rows) Then ReDim $__g_aWV2SQ_Rows[UBound($__g_aWV2SQ_Rows) * 2][$WV2SQ_COLUMNS]
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID] = 0 Then $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID] = $iId
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID] = $iId Then ExitLoop
        $i += 1
    WEnd
    If $i >= $__g_iWV2SQ_Count Then $__g_iWV2SQ_Count = $i + 1
    Return $i
EndFunc   ; ==> _WV2SQ_Claim

; _WV2SQ_New([$vCallback [, $pWebView2 [, $bRead]]]) - open a request and build its
; handler object. $vCallback: the function that gets the answer of an asynchronous call,
; YourFunc($sResult, $bSuccess); 0 for none. $bRead False: nobody reads the answer, it
; is dropped when it arrives. Returns the number of the request - never 0, never
; repeated; 0 and @error = 1 when the callbacks could not be registered.
Func _WV2SQ_New($vCallback = 0, $pWebView2 = 0, $bRead = True)
    If Not _WV2SQ_RegisterCallbacks() Then Return SetError(1, 0, 0)
    _WV2SQ_Prune()

    Local $iId = _WV2SQ_NextNumber()
    Local $iRow = _WV2SQ_Claim($iId)

    ; The object the runtime gets: the vtable in the first field, the number of the
    ; request in the second. Invoke reads the number back from this pointer.
    Local $tObject = DllStructCreate("ptr;int64")
    DllStructSetData($tObject, 1, DllStructGetPtr($__g_tWV2SQ_VTable))
    DllStructSetData($tObject, 2, $iId)

    ; The last line makes the row open. Until then it is only taken: nothing that runs
    ; in between counts it, cleans it or takes its row.
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CLOSED] = False
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] = Not $bRead
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK] = $vCallback
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT] = 0
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = ""
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_INSTANCE] = $pWebView2
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_OBJECT] = $tObject
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN
    Return SetError(0, 0, $iId)
EndFunc   ; ==> _WV2SQ_New

; The pointer of the handler object of a request, 0 when the request is unknown
Func _WV2SQ_Handler($iId)
    Local $iRow = _WV2SQ_Row($iId)
    If $iRow < 0 Then Return 0
    Return DllStructGetPtr($__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_OBJECT])
EndFunc   ; ==> _WV2SQ_Handler

; The position of a request, -1 when it is not there. The position stays valid until the
; row is released - which every call into this module may do. Look the row up again after
; such a call, and check the number before a change.
Func _WV2SQ_Row($iId)
    For $i = 0 To $__g_iWV2SQ_Count - 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID] = $iId Then Return $i
    Next
    Return -1
EndFunc   ; ==> _WV2SQ_Row

; _WV2SQ_Answer($iId, $hResult, $pResultJson) - file the answer of the runtime under
; its request and hand it over: to the callback, or to the waiting call that reads the
; row later. The text is copied here: the runtime frees it when Invoke returns. An
; answer to an unknown request, or a second answer, is dropped. True when the queue
; knows the request.
Func _WV2SQ_Answer($iId, $hResult, $pResultJson)
    Local $iRow = _WV2SQ_Row($iId)
    If $iRow < 0 Then Return False

    ; One line checks and marks: from here to its last line this answer keeps the row
    ; busy, so no cleanup takes it, whatever runs nested in the callback below.
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0 Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 1
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] <> 1 Then Return True

    Local $sResult = ""
    If $hResult = $WV2_S_OK Then $sResult = _WV2COM_PtrToWStr($pResultJson)
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT] = $hResult
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = $sResult
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED

    ; An answer that arrives while its WebView2 is being announced as closing goes to nobody
    If $__g_pWV2SQ_Closing <> 0 And $__g_pWV2SQ_Closing = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_INSTANCE] Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CLOSED] = True

    ; 0 and "" mean "no callback"; a name or a reference is called, once at most, so the
    ; column is free before the call.
    Local $vCallback = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK]
    Local $bHasCallback = (IsString($vCallback) And $vCallback <> "") Or IsFunc($vCallback) = 1
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK] = 0
    Local $bToNobody = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] Or $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CLOSED]
    If $bHasCallback Then
        ; The callback runs inside the completion handler of the runtime: keep it short.
        ; A waiting script call from inside it is refused (WebView2_Reentrancy.au3).
        If Not ($__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] Or $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CLOSED]) Then _
                _WV2RE_Call($vCallback, 2, $sResult, ($hResult = $WV2_S_OK))
    EndIf

    ; Handed over to the callback or to nobody: the content is free at once. A waiting
    ; call finds its row answered and takes its answer over there.
    If $bHasCallback Or $bToNobody Then
        $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT] = 0
        $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = ""
        $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FINISHED
    EndIf

    ; The end of an answer is a cleanup point; this row survives it, it is busy until the next line
    _WV2SQ_Prune()
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0
    Return True
EndFunc   ; ==> _WV2SQ_Answer

; _WV2SQ_Wait($iId [, $iTimeout = 5000]) - pump messages until the answer of one request
; arrives and take it over. Returns the result text. Empty text and @error = 1 when the
; request is unknown or its answer went to somebody else, 2 when the answer did not
; arrive in time, 3 when the completion failed (@extended = the HRESULT). The answers
; of other requests arrive meanwhile and go into their own rows.
Func _WV2SQ_Wait($iId, $iTimeout = 5000)
    If _WV2SQ_Row($iId) < 0 Then Return SetError(1, 0, "")

    Local $iRow = 0, $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")

    While 1
        While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
            _WV2CB_TranslateMessage($tMSG)
            _WV2CB_DispatchMessage($tMSG)
        WEnd

        $iRow = _WV2SQ_Row($iId)
        If $iRow < 0 Then Return SetError(1, 0, "")
        If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED Then ExitLoop
        ; The control was closed under this wait: the answer went to nobody
        If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] <> $WV2SQ_STATE_OPEN Then Return SetError(1, 0, "")

        If TimerDiff($hTimer) > $iTimeout Then
            ; One line checks and gives up: an answer that is filed at this moment stays
            ; with the waiting call. A later answer goes to nobody.
            If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN Then _
                    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] = True
            If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED Then ExitLoop
            Return SetError(2, 0, "")
        EndIf
        Sleep(10)
    WEnd

    ; One line checks and takes the answer over; the row is busy meanwhile, so no
    ; cleanup takes it from under these lines.
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED And _
            $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0 Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 2
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] <> 2 Then Return SetError(1, 0, "")
    ; The content is free from now on, the row itself goes at the next cleanup point
    Local $hResult = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT]
    Local $sResult = $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT]
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_HRESULT] = 0
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = ""
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FINISHED
    $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0

    If $hResult <> $WV2_S_OK Then Return SetError(3, $hResult, "")
    Return SetError(0, 0, $sResult)
EndFunc   ; ==> _WV2SQ_Wait

; _WV2SQ_Drop($iId) - the caller gives a request up: it leaves the queue at once with
; its handler object. For a request the runtime did not take, and for an answer nobody
; waits for any more. Never inside the answer of this request, where the runtime is
; calling its handler object.
Func _WV2SQ_Drop($iId)
    Local $iRow = _WV2SQ_Row($iId)
    If $iRow < 0 Then Return

    ; One line checks and ends the request: its answer, if one still comes, goes to nobody
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0 And _
            $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FINISHED
    ; One line checks and gives up the answer that waits for its call
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0 And _
            $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] = True
    _WV2SQ_Release($iRow, $iId)
    While _WV2SQ_Trim()
    WEnd
EndFunc   ; ==> _WV2SQ_Drop

; _WV2SQ_Trim() - lower the count by the free rows at the end of the queue; True when the
; count went down
Func _WV2SQ_Trim()
    Local $iCount = $__g_iWV2SQ_Count
    If $iCount = 0 Then Return False
    If $__g_aWV2SQ_Rows[$__g_iWV2SQ_Count - 1][$WV2SQ_COL_ID] = 0 Then $__g_iWV2SQ_Count = $__g_iWV2SQ_Count - 1
    Return $__g_iWV2SQ_Count < $iCount
EndFunc   ; ==> _WV2SQ_Trim

; _WV2SQ_Release($iRow, $iId) - free the row of a request whose answer was handed over;
; $iRow is the position the request was found at, $iId its number. One line decides and
; marks, so a row that changed in between is left alone. The number goes last: until
; then the row belongs to nobody else.
Func _WV2SQ_Release($iRow, $iId)
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId And $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_BUSY] = 0 And _
            ($__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FINISHED Or _
            ($__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED And _
            ($__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ABANDONED] Or $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CLOSED]))) Then _
            $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FREE
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_STATE] <> $WV2SQ_STATE_FREE Then Return
    ; On its way out from here. Every line checks the number again: a cleanup that ran
    ; nested may have finished this row, and a new request may have taken it.
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_INSTANCE] = 0
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_OBJECT] = 0
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_RESULT] = ""
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_CALLBACK] = 0
    If $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = $iId Then $__g_aWV2SQ_Rows[$iRow][$WV2SQ_COL_ID] = 0
EndFunc   ; ==> _WV2SQ_Release

; _WV2SQ_Prune() - the cleanup point: release every row whose answer was handed over.
; What stays is a row without an answer, a row whose answer waits for its waiting call,
; and a busy row.
Func _WV2SQ_Prune()
    For $i = 0 To $__g_iWV2SQ_Count - 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_BUSY] = 0 And _
                ($__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FINISHED Or _
                ($__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_ANSWERED And _
                ($__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ABANDONED] Or $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_CLOSED]))) Then _
                _WV2SQ_Release($i, $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_ID])
    Next
    While _WV2SQ_Trim()
    WEnd
EndFunc   ; ==> _WV2SQ_Prune

; _WV2SQ_Closing($pWebView2) - a WebView2 is about to be closed: its requests get no
; callback any more. Called by _WebView2_Close before the controller goes. The runtime
; answers the open requests while it closes, with null; a request it never answers keeps
; its row and its handler object. Answers that reach the queue meanwhile go to nobody too.
Func _WV2SQ_Closing($pWebView2)
    If $pWebView2 = 0 Then Return
    Local $pAnnounced = $__g_pWV2SQ_Closing
    $__g_pWV2SQ_Closing = $pWebView2
    For $i = 0 To $__g_iWV2SQ_Count - 1
        ; One line marks every request of this WebView2 without an answer, also one that
        ; is being opened right now
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_INSTANCE] = $pWebView2 And _
                ($__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN Or $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FREE) Then _
                $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_CLOSED] = True
    Next
    $__g_pWV2SQ_Closing = $pAnnounced
EndFunc   ; ==> _WV2SQ_Closing

; _WV2SQ_Reopen($pWebView2) - the closing failed: the WebView2 stays, and its requests
; get their callback again
Func _WV2SQ_Reopen($pWebView2)
    If $pWebView2 = 0 Then Return
    For $i = 0 To $__g_iWV2SQ_Count - 1
        If $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_INSTANCE] = $pWebView2 And _
                ($__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_OPEN Or $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_STATE] = $WV2SQ_STATE_FREE) Then _
                $__g_aWV2SQ_Rows[$i][$WV2SQ_COL_CLOSED] = False
    Next
EndFunc   ; ==> _WV2SQ_Reopen

; Invoke of the ICoreWebView2ExecuteScriptCompletedHandler: reads the number of the
; request from the handler object the runtime passes back and files the answer under it.
; An answer to an object that is not in the queue is dropped.
Func _WV2SQ_Invoke($pSelf, $hResult, $pResultJson)
    If $pSelf = 0 Then Return $WV2_S_OK
    Local $tObject = DllStructCreate("ptr;int64", $pSelf)
    Local $iId = DllStructGetData($tObject, 2)
    _WV2SQ_Answer($iId, $hResult, $pResultJson)
    Return $WV2_S_OK
EndFunc   ; ==> _WV2SQ_Invoke

; ===============================================================================================================================
; End of WebView2_ScriptQueue.au3
; ===============================================================================================================================
