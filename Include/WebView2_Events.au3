#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Events
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: The shared event handlers and the instances that carry them
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The NavigationCompleted and WebMessageReceived handlers of this UDF are one
; object per process. Every instance that needs an event registers that same
; object, and the runtime calls it once per registration. An instance that is
; registered twice reports one navigation or one message twice.
;
; The handlers tell the instances apart by the sender the event names, and the
; table below is what is kept per instance: the events registered on it, the
; names of its navigation and its message callback, the state of its last
; navigation and the messages that were not polled yet. _WebView2_Close forgets
; the closed instance, so a pointer the runtime hands out again starts clean.
; WebView2_Dialog.au3 keeps its ScriptDialogOpening event in the same table,
; WebView2_NewWindow.au3 its NewWindowRequested and WebView2_Navigation.au3 its
; NavigationStarting.
;
; Still one per process: the dialog policy of WebView2_Dialog.au3, the script
; and the capture handler. The state of a creation that is in progress is one
; set per process too, so _WebView2_Create refuses a second creation meanwhile.
;
; ===============================================================================================================================

; The events a shared handler stands for, one bit each
Global Const $WV2_EVENT_NAVIGATION = 1   ; NavigationCompleted
Global Const $WV2_EVENT_MESSAGE = 2      ; WebMessageReceived
Global Const $WV2_EVENT_DIALOG = 4       ; ScriptDialogOpening
Global Const $WV2_EVENT_NEWWINDOW = 8    ; NewWindowRequested
Global Const $WV2_EVENT_NAVSTART = 16    ; NavigationStarting
Global Const $WV2_EVENT_FRAMENAVSTART = 32 ; FrameNavigationStarting

; One row per instance, its ICoreWebView2 pointer in column 0
Global Const $WV2EV_COL_EVENTS = 1            ; the events registered on the instance, one bit each
Global Const $WV2EV_COL_ON_NAVIGATION = 2     ; the function the navigation event calls: its name or a reference, "" for none
Global Const $WV2EV_COL_ON_MESSAGE = 3        ; the function the message event calls: its name or a reference, "" for none
Global Const $WV2EV_COL_NAVIGATED = 4         ; the last navigation that started on the instance completed ...
Global Const $WV2EV_COL_NAVIGATION_OK = 5     ; ... and succeeded
Global Const $WV2EV_COL_MESSAGE_COUNT = 6     ; messages of the instance that wait for _WebView2_PollWebMessage
Global Const $WV2EV_COL_MESSAGES = 7          ; the queue itself, oldest message first
Global Const $WV2EV_MESSAGE_SLOTS = 64        ; a page that posts faster than it is polled loses its oldest messages
Global Const $WV2EV_COLUMNS = $WV2EV_COL_MESSAGES + $WV2EV_MESSAGE_SLOTS
Global $__g_aWV2EV_Table[1][$WV2EV_COLUMNS]
Global $__g_iWV2EV_Count = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_Row
; Description ...: Position of the instance in the table, -1 when it is not there
; ===============================================================================================================================
Func _WV2EV_Row($pWebView2)
    For $i = 0 To $__g_iWV2EV_Count - 1
        If $__g_aWV2EV_Table[$i][0] = $pWebView2 Then Return $i
    Next
    Return -1
EndFunc   ; ==> _WV2EV_Row

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_RowOf
; Description ...: Position of the instance in the table, in a row that starts clean when it has none
; ===============================================================================================================================
Func _WV2EV_RowOf($pWebView2)
    Local $iRow = _WV2EV_Row($pWebView2)
    If $iRow >= 0 Then Return $iRow

    $iRow = $__g_iWV2EV_Count
    If $iRow >= UBound($__g_aWV2EV_Table) Then ReDim $__g_aWV2EV_Table[$iRow + 1][$WV2EV_COLUMNS]
    $__g_aWV2EV_Table[$iRow][0] = $pWebView2
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_EVENTS] = 0
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_NAVIGATION] = ""
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_MESSAGE] = ""
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATED] = False
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATION_OK] = False
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] = 0
    $__g_iWV2EV_Count += 1
    Return $iRow
EndFunc   ; ==> _WV2EV_RowOf

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_Has
; Description ...: Is the event registered on the instance?
; ===============================================================================================================================
Func _WV2EV_Has($pWebView2, $iEvent)
    Local $iRow = _WV2EV_Row($pWebView2)
    If $iRow < 0 Then Return False
    Return BitAND($__g_aWV2EV_Table[$iRow][$WV2EV_COL_EVENTS], $iEvent) <> 0
