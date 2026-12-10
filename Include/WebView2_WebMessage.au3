#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Events.au3"
#include "WebView2_Reentrancy.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_WebMessage
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: The WebMessageReceived event: one handler for the process, the queue and the callback of each instance, and the source of a message
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A page posts with window.chrome.webview.postMessage, and the runtime raises the
; WebMessageReceived event of its instance. The handler object of this event is one
; for the whole process, like the NavigationCompleted handler in
; WebView2_Events.au3; the first _WebView2_SetMessageCallback or
; _WebView2_PollWebMessage of an instance registers it there. The handler tells the
; instances apart by the sender the event names and keeps what belongs to an
; instance in the table of WebView2_Events.au3.
;
; What becomes of a message (_WV2WM_Dispatch): it goes into the queue of its
; instance, for _WebView2_PollWebMessage, and to the callback the script set with
; _WebView2_SetMessageCallback:
;
;     Func _OnWebMessage($sMessage, $sSource)
;
; The source is the address of the top-level document that raised the event, as the
; runtime names it. It tells which page the control shows, not which script ran. A
; callback that acts on a message compares it with the address it expects: a page set
; with _WebView2_NavigateToString reports about:blank. Treat the source like page
; content; the queue stores the message alone.
;
; A callback with one parameter, from before the source existed, still runs. On the
; runtime this was measured on (158) a frame that posts with its own
; window.chrome.webview does not reach the event, and a frame of the origin of the
; page that posts through parent.chrome.webview arrives with the source of the
; top-level document. Examples/Example_WebMessage.au3 /proof prints what arrived, so
; a runtime that changes it stands out.
;
; ===============================================================================================================================

; ===============================================================================================================================
; Internal: register the shared WebMessageReceived event handler once per WebView2 instance
; ===============================================================================================================================
Func _WebView2_EnsureWebMessageEvent($pWebView2)
    ; Already registered on this instance (a second add_ would fire the event twice)
    If _WV2EV_Has($pWebView2, $WV2_EVENT_MESSAGE) Then Return True

    Local $pHandler = _WV2CB_CreateWebMessageReceivedHandler()
    If $pHandler = 0 Then Return SetError(2, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; add_WebMessageReceived is at index 34
    Local $pAddHandler = DllStructGetData($tMethods, 1, 35)

    ; Call add_WebMessageReceived(handler, token*)
    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddHandler, "ptr", $pWebView2, "ptr", $pHandler, "struct*", $tToken)
    ; DllCall answers no array when it fails, so @error is read before the result is
    Local $iCallError = @error
    If $iCallError Then Return SetError(3, $iCallError, False)
    If $aResult[0] <> $WV2_S_OK Then Return SetError(3, $aResult[0], False)

    _WV2EV_Add($pWebView2, $WV2_EVENT_MESSAGE)
    Return True
EndFunc   ; ==> _WebView2_EnsureWebMessageEvent

; ===============================================================================================================================
; The handler: an AutoIt callback behind a COM vtable, no WebView2Helper.dll
; ===============================================================================================================================

; The handler object, one per process. The globals must live as long as the
; process: WebView2 keeps calling into them.
Global $__g_hWV2_CB_WebMsg_QI = 0
Global $__g_hWV2_CB_WebMsg_AddRef = 0
Global $__g_hWV2_CB_WebMsg_Release = 0
Global $__g_hWV2_CB_WebMsg_Invoke = 0
Global $__g_tWV2_VT_WebMsgHandler = 0
Global $__g_tWV2_WebMsgHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2CB_WebMessageReceived_Invoke
; Description ...: Internal Invoke for the ICoreWebView2WebMessageReceivedEventHandler
;                   - finds the row of the instance whose page posted
;                   - hands the arguments of the event to _WV2WM_Dispatch: the message,
;                    its source, the queue and the callback of the instance
; Remarks .......: Invoke(self, sender, args). The sender is the ICoreWebView2 whose page
;                  posted, on x64 a 64-bit pointer: it must be declared as ptr.
; ===============================================================================================================================
Func __WV2CB_WebMessageReceived_Invoke($pSelf, $pSender, $pArgs)
    ; An instance closed between posting and this event has no queue left
    Local $iRow = _WV2EV_Row($pSender)
    If $iRow < 0 Then Return $WV2_S_OK

    _WV2WM_Dispatch($iRow, $pArgs)
    Return $WV2_S_OK
