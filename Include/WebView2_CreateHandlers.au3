#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Notify.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_CreateHandlers
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Completed handlers for creating the WebView2 environment and controller
; Author(s) .....: Ralle1976
; =======================================================================================================================
;
; _WebView2_Create passes the loader a completed handler for the environment and
; one for the controller. Without the DLL both exist once per process.
;
; With WebView2Helper.dll the handler is made by the DLL: it keeps what the
; runtime handed it, and the wait in WebView2_Notify.au3 asks the DLL for it.
; The window message the DLL posts only wakes the wait; any process can post
; it. Without the DLL the handlers below take over: an AutoIt callback behind a
; COM vtable, and the wait reads the globals.
;
; The loader releases the environment and the controller it hands to a completed
; handler as soon as the handler returns. The UDF keeps both for the lifetime of
; the process and releases no COM pointer, so the AutoIt handlers hold a
; reference of their own: one per creation, never given back.
;
; =======================================================================================================================

; ===============================================================================================================================
; Handler Creation Functions - Using Helper DLL
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_CreateEnvironmentHandler
; Description ...: Create the environment creation completed handler
; Syntax ........: _WV2CB_CreateEnvironmentHandler([$hNotifyWnd = 0])
; Parameters ....: $hNotifyWnd - [optional] Window handle for notifications
; Return values .: Success - Pointer to handler object
;                  Failure - 0, from the AutoIt callback; that is also taken when the
;                  call of the helper DLL fails, without a set @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_CreateEnvironmentHandler($hNotifyWnd = 0)
    ConsoleWrite("[WebView2] _WV2CB_CreateEnvironmentHandler called with hWnd: " & $hNotifyWnd & @CRLF)

    ; Try Helper DLL first - it handles COM threading correctly
    If _WV2CB_IsHelperAvailable() Then
        ConsoleWrite("[WebView2] Using Helper DLL for Environment handler" & @CRLF)
        Local $hNotify = _WV2CB_NotifyWindow()
        If $hNotify <> 0 Then
            $hNotifyWnd = $hNotify
        Else
            ; On the window of the script the report can get lost, and a refused
            ; creation then looks like one that never answered: say which window is in use
            ConsoleWrite("[WebView2] No window of the UDF: the helper DLL reports on the window of the script" & @CRLF)
        EndIf
        Local $aResult = DllCall($__g_hWV2_HelperDll, "ptr", "WV2Helper_CreateEnvironmentHandler", "hwnd", $hNotifyWnd)
        If Not @error And $aResult[0] <> 0 Then
            ConsoleWrite("[WebView2] Helper Environment handler created: " & $aResult[0] & @CRLF)
            $__g_pWV2_EnvironmentHandler = $aResult[0]
            Return $aResult[0]
        EndIf
        ConsoleWrite("[WebView2] Helper DLL failed, falling back to AutoIt" & @CRLF)
    EndIf

    ; Fallback to AutoIt callback
    ConsoleWrite("[WebView2] Using AutoIt callback for Environment handler" & @CRLF)
    $__g_pWV2_EnvironmentHandler = 0
    Return _WV2CB_CreateEnvironmentHandler_AutoIt()
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_CreateControllerHandler
; Description ...: Create the controller creation completed handler
; Syntax ........: _WV2CB_CreateControllerHandler([$hNotifyWnd = 0])
; Parameters ....: $hNotifyWnd - [optional] Window handle for notifications
; Return values .: Success - Pointer to handler object
;                  Failure - 0, from the AutoIt callback; that is also taken when the
;                  call of the helper DLL fails, without a set @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_CreateControllerHandler($hNotifyWnd = 0)
    ConsoleWrite("[WebView2] _WV2CB_CreateControllerHandler called with hWnd: " & $hNotifyWnd & @CRLF)

    ; Try Helper DLL first - it handles COM threading correctly
    If _WV2CB_IsHelperAvailable() Then
        ConsoleWrite("[WebView2] Using Helper DLL for Controller handler" & @CRLF)
        Local $hNotify = _WV2CB_NotifyWindow()
        If $hNotify <> 0 Then
            $hNotifyWnd = $hNotify
        Else
            ; On the window of the script the report can get lost, and a refused
            ; creation then looks like one that never answered: say which window is in use
            ConsoleWrite("[WebView2] No window of the UDF: the helper DLL reports on the window of the script" & @CRLF)
        EndIf
        Local $aResult = DllCall($__g_hWV2_HelperDll, "ptr", "WV2Helper_CreateControllerHandler", "hwnd", $hNotifyWnd)
        If Not @error And $aResult[0] <> 0 Then
            ConsoleWrite("[WebView2] Helper Controller handler created: " & $aResult[0] & @CRLF)
            $__g_pWV2_ControllerHandler = $aResult[0]
            Return $aResult[0]
        EndIf
        ConsoleWrite("[WebView2] Helper DLL failed, falling back to AutoIt" & @CRLF)
    EndIf

    ; Fallback to AutoIt callback
    ConsoleWrite("[WebView2] Using AutoIt callback for Controller handler" & @CRLF)
    $__g_pWV2_ControllerHandler = 0
    Return _WV2CB_CreateControllerHandler_AutoIt()
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_ResetCreationState
; Description ...: Clear the pending pointers, the ready flags and the results of a creation that starts
; Remarks .......: Only that. The navigation state, the callback names and the
;                  message queues are kept per instance in WebView2_Events.au3 and
;                  stay as they are: clearing them here once made a second
;                  _WebView2_Create drop the messages of the first instance.
; ===============================================================================================================================
Func _WV2CB_ResetCreationState()
    $__g_pWV2_PendingEnvironment = 0
    $__g_pWV2_PendingController = 0
    $__g_pWV2_PendingWebView2 = 0
    $__g_bWV2_EnvironmentReady = False
    $__g_bWV2_ControllerReady = False
    $__g_iWV2_EnvironmentResult = 0
    $__g_iWV2_ControllerResult = 0
    $__g_pWV2_EnvironmentHandler = 0
    $__g_pWV2_ControllerHandler = 0