EndFunc   ; ==> _WV2EV_Has

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_Add
; Description ...: Remember that the event is registered on the instance
; Remarks .......: Called after the registration succeeded. Calling it again for
;                  the same event changes nothing.
; ===============================================================================================================================
Func _WV2EV_Add($pWebView2, $iEvent)
    Local $iRow = _WV2EV_RowOf($pWebView2)
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_EVENTS] = BitOR($__g_aWV2EV_Table[$iRow][$WV2EV_COL_EVENTS], $iEvent)
EndFunc   ; ==> _WV2EV_Add

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_Forget
; Description ...: Drop the row of the instance: its events, its callbacks, its navigation and its messages
; Remarks .......: An instance that is not in the table is left alone.
; ===============================================================================================================================
Func _WV2EV_Forget($pWebView2)
    Local $iRow = _WV2EV_Row($pWebView2)
    If $iRow < 0 Then Return
    For $i = $iRow To $__g_iWV2EV_Count - 2
        For $j = 0 To $WV2EV_COLUMNS - 1
            $__g_aWV2EV_Table[$i][$j] = $__g_aWV2EV_Table[$i + 1][$j]
        Next
    Next
    $__g_iWV2EV_Count -= 1
EndFunc   ; ==> _WV2EV_Forget

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_StartNavigation
; Description ...: The navigation that starts now on the instance is the one the next wait ends with
; Remarks .......: Reset here and not in the wait, so a completion that arrives
;                  between the navigation and the wait is not lost.
; ===============================================================================================================================
Func _WV2EV_StartNavigation($pWebView2)
    Local $iRow = _WV2EV_RowOf($pWebView2)
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATED] = False
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATION_OK] = False
EndFunc   ; ==> _WV2EV_StartNavigation

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_SetNavigationCallback
; Description ...: The function the navigation event of the instance calls from now on, "" for none
; ===============================================================================================================================
Func _WV2EV_SetNavigationCallback($pWebView2, $vCallback)
    Local $iRow = _WV2EV_RowOf($pWebView2)
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_NAVIGATION] = $vCallback
EndFunc   ; ==> _WV2EV_SetNavigationCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_SetMessageCallback
; Description ...: The function the message event of the instance calls from now on, "" for none
; ===============================================================================================================================
Func _WV2EV_SetMessageCallback($pWebView2, $vCallback)
    Local $iRow = _WV2EV_RowOf($pWebView2)
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_MESSAGE] = $vCallback
EndFunc   ; ==> _WV2EV_SetMessageCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2EV_Navigated
; Description ...: Internal: did the last navigation of the instance complete? An instance without a row has nothing to wait for
; ===============================================================================================================================
Func __WV2EV_Navigated($pWebView2)
    Local $iRow = _WV2EV_Row($pWebView2)
    If $iRow < 0 Then Return True
    Return $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATED]
EndFunc   ; ==> __WV2EV_Navigated

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_WaitForNavigation
; Description ...: Wait until the last navigation of the instance completed
; Syntax ........: _WV2EV_WaitForNavigation($pWebView2, [$iTimeout = 30000])
; Return values .: Success - True
;                  Failure - False and sets @error (3 = timeout, 4 = the navigation
;                  failed, or the instance was closed while it was waited for)
; Remarks .......: A navigation that completes on another instance does not end
;                  the wait. The row positions move when an instance closes, so
;                  the row is looked up by its pointer on every pass.
; ===============================================================================================================================
Func _WV2EV_WaitForNavigation($pWebView2, $iTimeout = 30000)
    Local $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")

    While Not __WV2EV_Navigated($pWebView2)
        ; Pump Windows messages so the event handler can fire on the UI thread
        While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
            _WV2CB_TranslateMessage($tMSG)
            _WV2CB_DispatchMessage($tMSG)
        WEnd

        Sleep(10)
        If TimerDiff($hTimer) > $iTimeout Then Return SetError(3, 0, False)
    WEnd

    Local $iRow = _WV2EV_Row($pWebView2)
    If $iRow < 0 Or Not $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATION_OK] Then Return SetError(4, 0, False)
    Return True
EndFunc   ; ==> _WV2EV_WaitForNavigation

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_ShiftMessages
; Description ...: Internal: drop the oldest message of the row
; ===============================================================================================================================
Func _WV2EV_ShiftMessages($iRow)
    For $i = 0 To $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] - 2
        $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGES + $i] = $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGES + $i + 1]
    Next
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] -= 1
EndFunc   ; ==> _WV2EV_ShiftMessages

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_PollMessage
; Description ...: Take the oldest message of the instance out of its queue
; Return values .: Success - The message
;                  Failure - Empty string and sets @error (1 = the instance has no message)
; ===============================================================================================================================
Func _WV2EV_PollMessage($pWebView2)
    Local $iRow = _WV2EV_Row($pWebView2)
    If $iRow < 0 Or $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] <= 0 Then Return SetError(1, 0, "")
    Local $sMessage = $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGES]
    _WV2EV_ShiftMessages($iRow)
    Return $sMessage
