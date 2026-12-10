#include-once
#include "WebView2_COM.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Callbacks
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Callback handlers for native Microsoft Edge WebView2
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; This file implements COM callback handlers for WebView2 async operations.
; It uses WebView2Helper.dll for proper COM callback support and
; communicates via Windows messages.
;
; The DLL is used only when it answers WV2Helper_GetHandlerResult: a wait in
; WebView2_Notify.au3 takes the answer of the runtime from the handler the DLL
; made for that creation, never out of a window message. A DLL older than that
; is not used, and the handlers of AutoIt take over.
;
; The completed handlers for creating the environment and the controller live in
; WebView2_CreateHandlers.au3, the navigation and web message handlers in
; WebView2_Events.au3, the handler of a script in WebView2_ScriptQueue.au3.
;
; ===============================================================================================================================

; #VARIABLES# ===================================================================================================================
; False keeps the UDF from loading WebView2Helper.dll: every handler is then an
; AutoIt callback, which is the path a script takes without the DLL. Set it after
; the include and before the first WebView2 function.
Global $WV2_USE_HELPER_DLL = True

; Helper DLL handle
Global $__g_hWV2_HelperDll = 0
Global $__g_sWV2_HelperPath = ""

; Pending async operation data
Global $__g_bWV2_Creating = False       ; a creation waits for the runtime, a second one is refused meanwhile
Global $__g_pWV2_PendingEnvironment = 0
Global $__g_iWV2_EnvironmentResult = 0  ; HRESULT the environment handler reported
Global $__g_pWV2_PendingController = 0
Global $__g_iWV2_ControllerResult = 0   ; HRESULT the controller handler reported
; The handlers the helper DLL made for the creation that runs; 0 when the
; handlers of AutoIt take over and report through the globals above
Global $__g_pWV2_EnvironmentHandler = 0
Global $__g_pWV2_ControllerHandler = 0
Global $__g_pWV2_PendingWebView2 = 0
Global $__g_iWV2_CaptureResult = 0
Global $__g_sWV2_LastWebMessage = ""
Global $__g_sWV2_DocumentTitle = ""
Global $__g_bWV2_IsLoading = False

; Synchronization flags
Global $__g_bWV2_EnvironmentReady = False
Global $__g_bWV2_ControllerReady = False
Global $__g_bWV2_CaptureComplete = False

; Event callback functions (user-defined)
Global $__g_fWV2_OnEnvironmentCreated = 0
Global $__g_fWV2_OnControllerCreated = 0

; Window message IDs (must match WebView2Helper.c). The two of a creation only
; wake a wait: any process can post them, so the UDF reads nothing out of them
Global Const $WM_WV2_ENVIRONMENT_CREATED = 0x8000 + 100  ; WM_APP + 100
Global Const $WM_WV2_CONTROLLER_CREATED = 0x8000 + 101
Global Const $WM_WV2_NAVIGATION_COMPLETED = 0x8000 + 102
Global Const $WM_WV2_WEB_MESSAGE_RECEIVED = 0x8000 + 103
Global Const $WM_WV2_SCRIPT_COMPLETED = 0x8000 + 104   ; the helper reports a script; the UDF answers with its own handler
; ===============================================================================================================================

