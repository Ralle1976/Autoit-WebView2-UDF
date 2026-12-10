#include-once
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Notify
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: The window of the helper DLL, and the waits for the end of a creation
; Author(s) .....: Ralle1976
; =======================================================================================================================
;
; The handlers of WebView2Helper.dll report the end of an environment and of a
; controller through a window message, on a window of this file. The pump of a
; wait only reads a message that nobody delivers first, and AutoIt delivers
; messages itself: in Sleep() and between its own statements. Sent to the
; window of the script, the message was gone at times, and a creation the
; runtime refused ended as a timeout after the whole wait.
;
; A window message is no answer though: any process of the user can post the
; two messages, with a pointer and a result code of its own. The message only
; wakes the waiting call. What the runtime answered is kept by the handler the
; DLL made for that creation, and the wait asks the DLL for it
; (WV2Helper_GetHandlerResult): the result code, the environment or the
; controller, and the CoreWebView2 of that controller. Without the DLL the
; handlers of AutoIt in WebView2_CreateHandlers.au3 keep the same in the
; globals, and the wait reads those.
;
; The window and its callback exist once per process, like the handlers, and
; are not given back: the DLL may still report while the script ends.
;
; ===============================================================================================================================

Global $__g_hWV2_NotifyWnd = 0
Global $__g_hWV2_NotifyProc = 0      ; the callback; it has to live as long as the window
Global $__g_pWV2_NotifyOldProc = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_NotifyWindow
; Description ...: The window the handlers of the helper DLL report on
; Syntax ........: _WV2CB_NotifyWindow()
; Return values .: Success - The window handle, the same one for every call
;                  Failure - 0 and sets @error (1 = no window, 2 = no callback, 3 = the window got no procedure of the UDF)
; Remarks .......: Without the window the handlers report on the window of the
;                  script, the way they did before.
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_NotifyWindow()
    If $__g_hWV2_NotifyWnd <> 0 Then Return $__g_hWV2_NotifyWnd

    ; A message-only window of a system class: it has no place on the screen and gets no broadcast
    Local $aWnd = DllCall("user32.dll", "hwnd", "CreateWindowExW", "dword", 0, "wstr", "STATIC", "wstr", "", _
            "dword", 0, "int", 0, "int", 0, "int", 0, "int", 0, "ptr", Ptr(-3), "ptr", 0, "ptr", 0, "ptr", 0)
    If @error Or $aWnd[0] = 0 Then Return SetError(1, 0, 0)
    Local $hWnd = $aWnd[0]

    $__g_hWV2_NotifyProc = DllCallbackRegister("_WV2CB_NotifyProc", "lresult", "hwnd;uint;wparam;lparam")
    If @error Then $__g_hWV2_NotifyProc = 0
    If $__g_hWV2_NotifyProc = 0 Then
        DllCall("user32.dll", "bool", "DestroyWindow", "hwnd", $hWnd)
        Return SetError(2, 0, 0)
    EndIf

    ; GWLP_WNDPROC = -4; on x86 SetWindowLongPtrW is a macro and not there to call
    If @AutoItX64 Then
        $aWnd = DllCall("user32.dll", "ptr", "SetWindowLongPtrW", "hwnd", $hWnd, "int", -4, "ptr", DllCallbackGetPtr($__g_hWV2_NotifyProc))
    Else
        $aWnd = DllCall("user32.dll", "long", "SetWindowLongW", "hwnd", $hWnd, "int", -4, "long", DllCallbackGetPtr($__g_hWV2_NotifyProc))
    EndIf
    Local $iCallError = @error
    ; A window of a system class had a procedure before, so 0 means the call did not take
    If $iCallError Or $aWnd[0] = 0 Then
        DllCall("user32.dll", "bool", "DestroyWindow", "hwnd", $hWnd)
        Return SetError(3, $iCallError, 0)
    EndIf

    $__g_pWV2_NotifyOldProc = Ptr($aWnd[0])
    $__g_hWV2_NotifyWnd = $hWnd
    Return $hWnd
EndFunc   ; ==> _WV2CB_NotifyWindow

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_NotifyProc
; Description ...: Window procedure of the notify window: hands every message on
; Remarks .......: It reads nothing out of a message. The two messages of a
;                  creation could be posted by any process, so what they carry
;                  is worth nothing: the waits below ask the handler of the
;                  helper DLL instead. scripts/check_udf_rules.py keeps this
;                  procedure from reading $wParam or $lParam.
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_NotifyProc($hWnd, $iMsg, $wParam, $lParam)
    Local $aResult = DllCall("user32.dll", "lresult", "CallWindowProcW", "ptr", $__g_pWV2_NotifyOldProc, "hwnd", $hWnd, _
            "uint", $iMsg, "wparam", $wParam, "lparam", $lParam)
    If @error Then Return 0
    Return $aResult[0]