EndFunc   ; ==> __WV2CB_WebMessageReceived_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2WM_Dispatch
; Description ...: Internal: read the message and its source, queue the message and call the callback of the instance
; Syntax ........: _WV2WM_Dispatch($iRow, $pArgs)
; Parameters ....: $iRow - the row of the instance in the table of WebView2_Events.au3
;                  $pArgs - the ICoreWebView2WebMessageReceivedEventArgs of the event, 0 for none
; Remarks .......: A message whose source the runtime does not name arrives with an
;                  empty one.
; ===============================================================================================================================
Func _WV2WM_Dispatch($iRow, $pArgs)
    Local $sMessage = "", $sSource = ""
    If $pArgs <> 0 Then
        Local $tArgsVTable = DllStructCreate("ptr", $pArgs)
        Local $pArgsVTable = DllStructGetData($tArgsVTable, 1)
        Local $tArgsMethods = DllStructCreate("ptr[6]", $pArgsVTable)

        ; TryGetWebMessageAsString is at index 5
        Local $pTryString = DllStructGetData($tArgsMethods, 1, 6)
        Local $aString = DllCallAddress("long", $pTryString, "ptr", $pArgs, "ptr*", 0)
        If Not @error And $aString[0] = $WV2_S_OK And $aString[2] <> 0 Then
            $sMessage = _WV2COM_PtrToWStr($aString[2])
            _WV2COM_CoTaskMemFree($aString[2])
        Else
            ; get_WebMessageAsJson is at index 4
            Local $pGetJson = DllStructGetData($tArgsMethods, 1, 5)
            Local $aJson = DllCallAddress("long", $pGetJson, "ptr", $pArgs, "ptr*", 0)
            If Not @error And $aJson[0] = $WV2_S_OK And $aJson[2] <> 0 Then
                $sMessage = _WV2COM_PtrToWStr($aJson[2])
                _WV2COM_CoTaskMemFree($aJson[2])
            EndIf
        EndIf

        ; get_Source is at index 3
        Local $pGetSource = DllStructGetData($tArgsMethods, 1, 4)
        Local $aSource = DllCallAddress("long", $pGetSource, "ptr", $pArgs, "ptr*", 0)
        If Not @error And $aSource[0] = $WV2_S_OK And $aSource[2] <> 0 Then
            $sSource = _WV2COM_PtrToWStr($aSource[2])
            _WV2COM_CoTaskMemFree($aSource[2])
        EndIf
    EndIf

    $__g_sWV2_LastWebMessage = $sMessage

    ; Bounded FIFO of the instance: when full, drop the oldest so a high-rate
    ; stream cannot grow the queue without limit
    If $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] >= $WV2EV_MESSAGE_SLOTS Then _WV2EV_ShiftMessages($iRow)
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGES + $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT]] = $sMessage
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] += 1

    ; Call takes a name and a reference alike; "" is none
    Local $vCallback = $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_MESSAGE]
    If $vCallback <> "" Then _WV2RE_CallFewer($vCallback, 2, $sMessage, $sSource)
EndFunc   ; ==> _WV2WM_Dispatch

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_CreateWebMessageReceivedHandler
; Description ...: Create the ICoreWebView2WebMessageReceivedEventHandler (AutoIt-native,
;                  no WebView2Helper.dll required - same technique as the navigation handler)
; Return values .: Success - Pointer to handler object
;                  Failure - 0 and sets @error
; Remarks .......: The handler stays alive for the process lifetime because WebView2 keeps a
;                  reference after add_WebMessageReceived.
; ===============================================================================================================================
Func _WV2CB_CreateWebMessageReceivedHandler()
    ; Return existing handler if already created (reuse to avoid memory leaks)
    If IsDllStruct($__g_tWV2_WebMsgHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_WebMsgHandler)
        If $pExisting <> 0 Then
            Return $pExisting
        EndIf
    EndIf

    ; Register callbacks - store in GLOBAL variables so they persist!
    $__g_hWV2_CB_WebMsg_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2_CB_WebMsg_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_WebMsg_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_WebMsg_Invoke = DllCallbackRegister("__WV2CB_WebMessageReceived_Invoke", "long", "ptr;ptr;ptr")

    If @error Then
        ConsoleWrite("[WebView2] ERROR: Failed to register WebMessageReceived callbacks!" & @CRLF)
        Return SetError(1, 0, 0)
    EndIf

    $__g_tWV2_VT_WebMsgHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_WebMsgHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_WebMsg_QI), 1)
    DllStructSetData($__g_tWV2_VT_WebMsgHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_WebMsg_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_WebMsgHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_WebMsg_Release), 3)
    DllStructSetData($__g_tWV2_VT_WebMsgHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_WebMsg_Invoke), 4)

    $__g_tWV2_WebMsgHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_WebMsgHandler, 1, DllStructGetPtr($__g_tWV2_VT_WebMsgHandler))

    ConsoleWrite("[WebView2] Created WebMessageReceived handler at: " & DllStructGetPtr($__g_tWV2_WebMsgHandler) & @CRLF)
    Return DllStructGetPtr($__g_tWV2_WebMsgHandler)
EndFunc   ; ==> _WV2CB_CreateWebMessageReceivedHandler

; ===============================================================================================================================
; End of WebView2_WebMessage.au3
; ===============================================================================================================================