EndFunc   ; ==> _WV2CB_ResetCreationState

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_FenceControllerState
; Description ...: Put away what is kept for a controller, before the runtime is asked for one
; Remarks .......: Nothing is asked of the runtime yet at that point, so what is kept
;                  for a controller is a late answer of an earlier creation, delivered
;                  while the environment of this one was created. Taken for the answer
;                  of this creation, it ended the wait at once with the old result.
;                  It matters for the handlers of AutoIt only, which exist once per
;                  process: the helper DLL keeps the answer per handler, and an
;                  answer of another creation does not reach this one. The handler
;                  of the creation that runs was made before, and stays.
; ===============================================================================================================================
Func _WV2CB_FenceControllerState()
    $__g_bWV2_ControllerReady = False
    $__g_pWV2_PendingController = 0
    $__g_pWV2_PendingWebView2 = 0
    $__g_iWV2_ControllerResult = 0
EndFunc   ; ==> _WV2CB_FenceControllerState

; ===============================================================================================================================
; AutoIt Fallback Callbacks (for when helper DLL is not available)
; ===============================================================================================================================

; The handler objects, one per process, kept for the lifetime of the process
Global $__g_tWV2_VT_EnvironmentHandler = 0
Global $__g_tWV2_EnvironmentHandler = 0
Global $__g_tWV2_VT_ControllerHandler = 0
Global $__g_tWV2_ControllerHandler = 0

; Global DllCallback handles - MUST persist or callbacks crash!
; Environment Handler
Global $__g_hWV2_CB_Env_QI = 0
Global $__g_hWV2_CB_Env_AddRef = 0
Global $__g_hWV2_CB_Env_Release = 0
Global $__g_hWV2_CB_Env_Invoke = 0
; Controller Handler
Global $__g_hWV2_CB_Ctrl_QI = 0
Global $__g_hWV2_CB_Ctrl_AddRef = 0
Global $__g_hWV2_CB_Ctrl_Release = 0
Global $__g_hWV2_CB_Ctrl_Invoke = 0

Func __WV2CB_EnvironmentCompleted_Invoke($pSelf, $hResult, $pEnvironment)
    If $hResult = $WV2_S_OK And $pEnvironment <> 0 Then
        ; Keeps the environment alive after the callback: the UDF uses it later
        Local $tVTable = DllStructCreate("ptr", $pEnvironment)
        Local $pVTable = DllStructGetData($tVTable, 1)
        Local $tMethods = DllStructCreate("ptr[8]", $pVTable)
        ; AddRef is at index 1
        Local $pAddRef = DllStructGetData($tMethods, 1, 2)
        DllCallAddress("ulong", $pAddRef, "ptr", $pEnvironment)
        $__g_pWV2_PendingEnvironment = $pEnvironment
    Else
        ; The runtime refused: keep the code, _WebView2_Create reports it instead of a timeout
        $__g_iWV2_EnvironmentResult = $hResult
    EndIf
    $__g_bWV2_EnvironmentReady = True
    Return $WV2_S_OK