; ===============================================================================================================================
; Helper DLL Management
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_LoadHelperDll
; Description ...: Find and load WebView2Helper.dll
; Syntax ........: _WV2CB_LoadHelperDll([$sPath = ""])
; Parameters ....: $sPath - [optional] Path to WebView2Helper.dll; a relative path counts from @ScriptDir
; Return values .: Success - Handle to loaded DLL
;                  Failure - 0 and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_LoadHelperDll($sPath = "")
    ; A helper that is loaded stays in use: the switch keeps the UDF from loading
    ; the DLL, it does not put away one that is loaded already
    If $__g_hWV2_HelperDll > 0 Then Return $__g_hWV2_HelperDll
    If Not $WV2_USE_HELPER_DLL Then Return SetError(1, 0, 0)

    ; Detect AutoIt architecture (x86 or x64)
    Local $sArch = @AutoItX64 ? "_x64" : "_x86"

    ; A path of the script counts from the folder of the script, never from the working directory.
    ; The system folder and the profile are not searched: any program can put a DLL there
    If $sPath <> "" And StringMid($sPath, 2, 1) <> ":" And StringLeft($sPath, 2) <> "\\" Then $sPath = @ScriptDir & "\" & $sPath
    ; Search paths for WebView2Helper.dll - try architecture-specific first
    ; Supports: ScriptDir, bin/, ../bin/, ../../bin/, ../../../bin/ (for Extensions), Include/, ../Include/
    Local $aPaths[15] = [ _
        $sPath, _
        @ScriptDir & "\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\WebView2Helper.dll", _
        @ScriptDir & "\bin\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\bin\WebView2Helper.dll", _
        @ScriptDir & "\..\bin\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\..\bin\WebView2Helper.dll", _
        @ScriptDir & "\..\..\bin\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\..\..\bin\WebView2Helper.dll", _
        @ScriptDir & "\..\..\..\bin\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\..\..\..\bin\WebView2Helper.dll", _
        @ScriptDir & "\Include\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\Include\WebView2Helper.dll", _
        @ScriptDir & "\..\Include\WebView2Helper" & $sArch & ".dll", _
        @ScriptDir & "\..\Include\WebView2Helper.dll" _
    ]

    ; Try each path. The handle is kept only when DllOpen succeeded: DllOpen answers
    ; -1 for a file that is there but is no DLL for this architecture
    Local $iTooOld = 0
    For $i = 0 To UBound($aPaths) - 1
        If $aPaths[$i] = "" Then ContinueLoop
        If $i = 0 Then ConsoleWrite("[WebView2] Warning: " & $aPaths[0] & " is not there (a relative path counts from the folder of the script)" & @CRLF)
        If FileExists($aPaths[$i]) Then
            Local $hDll = DllOpen($aPaths[$i])
            If $hDll > 0 Then
                $__g_hWV2_HelperDll = $hDll
                ; A DLL older than this UDF lacks the export (DllCall answers error 3)
                ; and is not used: the waits depend on it
                DllCall($__g_hWV2_HelperDll, "bool", "WV2Helper_GetHandlerResult", "ptr", 0, "long*", 0, "ptr*", 0, "ptr*", 0)
                If @error Then
                    $__g_hWV2_HelperDll = 0
                    DllClose($hDll)
                    $iTooOld += 1
                    ConsoleWrite("[WebView2] Warning: " & $aPaths[$i] & " is older than this UDF, the handlers of AutoIt take over" & @CRLF)
                    ContinueLoop
                EndIf
                $__g_sWV2_HelperPath = $aPaths[$i]
                ConsoleWrite("[WebView2] Loaded Helper DLL: " & $aPaths[$i] & " (AutoIt " & (@AutoItX64 ? "x64" : "x86") & ")" & @CRLF)
                Return $hDll
            EndIf
            ConsoleWrite("[WebView2] Warning: " & $aPaths[$i] & " is there but does not load: a DLL for the other architecture?" & @CRLF)
        EndIf
    Next

    ConsoleWrite("[WebView2] Warning: WebView2Helper.dll not found for " & (@AutoItX64 ? "x64" : "x86") & " architecture!" & _
            ($iTooOld > 0 ? " The one that is there is older than this UDF." : "") & _
            " Looked in the folder of the script and in bin and Include there and above it." & @CRLF)
    Return SetError(1, 0, 0)
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_IsHelperAvailable
; Description ...: Check if WebView2Helper.dll is available
; Syntax ........: _WV2CB_IsHelperAvailable()
; Return values .: True if helper DLL is available, False otherwise
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_IsHelperAvailable()
    If $__g_hWV2_HelperDll > 0 Then Return True

    _WV2CB_LoadHelperDll()
    Return ($__g_hWV2_HelperDll > 0)
EndFunc