EndFunc   ; ==> _WV2CB_NotifyProc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_HandlerAnswer
; Description ...: Whether the runtime called a completed handler of the helper DLL, and what it handed it
; Syntax ........: _WV2CB_HandlerAnswer($pHandler, ByRef $iResult, ByRef $pObject, ByRef $pWebView)
; Parameters ....: $pHandler  - A handler _WV2CB_CreateEnvironmentHandler or _WV2CB_CreateControllerHandler
;                            had the DLL make
;                  $iResult  - The HRESULT the runtime called the handler with
;                  $pObject  - The environment or the controller it was handed
;                  $pWebView - The CoreWebView2 of that controller; 0 for an environment
; Return values .: True - The runtime called the handler
;                  False - It did not yet, or sets @error to 1 when the DLL did not answer the call
; Remarks .......: Asked for the handler of one creation, it answers what that
;                  creation was handed: a late answer of an earlier one is not
;                  taken for it, whatever order the answers arrive in.
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_HandlerAnswer($pHandler, ByRef $iResult, ByRef $pObject, ByRef $pWebView)
    $iResult = 0
    $pObject = 0
    $pWebView = 0
    Local $aAnswer = DllCall($__g_hWV2_HelperDll, "bool", "WV2Helper_GetHandlerResult", "ptr", $pHandler, _
            "long*", 0, "ptr*", 0, "ptr*", 0)
    If @error Then Return SetError(1, 0, False)
    $iResult = $aAnswer[2]
    $pObject = $aAnswer[3]
    $pWebView = $aAnswer[4]
    Return SetError(0, 0, $aAnswer[0])
EndFunc   ; ==> _WV2CB_HandlerAnswer

; ===============================================================================================================================
; Wait Functions
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_WaitForEnvironment
; Description ...: Wait for the environment the runtime hands the handler of this creation
; Syntax ........: _WV2CB_WaitForEnvironment([$iTimeout = 10000])
; Parameters ....: $iTimeout - [optional] Timeout in milliseconds. Default is 10000.
; Return values .: Success - Pointer to ICoreWebView2Environment
;                  Failure - 0 and sets @error (1 = timeout, 2 = the runtime refused the
;                            creation, @extended = the HRESULT it refused with)
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_WaitForEnvironment($iTimeout = 10000)
    Local $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")
    Local $iResult = 0, $pEnvironment = 0, $pWebView2 = 0

    While True
        ; Messages are delivered because the runtime calls its handler through them
        _WV2CB_Pump($tMSG)
        If $__g_pWV2_EnvironmentHandler <> 0 Then
            If _WV2CB_HandlerAnswer($__g_pWV2_EnvironmentHandler, $iResult, $pEnvironment, $pWebView2) Then
                $__g_iWV2_EnvironmentResult = $iResult
                If $iResult <> 0 Then Return SetError(2, $iResult, 0)
                ; The runtime answered without an environment: there is none to hand out
                If $pEnvironment = 0 Then Return SetError(2, 0, 0)
                $__g_pWV2_PendingEnvironment = $pEnvironment
                $__g_bWV2_EnvironmentReady = True
                ExitLoop
            EndIf
        ElseIf $__g_bWV2_EnvironmentReady Then
            ; The handlers of AutoIt report a refusal without an environment
            If $__g_pWV2_PendingEnvironment = 0 Then Return SetError(2, $__g_iWV2_EnvironmentResult, 0)
            ExitLoop
        EndIf
        If TimerDiff($hTimer) > $iTimeout Then Return SetError(1, 0, 0)
        Sleep(10)
    WEnd

    Return $__g_pWV2_PendingEnvironment
EndFunc   ; ==> _WV2CB_WaitForEnvironment

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_WaitForController
; Description ...: Wait for the controller the runtime hands the handler of this creation
; Syntax ........: _WV2CB_WaitForController([$iTimeout = 10000])
; Parameters ....: $iTimeout - [optional] Timeout in milliseconds. Default is 10000.
; Return values .: Success - Pointer to ICoreWebView2Controller
;                  Failure - 0 and sets @error (1 = timeout, 2 = the runtime refused the
;                            creation, @extended = the HRESULT it refused with)
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_WaitForController($iTimeout = 10000)
    Local $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")
    Local $iResult = 0, $pController = 0, $pWebView2 = 0

    While True
        ; Messages are delivered because the runtime calls its handler through them
        _WV2CB_Pump($tMSG)
        If $__g_pWV2_ControllerHandler <> 0 Then
            If _WV2CB_HandlerAnswer($__g_pWV2_ControllerHandler, $iResult, $pController, $pWebView2) Then
                $__g_iWV2_ControllerResult = $iResult
                If $iResult <> 0 Then Return SetError(2, $iResult, 0)
                ; The runtime answered without a controller: there is none to hand out
                If $pController = 0 Then Return SetError(2, 0, 0)
                $__g_pWV2_PendingController = $pController
                $__g_pWV2_PendingWebView2 = $pWebView2
                $__g_bWV2_ControllerReady = True
                ExitLoop
            EndIf
        ElseIf $__g_bWV2_ControllerReady Then
            ; The handlers of AutoIt report a refusal without a controller
            If $__g_pWV2_PendingController = 0 Then Return SetError(2, $__g_iWV2_ControllerResult, 0)
            ExitLoop
        EndIf
        If TimerDiff($hTimer) > $iTimeout Then Return SetError(1, 0, 0)
        Sleep(10)
    WEnd

    Return $__g_pWV2_PendingController
EndFunc   ; ==> _WV2CB_WaitForController

; Delivers the messages of the thread: the runtime calls a handler through a message
Func _WV2CB_Pump(ByRef $tMSG)
    While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
        _WV2CB_TranslateMessage($tMSG)
        _WV2CB_DispatchMessage($tMSG)
    WEnd
EndFunc   ; ==> _WV2CB_Pump

; ===============================================================================================================================
; End of WebView2_Notify.au3
; ===============================================================================================================================