EndFunc

Func __WV2CB_ControllerCompleted_Invoke($pSelf, $hResult, $pController)
    If $hResult = $WV2_S_OK And $pController <> 0 Then
        ; Keeps the controller alive after the callback: the UDF uses it later
        Local $tVTable = DllStructCreate("ptr", $pController)
        Local $pVTable = DllStructGetData($tVTable, 1)
        Local $tMethods = DllStructCreate("ptr[26]", $pVTable)
        ; AddRef is at index 1
        Local $pAddRef = DllStructGetData($tMethods, 1, 2)
        DllCallAddress("ulong", $pAddRef, "ptr", $pController)
        $__g_pWV2_PendingController = $pController
    Else
        ; The runtime refused: keep the code, _WebView2_Create reports it instead of a timeout
        $__g_iWV2_ControllerResult = $hResult
    EndIf
    $__g_bWV2_ControllerReady = True
    Return $WV2_S_OK
EndFunc

Func _WV2CB_CreateEnvironmentHandler_AutoIt()
    ; Return existing handler if already created (reuse to avoid memory leaks)
    If IsDllStruct($__g_tWV2_EnvironmentHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_EnvironmentHandler)
        If $pExisting <> 0 Then
            ConsoleWrite("[WebView2] Reusing existing Environment handler: " & $pExisting & @CRLF)
            Return $pExisting
        EndIf
    EndIf

    ; Register callbacks - store in GLOBAL variables so they persist!
    $__g_hWV2_CB_Env_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2_CB_Env_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_Env_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_Env_Invoke = DllCallbackRegister("__WV2CB_EnvironmentCompleted_Invoke", "long", "ptr;long;ptr")

    If @error Then
        ConsoleWrite("[WebView2] ERROR: Failed to register Environment callbacks!" & @CRLF)
        Return SetError(1, 0, 0)
    EndIf

    $__g_tWV2_VT_EnvironmentHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_EnvironmentHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Env_QI), 1)
    DllStructSetData($__g_tWV2_VT_EnvironmentHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Env_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_EnvironmentHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Env_Release), 3)
    DllStructSetData($__g_tWV2_VT_EnvironmentHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Env_Invoke), 4)

    $__g_tWV2_EnvironmentHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_EnvironmentHandler, 1, DllStructGetPtr($__g_tWV2_VT_EnvironmentHandler))

    ConsoleWrite("[WebView2] Created Environment handler at: " & DllStructGetPtr($__g_tWV2_EnvironmentHandler) & @CRLF)
    Return DllStructGetPtr($__g_tWV2_EnvironmentHandler)
EndFunc

Func _WV2CB_CreateControllerHandler_AutoIt()
    ; Return existing handler if already created (reuse to avoid memory leaks)
    If IsDllStruct($__g_tWV2_ControllerHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_ControllerHandler)
        If $pExisting <> 0 Then
            ConsoleWrite("[WebView2] Reusing existing Controller handler: " & $pExisting & @CRLF)
            Return $pExisting
        EndIf
    EndIf

    ; Register callbacks - store in GLOBAL variables so they persist!
    $__g_hWV2_CB_Ctrl_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2_CB_Ctrl_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_Ctrl_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_Ctrl_Invoke = DllCallbackRegister("__WV2CB_ControllerCompleted_Invoke", "long", "ptr;long;ptr")

    If @error Then
        ConsoleWrite("[WebView2] ERROR: Failed to register Controller callbacks!" & @CRLF)
        Return SetError(1, 0, 0)
    EndIf

    $__g_tWV2_VT_ControllerHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_ControllerHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Ctrl_QI), 1)
    DllStructSetData($__g_tWV2_VT_ControllerHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Ctrl_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_ControllerHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Ctrl_Release), 3)
    DllStructSetData($__g_tWV2_VT_ControllerHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Ctrl_Invoke), 4)

    $__g_tWV2_ControllerHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_ControllerHandler, 1, DllStructGetPtr($__g_tWV2_VT_ControllerHandler))

    ConsoleWrite("[WebView2] Created Controller handler at: " & DllStructGetPtr($__g_tWV2_ControllerHandler) & @CRLF)
    Return DllStructGetPtr($__g_tWV2_ControllerHandler)
EndFunc

; ===============================================================================================================================
; End of WebView2_CreateHandlers.au3
; ===============================================================================================================================