; ===============================================================================================================================
; Wait Functions
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_WaitForCapture
; Description ...: Wait for a CapturePreview operation to complete
; Syntax ........: _WV2CB_WaitForCapture([$iTimeout = 10000])
; Parameters ....: $iTimeout - [optional] Timeout in milliseconds. Default is 10000.
; Return values .: Success - True
;                  Failure - False and sets @error (1 = timeout)
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_WaitForCapture($iTimeout = 10000)
    Local $hTimer = TimerInit()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")

    While Not $__g_bWV2_CaptureComplete
        ; Pump Windows messages so the completed handler can fire on the UI thread
        While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
            _WV2CB_TranslateMessage($tMSG)
            _WV2CB_DispatchMessage($tMSG)
        WEnd

        Sleep(10)
        If TimerDiff($hTimer) > $iTimeout Then
            Return SetError(1, 0, False)
        EndIf
    WEnd

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_GetLastWebMessage
; Description ...: Get the last received web message
; Syntax ........: _WV2CB_GetLastWebMessage()
; Return values .: The last web message string
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_GetLastWebMessage()
    If $__g_hWV2_HelperDll <> 0 Then
        Local $aResult = DllCall($__g_hWV2_HelperDll, "wstr", "WV2Helper_GetLastMessage")
        If Not @error Then
            Return $aResult[0]
        EndIf
    EndIf
    Return $__g_sWV2_LastWebMessage
EndFunc

; ===============================================================================================================================
; Internal Helper Functions
; ===============================================================================================================================

Func _WV2CB_PeekMessage(ByRef $tMSG, $hWnd, $iMsgMin, $iMsgMax, $iRemove)
    Local $aResult = DllCall("user32.dll", "bool", "PeekMessageW", "struct*", $tMSG, "hwnd", $hWnd, "uint", $iMsgMin, "uint", $iMsgMax, "uint", $iRemove)
    If @error Then Return False
    Return $aResult[0]
EndFunc

Func _WV2CB_TranslateMessage(ByRef $tMSG)
    DllCall("user32.dll", "bool", "TranslateMessage", "struct*", $tMSG)
EndFunc

Func _WV2CB_DispatchMessage(ByRef $tMSG)
    DllCall("user32.dll", "lresult", "DispatchMessageW", "struct*", $tMSG)
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_Initialize
; Description ...: Initialize the callback system
; Syntax ........: _WV2CB_Initialize($hNotifyWnd)
; Parameters ....: $hNotifyWnd - Window handle for receiving WebView2 notifications
; Return values .: True when the helper DLL is in use, False when the AutoIt handlers take over
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_Initialize($hNotifyWnd)
    ConsoleWrite("[WebView2] _WV2CB_Initialize called with hWnd: " & $hNotifyWnd & @CRLF)

    If Not _WV2CB_LoadHelperDll() Then
        ConsoleWrite("[WebView2] Warning: WebView2Helper.dll " & ($WV2_USE_HELPER_DLL ? "not found" : "is off") & ", using fallback mode" & @CRLF)
        Return False
    EndIf

    ConsoleWrite("[WebView2] Calling WV2Helper_Initialize..." & @CRLF)
    Local $aResult = DllCall($__g_hWV2_HelperDll, "bool", "WV2Helper_Initialize", "hwnd", $hNotifyWnd)
    ; DllCall answers no array when it fails, so @error is read before the result is
    Local $iError = @error
    If $iError Then
        ConsoleWrite("[WebView2] WV2Helper_Initialize FAILED with DllCall error " & $iError & "!" & @CRLF)
        Return False
    EndIf
    ConsoleWrite("[WebView2] WV2Helper_Initialize @error=0 result=" & ($aResult[0] ? "True" : "False") & @CRLF)

    If Not $aResult[0] Then
        ConsoleWrite("[WebView2] WV2Helper_Initialize FAILED!" & @CRLF)
        Return False
    EndIf

    ConsoleWrite("[WebView2] WV2Helper_Initialize OK" & @CRLF)
    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_Cleanup
; Description ...: Cleanup the callback system
; Syntax ........: _WV2CB_Cleanup()
; Parameters ....: None
; Return values .: None
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WV2CB_Cleanup()
    If $__g_hWV2_HelperDll <> 0 Then
        DllCall($__g_hWV2_HelperDll, "none", "WV2Helper_Cleanup")
        DllClose($__g_hWV2_HelperDll)
        $__g_hWV2_HelperDll = 0
    EndIf
EndFunc

; ===============================================================================================================================
; AutoIt Fallback Callbacks (for when helper DLL is not available)
; These may not work with all WebView2 versions due to COM threading issues
; ===============================================================================================================================

; Global variables for AutoIt callbacks
Global $__g_iWV2_RefCount = 1

