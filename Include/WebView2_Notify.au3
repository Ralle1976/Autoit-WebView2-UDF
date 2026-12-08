#include-once
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Notify
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: The window on which the helper DLL reports how a creation ended
; Author(s) .....: Ralle1976
; =======================================================================================================================
;
; The handlers of WebView2Helper.dll report the end of an environment and of a
; controller through a window message. The pump of a wait only reads a message
; that nobody delivers first, and AutoIt delivers messages itself: in Sleep()
; and between its own statements. Sent to the window of the script, the message
; was gone at times, and a creation the runtime refused ended as a timeout after
; the whole wait. A success never depended on it: the wait reads the pointer the
; DLL keeps as well.
;
; So the DLL reports on a window of this file instead. Its window procedure
; keeps what arrives, whoever delivers the message. The window and its callback
; exist once per process, like the handlers, and are not given back: the DLL
; may still report while the script ends.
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
; Description ...: Window procedure of the notify window: keeps what the helper DLL reports
; Remarks .......: It runs whenever the message is delivered, also from inside a
;                  builtin of AutoIt, and does nothing but set what the waits in
;                  WebView2_Callbacks.au3 read.
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_NotifyProc($hWnd, $iMsg, $wParam, $lParam)
    Switch $iMsg
        Case $WM_WV2_ENVIRONMENT_CREATED
            $__g_bWV2_EnvironmentReady = True
            $__g_iWV2_EnvironmentResult = _WV2CB_SignedResult($wParam)
            If $__g_iWV2_EnvironmentResult = 0 Then $__g_pWV2_PendingEnvironment = $lParam
        Case $WM_WV2_CONTROLLER_CREATED
            $__g_bWV2_ControllerReady = True
            $__g_iWV2_ControllerResult = _WV2CB_SignedResult($wParam)
            If $__g_iWV2_ControllerResult = 0 Then $__g_pWV2_PendingController = $lParam
    EndSwitch

    Local $aResult = DllCall("user32.dll", "lresult", "CallWindowProcW", "ptr", $__g_pWV2_NotifyOldProc, "hwnd", $hWnd, _
            "uint", $iMsg, "wparam", $wParam, "lparam", $lParam)
    If @error Then Return 0
    Return $aResult[0]
EndFunc   ; ==> _WV2CB_NotifyProc

; ===============================================================================================================================
; End of WebView2_Notify.au3
; ===============================================================================================================================