EndFunc   ; ==> _WV2EV_PollMessage

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2EV_IsCallback
; Description ...: Internal: is the value something Call() can run - the name of a defined AutoIt
;                  function, a reference to one, or "" for none?
; Remarks .......: A bare function name is a value of its own in AutoIt 3.3.16.1: Call()
;                  takes it, IsString() does not know it. For a name there is no lookup
;                  "is this text a function name", so the plain identifier is validated
;                  first and Execute turns it into the object IsFunc expects. The guard
;                  keeps both Execute and Call free of anything that is not a function
;                  name. A built-in function is refused: its reference answers IsFunc
;                  with 2.
; ===============================================================================================================================
Func _WV2EV_IsCallback($vCallback)
    If Not IsString($vCallback) Then Return (IsFunc($vCallback) = 1)
    If $vCallback = "" Then Return True
    ; A function name is letters, digits and underscores; nothing else may reach Execute
    If Not StringRegExp($vCallback, "^[A-Za-z_][A-Za-z0-9_]*\z") Then Return False

    Local $bIsFunc = Execute("IsFunc(" & $vCallback & ")")
    If @error Then Return False
    Return ($bIsFunc = 1)
EndFunc   ; ==> _WV2EV_IsCallback

; ===============================================================================================================================
; The registration of the shared handlers
; ===============================================================================================================================

; ===============================================================================================================================
; Internal: register the shared navigation event handler once per WebView2 instance
; ===============================================================================================================================
Func _WebView2_EnsureNavigationEvent($pWebView2)
    ; Already registered on this instance (a second add_ would fire the event twice)
    If _WV2EV_Has($pWebView2, $WV2_EVENT_NAVIGATION) Then Return True

    Local $pHandler = _WV2CB_CreateNavigationCompletedHandler()
    If $pHandler = 0 Then Return SetError(2, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; add_NavigationCompleted is at index 15
    Local $pAddHandler = DllStructGetData($tMethods, 1, 16)

    ; Call add_NavigationCompleted(handler, token*)
    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddHandler, "ptr", $pWebView2, "ptr", $pHandler, "struct*", $tToken)
    ; DllCall answers no array when it fails, so @error is read before the result is
    Local $iCallError = @error
    If $iCallError Then Return SetError(3, $iCallError, False)
    If $aResult[0] <> $WV2_S_OK Then Return SetError(3, $aResult[0], False)

    _WV2EV_Add($pWebView2, $WV2_EVENT_NAVIGATION)
    Return True
EndFunc   ; ==> _WebView2_EnsureNavigationEvent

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
; The shared handlers: AutoIt callbacks behind a COM vtable, no WebView2Helper.dll
; ===============================================================================================================================

; The handler objects, one per process. The globals must live as long as the
; process: WebView2 keeps calling into them.
Global $__g_hWV2_CB_NavComplete_QI = 0
Global $__g_hWV2_CB_NavComplete_AddRef = 0
Global $__g_hWV2_CB_NavComplete_Release = 0
Global $__g_hWV2_CB_NavComplete_Invoke = 0
Global $__g_tWV2_VT_NavCompleteHandler = 0
Global $__g_tWV2_NavCompleteHandler = 0

Global $__g_hWV2_CB_WebMsg_QI = 0
Global $__g_hWV2_CB_WebMsg_AddRef = 0
Global $__g_hWV2_CB_WebMsg_Release = 0
Global $__g_hWV2_CB_WebMsg_Invoke = 0
Global $__g_tWV2_VT_WebMsgHandler = 0
Global $__g_tWV2_WebMsgHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2CB_NavigationCompleted_Invoke
; Description ...: Internal Invoke for the ICoreWebView2NavigationCompletedEventHandler
;                   - reads get_IsSuccess from the event args
;                   - keeps the outcome with the instance that navigated
;                   - calls the callback the instance got from _WebView2_SetNavigationCallback
; Remarks .......: Invoke(self, sender, args). The sender is the ICoreWebView2 that
;                  navigated, on x64 a 64-bit pointer: it must be declared as ptr.
; ===============================================================================================================================
Func __WV2CB_NavigationCompleted_Invoke($pSelf, $pSender, $pArgs)
    ; An instance closed between its navigation and this event has no row to keep the outcome
    Local $iRow = _WV2EV_Row($pSender)
    If $iRow < 0 Then Return $WV2_S_OK

    Local $bSuccess = True
    If $pArgs <> 0 Then
        Local $tArgsVTable = DllStructCreate("ptr", $pArgs)
        Local $pArgsVTable = DllStructGetData($tArgsVTable, 1)
        Local $tArgsMethods = DllStructCreate("ptr[6]", $pArgsVTable)
        ; get_IsSuccess is at index 3
        Local $pGetIsSuccess = DllStructGetData($tArgsMethods, 1, 4)
        Local $aResult = DllCallAddress("long", $pGetIsSuccess, "ptr", $pArgs, "int*", 0)
        If Not @error And $aResult[0] = $WV2_S_OK Then $bSuccess = ($aResult[2] <> 0)
    EndIf

    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATED] = True
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_NAVIGATION_OK] = $bSuccess

    ; Call takes a name and a reference alike; "" is none
    Local $vCallback = $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_NAVIGATION]
    If $vCallback <> "" Then Call($vCallback, $bSuccess)
    Return $WV2_S_OK