; Global DllCallback handles - MUST persist or callbacks crash!
; Script Handler of WebView2_Script.au3 (AddScriptToExecuteOnDocumentCreated). The
; handler of ExecuteScript lives in WebView2_ScriptQueue.au3 under its own names.
Global $__g_hWV2_CB_Script_QI = 0
Global $__g_hWV2_CB_Script_AddRef = 0
Global $__g_hWV2_CB_Script_Release = 0
Global $__g_hWV2_CB_Script_Invoke = 0
; Capture Preview Handler
Global $__g_hWV2_CB_Capture_QI = 0
Global $__g_hWV2_CB_Capture_AddRef = 0
Global $__g_hWV2_CB_Capture_Release = 0
Global $__g_hWV2_CB_Capture_Invoke = 0
Global $__g_tWV2_VT_CaptureHandler = 0
Global $__g_tWV2_CaptureHandler = 0
; IUnknown Implementation
Func __WV2CB_QueryInterface($pSelf, $pRIID, $ppvObject)
    Local $tRIID = DllStructCreate($tagWV2_GUID, $pRIID)
    Local $tIID_IUnknown = _WV2COM_StringToGUID($sIID_IUnknown)

    If _WV2COM_CompareGUID($tRIID, $tIID_IUnknown) Then
        Local $tOut = DllStructCreate("ptr", $ppvObject)
        DllStructSetData($tOut, 1, $pSelf)
        __WV2CB_AddRef($pSelf)
        Return $WV2_S_OK
    EndIf

    Local $tOut = DllStructCreate("ptr", $ppvObject)
    DllStructSetData($tOut, 1, 0)
    Return $WV2_E_NOINTERFACE
EndFunc

Func __WV2CB_AddRef($pSelf)
    $__g_iWV2_RefCount += 1
    Return $__g_iWV2_RefCount
EndFunc

Func __WV2CB_Release($pSelf)
    $__g_iWV2_RefCount -= 1
    If $__g_iWV2_RefCount <= 0 Then $__g_iWV2_RefCount = 0
    Return $__g_iWV2_RefCount
EndFunc

Func __WV2CB_CapturePreviewCompleted_Invoke($pSelf, $hResult)
    $__g_iWV2_CaptureResult = $hResult
    $__g_bWV2_CaptureComplete = True
    Return $WV2_S_OK
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2CB_CreateCapturePreviewHandler
; Description ...: Create the CapturePreview completed handler (ICoreWebView2CapturePreviewCompletedHandler)
; Syntax ........: _WV2CB_CreateCapturePreviewHandler()
; Parameters ....: None
; Return values .: Success - Pointer to handler object
;                  Failure - 0 and sets @error
; Author ........: Ralle1976
; Remarks .......: The handler reports the HRESULT of the capture via $__g_iWV2_CaptureResult
;                  and signals completion through $__g_bWV2_CaptureComplete. One capture
;                  operation may be in flight at a time (shared handler object).
; ===============================================================================================================================
Func _WV2CB_CreateCapturePreviewHandler()
    ; Return existing handler if already created (reuse to avoid memory leaks)
    If IsDllStruct($__g_tWV2_CaptureHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_CaptureHandler)
        If $pExisting <> 0 Then
            Return $pExisting
        EndIf
    EndIf

    ; Register callbacks - store in GLOBAL variables so they persist!
    $__g_hWV2_CB_Capture_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr*")
    $__g_hWV2_CB_Capture_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_Capture_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_Capture_Invoke = DllCallbackRegister("__WV2CB_CapturePreviewCompleted_Invoke", "long", "ptr;long")

    If @error Then
        ConsoleWrite("[WebView2] ERROR: Failed to register CapturePreview callbacks!" & @CRLF)
        Return SetError(1, 0, 0)
    EndIf

    $__g_tWV2_VT_CaptureHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_CaptureHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Capture_QI), 1)
    DllStructSetData($__g_tWV2_VT_CaptureHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Capture_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_CaptureHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Capture_Release), 3)
    DllStructSetData($__g_tWV2_VT_CaptureHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Capture_Invoke), 4)

    $__g_tWV2_CaptureHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_CaptureHandler, 1, DllStructGetPtr($__g_tWV2_VT_CaptureHandler))

    ConsoleWrite("[WebView2] Created CapturePreview handler at: " & DllStructGetPtr($__g_tWV2_CaptureHandler) & @CRLF)
    Return DllStructGetPtr($__g_tWV2_CaptureHandler)
EndFunc


; ===============================================================================================================================
; End of WebView2_Callbacks.au3
; ===============================================================================================================================