EndFunc   ; ==> __WV2CB_NavigationCompleted_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_CreateNavigationCompletedHandler
; Description ...: Create the ICoreWebView2NavigationCompletedEventHandler (AutoIt-native,
;                  no WebView2Helper.dll required - same technique as the CapturePreview handler)
; Return values .: Success - Pointer to handler object
;                  Failure - 0 and sets @error
; Remarks .......: The handler stays alive for the process lifetime because WebView2 keeps a
;                  reference after add_NavigationCompleted.
; ===============================================================================================================================
Func _WV2CB_CreateNavigationCompletedHandler()
    ; Return existing handler if already created (reuse to avoid memory leaks)
    If IsDllStruct($__g_tWV2_NavCompleteHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_NavCompleteHandler)
        If $pExisting <> 0 Then
            Return $pExisting
        EndIf
    EndIf

    ; Register callbacks - store in GLOBAL variables so they persist!
    $__g_hWV2_CB_NavComplete_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2_CB_NavComplete_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_NavComplete_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_NavComplete_Invoke = DllCallbackRegister("__WV2CB_NavigationCompleted_Invoke", "long", "ptr;ptr;ptr")

    If @error Then
        ConsoleWrite("[WebView2] ERROR: Failed to register NavigationCompleted callbacks!" & @CRLF)
        Return SetError(1, 0, 0)
    EndIf

    $__g_tWV2_VT_NavCompleteHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_NavCompleteHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavComplete_QI), 1)
    DllStructSetData($__g_tWV2_VT_NavCompleteHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavComplete_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_NavCompleteHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavComplete_Release), 3)
    DllStructSetData($__g_tWV2_VT_NavCompleteHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavComplete_Invoke), 4)

    $__g_tWV2_NavCompleteHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_NavCompleteHandler, 1, DllStructGetPtr($__g_tWV2_VT_NavCompleteHandler))

    ConsoleWrite("[WebView2] Created NavigationCompleted handler at: " & DllStructGetPtr($__g_tWV2_NavCompleteHandler) & @CRLF)
    Return DllStructGetPtr($__g_tWV2_NavCompleteHandler)
EndFunc   ; ==> _WV2CB_CreateNavigationCompletedHandler

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2CB_WebMessageReceived_Invoke
; Description ...: Internal Invoke for the ICoreWebView2WebMessageReceivedEventHandler
;                   - reads the message from the event args: the string the page posted via
;                    window.chrome.webview.postMessage, or its JSON form for JSON posts
;                   - stores it as $__g_sWV2_LastWebMessage and queues it for the instance
;                    that posted it, for _WebView2_PollWebMessage (bounded FIFO, oldest
;                    dropped when full)
;                   - calls the callback the instance got from _WebView2_SetMessageCallback
; Remarks .......: Invoke(self, sender, args). The sender is the ICoreWebView2 whose page
;                  posted, on x64 a 64-bit pointer: it must be declared as ptr.
; ===============================================================================================================================
Func __WV2CB_WebMessageReceived_Invoke($pSelf, $pSender, $pArgs)
    ; An instance closed between posting and this event has no queue left
    Local $iRow = _WV2EV_Row($pSender)
    If $iRow < 0 Then Return $WV2_S_OK

    Local $sMessage = ""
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
    EndIf

    $__g_sWV2_LastWebMessage = $sMessage

    ; Bounded FIFO of the instance: when full, drop the oldest so a high-rate
    ; stream cannot grow the queue without limit
    If $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] >= $WV2EV_MESSAGE_SLOTS Then _WV2EV_ShiftMessages($iRow)
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGES + $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT]] = $sMessage
    $__g_aWV2EV_Table[$iRow][$WV2EV_COL_MESSAGE_COUNT] += 1

    Local $vCallback = $__g_aWV2EV_Table[$iRow][$WV2EV_COL_ON_MESSAGE]
    If $vCallback <> "" Then Call($vCallback, $sMessage)
    Return $WV2_S_OK
EndFunc   ; ==> __WV2CB_WebMessageReceived_Invoke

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
; End of WebView2_Events.au3
; ===============================================================================================================================
