#include-once
#include <GUIConstantsEx.au3>
#include <WinAPI.au3>
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_CreateHandlers.au3"
#include "WebView2_Notify.au3"
#include "WebView2_UserDataFolder.au3"
#include "WebView2_Capture.au3"
#include "WebView2_Runtime.au3"
#include "WebView2_Script.au3"
#include "WebView2_Execute.au3"
#include "WebView2_Json.au3"
#include "WebView2_Dom.au3"
#include "WebView2_Dialog.au3"
#include "WebView2_Navigation.au3"
#include "WebView2_FrameNavigation.au3"
#include "WebView2_NewWindow.au3"
#include "WebView2_Events.au3"
#include "WebView2_WebMessage.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Native
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Native Microsoft Edge WebView2 wrapper for AutoIt
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; REQUIREMENTS:
; 1. WebView2 Runtime must be installed (checked automatically)
; 2. WebView2Loader.dll (from Microsoft WebView2 SDK)
;
; FEATURES:
; - Native WebView2 integration without third-party OCX controls
; - Full HTML5/CSS3/ES6+ support via Chromium engine
; - Bidirectional communication between AutoIt and JavaScript
; - Event-driven architecture with callback support
; - DevTools support for debugging
;
; INSTALLATION:
; 1. Install WebView2 Runtime from Microsoft
; 2. Place WebView2Loader.dll in your script directory or Windows\System32
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_Create
; _WebView2_Navigate
; _WebView2_NavigateToString
; _WebView2_WaitForNavigation
; _WebView2_NavigateAndWait
; _WebView2_GetSource
; _WebView2_GetTitle
; _WebView2_GetVersion
; _WebView2_GoBack
; _WebView2_GoForward
; _WebView2_Reload
; _WebView2_Stop
; _WebView2_SetZoomFactor
; _WebView2_GetZoomFactor
; _WebView2_SetFocus
; _WebView2_OpenDevTools
; _WebView2_PostMessage
; _WebView2_SetBounds
; _WebView2_Close
; _WebView2_IsRuntimeInstalled
; _WebView2_GetLoaderDll
; _WebView2_SetMessageCallback
; _WebView2_PollWebMessage
; _WebView2_SetNavigationCallback
; ===============================================================================================================================

; #VARIABLES# ===================================================================================================================
Global $__g_hWV2_LoaderDll = 0
Global $__g_sWV2_LoaderPath = ""
Global $__g_aWV2_Instances[1][6]  ; [0][0] = Count, [n][0] = hWnd, [n][1] = Environment, [n][2] = Controller, [n][3] = WebView2, [n][4] = Settings, [n][5] = UserDataFolder
$__g_aWV2_Instances[0][0] = 0
Global $__g_sWV2_DefaultUserDataFolder = @AppDataDir & "\WebView2UDF"
; Each step of the creation (environment, controller) waits this long in milliseconds.
; A busy host needs well over ten seconds to start the browser process, while a runtime
; that refuses answers at once
Global Const $WV2_CREATE_TIMEOUT = 60000
; ===============================================================================================================================

; ===============================================================================================================================
; Loader DLL Management
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetLoaderDll
; Description ...: Find and load WebView2Loader.dll (automatically selects x86 or x64 based on AutoIt architecture)
; Syntax ........: _WebView2_GetLoaderDll([$sPath = ""])
; Parameters ....: $sPath - [optional] Path to WebView2Loader.dll; a relative path counts from @ScriptDir
; Return values .: Success - Handle to loaded DLL
;                  Failure - 0 and sets @error:
;                            1 - DLL not found
;                            2 - Failed to load DLL
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_GetLoaderDll($sPath = "")
    ; If already loaded, return handle
    If $__g_hWV2_LoaderDll <> 0 Then Return $__g_hWV2_LoaderDll

    ; Detect AutoIt architecture (x86 or x64)
    Local $sArch = @AutoItX64 ? "_x64" : "_x86"
    Local $sArchAlt = @AutoItX64 ? "_x64" : ""  ; Alternative naming

    ; A path of the script counts from the folder of the script, never from the working directory.
    ; The system folder and the profile are not searched: any program can put a DLL there
    If $sPath <> "" And StringMid($sPath, 2, 1) <> ":" And StringLeft($sPath, 2) <> "\\" Then $sPath = @ScriptDir & "\" & $sPath
    ; Search paths for WebView2Loader.dll - try architecture-specific first
    ; Supports: ScriptDir, bin/, ../bin/, ../../bin/, ../../../bin/ (for Extensions), Include/, ../Include/
    Local $aPaths[16] = [ _
        $sPath, _
        @ScriptDir & "\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\WebView2Loader" & $sArchAlt & ".dll", _
        @ScriptDir & "\WebView2Loader.dll", _
        @ScriptDir & "\bin\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\bin\WebView2Loader.dll", _
        @ScriptDir & "\..\bin\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\..\bin\WebView2Loader.dll", _
        @ScriptDir & "\..\..\bin\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\..\..\bin\WebView2Loader.dll", _
        @ScriptDir & "\..\..\..\bin\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\..\..\..\bin\WebView2Loader.dll", _
        @ScriptDir & "\Include\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\Include\WebView2Loader.dll", _
        @ScriptDir & "\..\Include\WebView2Loader" & $sArch & ".dll", _
        @ScriptDir & "\..\Include\WebView2Loader.dll" _
    ]

    ; Try each path
    For $i = 0 To UBound($aPaths) - 1
        If $aPaths[$i] = "" Then ContinueLoop
        If $i = 0 Then ConsoleWrite("[WebView2] Warning: " & $aPaths[0] & " is not there (a relative path counts from the folder of the script)" & @CRLF)
        If FileExists($aPaths[$i]) Then
            $__g_hWV2_LoaderDll = DllOpen($aPaths[$i])
            If $__g_hWV2_LoaderDll <> -1 Then
                $__g_sWV2_LoaderPath = $aPaths[$i]
                ConsoleWrite("[WebView2] Loaded DLL: " & $aPaths[$i] & " (AutoIt " & (@AutoItX64 ? "x64" : "x86") & ")" & @CRLF)
                Return $__g_hWV2_LoaderDll
            EndIf
        EndIf
    Next

    ConsoleWrite("[WebView2] ERROR: WebView2Loader.dll not found for " & (@AutoItX64 ? "x64" : "x86") & " architecture!" & _
            " Looked in the folder of the script and in bin and Include there and above it." & @CRLF)
    Return SetError(1, 0, 0)
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_IsRuntimeInstalled
; Description ...: Check if WebView2 Runtime is installed
; Syntax ........: _WebView2_IsRuntimeInstalled()
; Parameters ....: None
; Return values .: True - Runtime is installed
;                  False - Runtime is not installed
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_IsRuntimeInstalled()
    Return _WebView2Runtime_IsInstalled()
EndFunc

; ===============================================================================================================================
; Core WebView2 Functions
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_Create
; Description ...: Create a native WebView2 control embedded in a window
; Syntax ........: _WebView2_Create($hWnd, $iLeft, $iTop, $iWidth, $iHeight, [$sUserDataFolder = Default, [$bCheckRuntime = True]])
; Parameters ....: $hWnd             - Handle to the parent window
;                  $iLeft            - Left position
;                  $iTop             - Top position
;                  $iWidth           - Width
;                  $iHeight          - Height
;                  $sUserDataFolder  - [optional] Path for WebView2 user data. Default is @AppDataDir & "\WebView2UDF"
;                  $bCheckRuntime    - [optional] Check and prompt for Runtime installation. Default is True.
; Return values .: Success - Array[Environment, Controller, WebView2, Settings]
;                  Failure - 0 and sets @error:
;                            1 - WebView2Loader.dll not found
;                            2 - WebView2 Runtime not installed
;                            3 - Failed to create environment (@extended: 2 = timed out,
;                                1, 3, 4 or 5 = a step of the UDF failed, else the HRESULT)
;                            4 - Failed to create controller (@extended: 2 = timed out,
;                                1 = no handler, else the HRESULT)
;                            5 - Failed to get WebView2 interface
;                            6 - A creation is in progress: _WebView2_Create was called
;                                again from a callback while the runtime was still busy
;                            7 - The user data folder is a file or lies below one
; Author ........: Ralle1976
; Remarks .......: A user data folder that is a file or lies below one is refused
;                  with error 7 before the runtime is started. Every other folder
;                  goes to the runtime, which refuses one it cannot use with its
;                  HRESULT.
;                  The runtime creates the environment and the controller while
;                  Windows messages are pumped, so a GUI callback can run meanwhile.
;                  Such a callback must not create a second instance: what a creation
;                  keeps while it waits is one set per process. Create instances one
;                  after the other.
;                  Each of the two steps may take up to 60 seconds, which a busy host
;                  needs; a runtime that refuses answers at once with its HRESULT.
; ===============================================================================================================================
Func _WebView2_Create($hWnd, $iLeft, $iTop, $iWidth, $iHeight, $sUserDataFolder = Default, $bCheckRuntime = True)
    ; The pending pointers of a creation are one set per process: a second creation
    ; that starts from a callback meanwhile would be handed the pointers of the first
    If $__g_bWV2_Creating Then Return SetError(6, 0, 0)

    $__g_bWV2_Creating = True
    Local $aWebView2 = __WebView2_Create($hWnd, $iLeft, $iTop, $iWidth, $iHeight, $sUserDataFolder, $bCheckRuntime)
    Local $iError = @error
    Local $iExtended = @extended
    $__g_bWV2_Creating = False
    Return SetError($iError, $iExtended, $aWebView2)
EndFunc   ; ==> _WebView2_Create

; #FUNCTION# ====================================================================================================================
; Name ..........: __WebView2_Create
; Description ...: Internal: the creation itself, _WebView2_Create guards it against a second call
; ===============================================================================================================================
Func __WebView2_Create($hWnd, $iLeft, $iTop, $iWidth, $iHeight, $sUserDataFolder = Default, $bCheckRuntime = True)
    ; Initialize COM (required for WebView2)
    _WV2COM_Initialize()

    ; Check runtime installation
    If $bCheckRuntime Then
        If Not _WebView2_IsRuntimeInstalled() Then
            Local $iResult = MsgBox(0x24, "WebView2 Runtime Required", _
                "Microsoft Edge WebView2 Runtime is required but not installed." & @CRLF & @CRLF & _
                "Would you like to open the download page?")
            If $iResult = 6 Then ; Yes
                ShellExecute("https://developer.microsoft.com/en-us/microsoft-edge/webview2/")
            EndIf
            Return SetError(2, 0, 0)
        EndIf
    EndIf

    ; Load WebView2Loader.dll
    If $__g_hWV2_LoaderDll = 0 Then
        _WebView2_GetLoaderDll()
        If @error Then
            Return SetError(1, @extended, 0)
        EndIf
    EndIf

    ; Set user data folder
    If $sUserDataFolder = Default Or $sUserDataFolder = "" Then
        $sUserDataFolder = $__g_sWV2_DefaultUserDataFolder
    EndIf
    ; Refused here, before anything is started: see WebView2_UserDataFolder.au3
    If _WV2_FolderBelowFile($sUserDataFolder) Then Return SetError(7, 0, 0)
    If Not FileExists($sUserDataFolder) Then DirCreate($sUserDataFolder)

    ; Process pending window messages (required before WebView2 initialization)
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")
    For $i = 1 To 20
        While DllCall("user32.dll", "bool", "PeekMessageW", "struct*", $tMSG, "hwnd", 0, "uint", 0, "uint", 0, "uint", 1)[0]
            DllCall("user32.dll", "bool", "TranslateMessage", "struct*", $tMSG)
            DllCall("user32.dll", "lresult", "DispatchMessageW", "struct*", $tMSG)
        WEnd
        Sleep(10)
    Next

    ; Initialize callback system with the parent window handle
    _WV2CB_Initialize($hWnd)

    ; Reset the state of the creation that starts here
    _WV2CB_ResetCreationState()

    ; Create environment handler (uses helper DLL if available)
    Local $pEnvHandler = _WV2CB_CreateEnvironmentHandler($hWnd)
    If $pEnvHandler = 0 Then Return SetError(3, 1, 0)

    ConsoleWrite("[WebView2] Creating environment..." & @CRLF)

    ; Call CreateCoreWebView2EnvironmentWithOptions
    Local $aResult = DllCall($__g_hWV2_LoaderDll, "long", "CreateCoreWebView2EnvironmentWithOptions", _
        "wstr", "", _              ; browserExecutableFolder (empty = use installed runtime)
        "wstr", $sUserDataFolder, _ ; userDataFolder
        "ptr", 0, _                 ; environmentOptions (null for defaults)
        "ptr", $pEnvHandler)        ; environmentCreatedHandler

    Local $iCallError = @error
    If $iCallError Or $aResult[0] <> $WV2_S_OK Then
        ; DllCall answers no array when it fails, so its error is read first
        ConsoleWrite("[WebView2] CreateCoreWebView2Environment failed: " & ($iCallError ? "DllCall error " & $iCallError : "0x" & Hex($aResult[0])) & @CRLF)
        Return SetError(3, $iCallError ? $iCallError : $aResult[0], 0)
    EndIf

    ; Wait for environment creation
    Local $pEnvironment = _WV2CB_WaitForEnvironment($WV2_CREATE_TIMEOUT)
    Local $iWaitError = @error
    Local $iWaitResult = @extended
    If $pEnvironment = 0 Then
        If $iWaitError = 1 Then
            ConsoleWrite("[WebView2] Environment creation timed out" & @CRLF)
            Return SetError(3, 2, 0)
        EndIf
        ConsoleWrite("[WebView2] Environment creation refused: 0x" & StringRight(Hex($iWaitResult), 8) & @CRLF)
        Return SetError(3, $iWaitResult, 0)
    EndIf

    ConsoleWrite("[WebView2] Environment created: " & $pEnvironment & " (0x" & Hex($pEnvironment) & ")" & @CRLF)

    ; Validate environment pointer
    If $pEnvironment = 0 Or $pEnvironment < 0x10000 Then
        ConsoleWrite("[WebView2] ERROR: Invalid environment pointer!" & @CRLF)
        Return SetError(3, 3, 0)
    EndIf

    ; Create controller handler (uses helper DLL if available)
    Local $pCtrlHandler = _WV2CB_CreateControllerHandler($hWnd)
    If $pCtrlHandler = 0 Then Return SetError(4, 1, 0)

    ; Nothing is asked of the runtime for the controller yet: what is kept for one
    ; is a late answer of an earlier creation
    _WV2CB_FenceControllerState()

    ConsoleWrite("[WebView2] Creating controller..." & @CRLF)

    ; Call CreateCoreWebView2Controller on the environment
    ; Get VTable from environment pointer
    Local $tVTable = DllStructCreate("ptr", $pEnvironment)
    Local $pVTable = DllStructGetData($tVTable, 1)
    ConsoleWrite("[WebView2] Environment VTable: 0x" & Hex($pVTable) & @CRLF)

    If $pVTable = 0 Or $pVTable < 0x10000 Then
        ConsoleWrite("[WebView2] ERROR: Invalid VTable pointer!" & @CRLF)
        Return SetError(3, 4, 0)
    EndIf

    Local $tVTableMethods = DllStructCreate("ptr[8]", $pVTable)

    ; CreateCoreWebView2Controller is at index 3 (after QI, AddRef, Release)
    Local $pCreateController = DllStructGetData($tVTableMethods, 1, 4)
    ConsoleWrite("[WebView2] CreateController method: 0x" & Hex($pCreateController) & @CRLF)

    If $pCreateController = 0 Or $pCreateController < 0x10000 Then
        ConsoleWrite("[WebView2] ERROR: Invalid CreateController method pointer!" & @CRLF)
        Return SetError(3, 5, 0)
    EndIf

    ConsoleWrite("[WebView2] Calling CreateCoreWebView2Controller..." & @CRLF)

    ; Call CreateCoreWebView2Controller(hWnd, handler)
    $aResult = DllCallAddress("long", $pCreateController, "ptr", $pEnvironment, "hwnd", $hWnd, "ptr", $pCtrlHandler)
    $iCallError = @error
    If $iCallError Or $aResult[0] <> $WV2_S_OK Then
        ConsoleWrite("[WebView2] CreateCoreWebView2Controller failed: " & ($iCallError ? "DllCall error " & $iCallError : "0x" & Hex($aResult[0])) & @CRLF)
        Return SetError(4, $iCallError ? $iCallError : $aResult[0], 0)
    EndIf

    ; Wait for controller creation
    Local $pController = _WV2CB_WaitForController($WV2_CREATE_TIMEOUT)
    $iWaitError = @error
    $iWaitResult = @extended
    If $pController = 0 Then
        If $iWaitError = 1 Then
            ConsoleWrite("[WebView2] Controller creation timed out" & @CRLF)
            Return SetError(4, 2, 0)
        EndIf
        ConsoleWrite("[WebView2] Controller creation refused: 0x" & StringRight(Hex($iWaitResult), 8) & @CRLF)
        Return SetError(4, $iWaitResult, 0)
    EndIf

    ConsoleWrite("[WebView2] Controller created: " & $pController & @CRLF)

    ; Get ICoreWebView2 - first try from callback state (set by helper DLL)
    Local $pWebView2 = $__g_pWV2_PendingWebView2

    ; If not set by helper, get it manually from controller
    If $pWebView2 = 0 Then
        Local $tCtrlVTable = DllStructCreate("ptr", $pController)
        Local $pCtrlVTable = DllStructGetData($tCtrlVTable, 1)
        Local $tCtrlMethods = DllStructCreate("ptr[26]", $pCtrlVTable)

        ; get_CoreWebView2 is at index 25
        Local $pGetCoreWebView2 = DllStructGetData($tCtrlMethods, 1, 26)

        $aResult = DllCallAddress("long", $pGetCoreWebView2, "ptr", $pController, "ptr*", 0)
        If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then
            ConsoleWrite("[WebView2] get_CoreWebView2 failed: 0x" & Hex($aResult[0]) & @CRLF)
            Return SetError(5, $aResult[0], 0)
        EndIf
        $pWebView2 = $aResult[2]
    EndIf

    ConsoleWrite("[WebView2] WebView2: " & $pWebView2 & @CRLF)

    ; Set initial bounds
    _WebView2_SetBoundsInternal($pController, $iLeft, $iTop, $iWidth, $iHeight)

    ; Make visible
    _WebView2_SetVisibleInternal($pController, True)

    ; Get settings
    Local $pSettings = 0
    Local $tWV2VTable = DllStructCreate("ptr", $pWebView2)
    Local $pWV2VTable = DllStructGetData($tWV2VTable, 1)
    Local $tWV2Methods = DllStructCreate("ptr[61]", $pWV2VTable)

    ; get_Settings is at index 3
    Local $pGetSettings = DllStructGetData($tWV2Methods, 1, 4)

    $aResult = DllCallAddress("long", $pGetSettings, "ptr", $pWebView2, "ptr*", 0)
    If Not @error And $aResult[0] = $WV2_S_OK Then
        $pSettings = $aResult[2]
    EndIf

    ; Store instance
    Local $iIndex = $__g_aWV2_Instances[0][0] + 1
    ReDim $__g_aWV2_Instances[$iIndex + 1][6]
    $__g_aWV2_Instances[0][0] = $iIndex
    $__g_aWV2_Instances[$iIndex][0] = $hWnd
    $__g_aWV2_Instances[$iIndex][1] = $pEnvironment
    $__g_aWV2_Instances[$iIndex][2] = $pController
    $__g_aWV2_Instances[$iIndex][3] = $pWebView2
    $__g_aWV2_Instances[$iIndex][4] = $pSettings
    $__g_aWV2_Instances[$iIndex][5] = $sUserDataFolder

    ConsoleWrite("[WebView2] WebView2 control created successfully!" & @CRLF)

    ; Return array with pointers
    Local $aReturn[4] = [$pEnvironment, $pController, $pWebView2, $pSettings]
    Return $aReturn
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_Navigate
; Description ...: Navigate to a URL
; Syntax ........: _WebView2_Navigate($pWebView2, $sUrl)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sUrl      - URL to navigate to
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_Navigate($pWebView2, $sUrl)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; The navigation that starts now is the one _WebView2_WaitForNavigation waits
    ; for on this instance; a completion that arrives before the wait is kept
    _WV2EV_StartNavigation($pWebView2)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; Navigate is at index 5
    Local $pNavigate = DllStructGetData($tMethods, 1, 6)

    ; Call Navigate(url)
    Local $aResult = DllCallAddress("long", $pNavigate, "ptr", $pWebView2, "wstr", $sUrl)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_NavigateToString
; Description ...: Navigate to HTML content
; Syntax ........: _WebView2_NavigateToString($pWebView2, $sHtml)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sHtml     - HTML content to display
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_NavigateToString($pWebView2, $sHtml)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; The navigation that starts now is the one _WebView2_WaitForNavigation waits
    ; for on this instance; a completion that arrives before the wait is kept
    _WV2EV_StartNavigation($pWebView2)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; NavigateToString is at index 6
    Local $pNavigateToString = DllStructGetData($tMethods, 1, 7)

    ; Call NavigateToString(html)
    Local $aResult = DllCallAddress("long", $pNavigateToString, "ptr", $pWebView2, "wstr", $sHtml)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_WaitForNavigation
; Description ...: Wait synchronously until the current/next navigation completes
; Syntax ........: _WebView2_WaitForNavigation($pWebView2, [$iTimeout = 30000])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $iTimeout  - [optional] Maximum time in ms to wait (default 30000)
; Return values .: Success - True (navigation finished successfully)
;                  Failure - False and sets @error:
;                            1 - Invalid WebView2 input
;                            2 - Navigation event handler could not be registered (@extended = HRESULT of the
;                                runtime, or the error of DllCall when the call itself failed)
;                            3 - Timeout waiting for the navigation to complete
;                            4 - Navigation completed with a failure (e.g. bad URL)
; Author ........: Ralle1976
; Remarks .......: Registers the ICoreWebView2NavigationCompletedEventHandler once per
;                  WebView2 instance and pumps Windows messages while waiting, so the UI
;                  stays responsive. Call it right after starting the navigation: the
;                  completion of the instance is reset by _WebView2_Navigate /
;                  _WebView2_NavigateToString, so an event that already fired is never
;                  missed. Only the instance that was navigated ends the wait, a
;                  navigation that completes on another instance does not. Requires no
;                  helper DLL.
; ===============================================================================================================================
Func _WebView2_WaitForNavigation($vWebView2, $iTimeout = 30000)
    ; Accept both the _WebView2_Create array and a raw ICoreWebView2 pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 2)
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 0, False)

    ; Wait (the completion of the instance is reset by Navigate/NavigateToString, never here)
    If Not _WebView2_EnsureNavigationEvent($vWebView2) Then Return SetError(2, @extended, False)

    ; A plain Return would set @error back: 3 and 4 come from the wait
    Local $bCompleted = _WV2EV_WaitForNavigation($vWebView2, $iTimeout)
    Return SetError(@error, @extended, $bCompleted)
EndFunc   ; ==> _WebView2_WaitForNavigation

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_NavigateAndWait
; Description ...: Navigate to a URL and block until the page finished loading
; Syntax ........: _WebView2_NavigateAndWait($pWebView2, $sUrl, [$iTimeout = 30000])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sUrl      - URL to navigate to
;                  $iTimeout  - [optional] Maximum time in ms to wait (default 30000)
; Return values .: Success - True
;                  Failure - False and sets @error (codes of _WebView2_Navigate and
;                            _WebView2_WaitForNavigation: 1 invalid input, 2 registration/
;                            COM failure, 3 timeout, 4 navigation failed)
; Author ........: Ralle1976
; Remarks .......: The synchronous one-call version of _WebView2_Navigate followed by
;                  _WebView2_WaitForNavigation. Ideal before _WebView2_CapturePreview so the
;                  screenshot reliably shows the fully rendered page.
; ===============================================================================================================================
Func _WebView2_NavigateAndWait($vWebView2, $sUrl, $iTimeout = 30000)
    If Not _WebView2_Navigate($vWebView2, $sUrl) Then Return SetError(@error, @extended, False)
    If Not _WebView2_WaitForNavigation($vWebView2, $iTimeout) Then Return SetError(@error, @extended, False)
    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetSource
; Description ...: Get the current URL
; Syntax ........: _WebView2_GetSource($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - Current URL string
;                  Failure - Empty string and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_GetSource($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, "")

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; get_Source is at index 4
    Local $pGetSource = DllStructGetData($tMethods, 1, 5)

    ; Call get_Source(url*)
    Local $aResult = DllCallAddress("long", $pGetSource, "ptr", $pWebView2, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then
        Return SetError(2, 0, "")
    EndIf

    Local $sUrl = _WV2COM_PtrToWStr($aResult[2])
    _WV2COM_CoTaskMemFree($aResult[2])

    Return $sUrl
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetTitle
; Description ...: Get the document title
; Syntax ........: _WebView2_GetTitle($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - Document title string
;                  Failure - Empty string and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_GetTitle($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, "")

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; get_DocumentTitle is at index 48
    Local $pGetTitle = DllStructGetData($tMethods, 1, 49)

    ; Call get_DocumentTitle(title*)
    Local $aResult = DllCallAddress("long", $pGetTitle, "ptr", $pWebView2, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then
        Return SetError(2, 0, "")
    EndIf

    Local $sTitle = _WV2COM_PtrToWStr($aResult[2])
    _WV2COM_CoTaskMemFree($aResult[2])

    Return $sTitle
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetVersion
; Description ...: Get the browser version of the loaded WebView2 Runtime
; Syntax ........: _WebView2_GetVersion($vWebView2)
; Parameters ....: $vWebView2 - Array from _WebView2_Create (uses the environment in [0])
;                  or a raw ICoreWebView2Environment pointer
; Return values .: Success - Version string (e.g. "123.0.2420.65")
;                  Failure - Empty string and sets @error:
;                            1 - Invalid environment input
;                            2 - COM call failed
; Author ........: Ralle1976
; Remarks .......: Reports the runtime version actually loaded by this environment
;                  (ICoreWebView2Environment::get_BrowserVersionString), which can differ
;                  from the registry-detected version while an update rolls out. Useful for
;                  About dialogs and diagnostics.
; ===============================================================================================================================
Func _WebView2_GetVersion($vWebView2)
    ; Accept the _WebView2_Create array (index [0] holds the environment) or a raw pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 0)
    If $vWebView2 = 0 Then Return SetError(1, 0, "")

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $vWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[8]", $pVTable)

    ; get_BrowserVersionString is at index 5
    Local $pGetVersion = DllStructGetData($tMethods, 1, 6)

    ; Call get_BrowserVersionString(version*)
    Local $aResult = DllCallAddress("long", $pGetVersion, "ptr", $vWebView2, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then
        Return SetError(2, 0, "")
    EndIf

    Local $sVersion = _WV2COM_PtrToWStr($aResult[2])
    _WV2COM_CoTaskMemFree($aResult[2])

    Return $sVersion
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GoBack
; Description ...: Navigate back in history
; Syntax ........: _WebView2_GoBack($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_GoBack($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; GoBack is at index 40
    Local $pGoBack = DllStructGetData($tMethods, 1, 41)

    ; Call GoBack()
    Local $aResult = DllCallAddress("long", $pGoBack, "ptr", $pWebView2)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GoForward
; Description ...: Navigate forward in history
; Syntax ........: _WebView2_GoForward($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_GoForward($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; GoForward is at index 41
    Local $pGoForward = DllStructGetData($tMethods, 1, 42)

    ; Call GoForward()
    Local $aResult = DllCallAddress("long", $pGoForward, "ptr", $pWebView2)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_Reload
; Description ...: Reload the current page
; Syntax ........: _WebView2_Reload($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_Reload($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; Reload is at index 31
    Local $pReload = DllStructGetData($tMethods, 1, 32)

    ; Call Reload()
    Local $aResult = DllCallAddress("long", $pReload, "ptr", $pWebView2)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_Stop
; Description ...: Stop navigation
; Syntax ........: _WebView2_Stop($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_Stop($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; Stop is at index 43
    Local $pStop = DllStructGetData($tMethods, 1, 44)

    ; Call Stop()
    Local $aResult = DllCallAddress("long", $pStop, "ptr", $pWebView2)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_OpenDevTools
; Description ...: Open Chrome DevTools window
; Syntax ........: _WebView2_OpenDevTools($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_OpenDevTools($pWebView2)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; OpenDevToolsWindow is at index 51
    Local $pOpenDevTools = DllStructGetData($tMethods, 1, 52)

    ; Call OpenDevToolsWindow()
    Local $aResult = DllCallAddress("long", $pOpenDevTools, "ptr", $pWebView2)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_PostMessage
; Description ...: Send a message to JavaScript (window.chrome.webview.postMessage)
; Syntax ........: _WebView2_PostMessage($pWebView2, $sMessage, [$bAsJson = False])
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $sMessage  - Message string to send
;                  $bAsJson   - [optional] Send as JSON (True) or String (False). Default is False.
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_PostMessage($pWebView2, $sMessage, $bAsJson = False)
    ; Handle array input
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If $pWebView2 = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    Local $pPostMessage, $aResult
    If $bAsJson Then
        ; PostWebMessageAsJson is at index 32
        $pPostMessage = DllStructGetData($tMethods, 1, 33)
    Else
        ; PostWebMessageAsString is at index 33
        $pPostMessage = DllStructGetData($tMethods, 1, 34)
    EndIf

    ; Call PostWebMessageAs*(message)
    $aResult = DllCallAddress("long", $pPostMessage, "ptr", $pWebView2, "wstr", $sMessage)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetZoomFactor
; Description ...: Set the zoom factor
; Syntax ........: _WebView2_SetZoomFactor($pController, $nZoomFactor)
; Parameters ....: $pController  - Pointer to ICoreWebView2Controller or array from _WebView2_Create
;                  $nZoomFactor  - Zoom factor (1.0 = 100%)
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_SetZoomFactor($pController, $nZoomFactor)
    ; Handle array input
    $pController = __WV2_ArrayElement($pController, 1)
    If $pController = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pController)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[26]", $pVTable)

    ; put_ZoomFactor is at index 8
    Local $pPutZoom = DllStructGetData($tMethods, 1, 9)

    ; Call put_ZoomFactor(zoom)
    Local $aResult = DllCallAddress("long", $pPutZoom, "ptr", $pController, "double", $nZoomFactor)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetZoomFactor
; Description ...: Get the current zoom factor
; Syntax ........: _WebView2_GetZoomFactor($pController)
; Parameters ....: $pController - Pointer to ICoreWebView2Controller or array from _WebView2_Create
; Return values .: Success - Zoom factor (double)
;                  Failure - 0 and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_GetZoomFactor($pController)
    ; Handle array input
    $pController = __WV2_ArrayElement($pController, 1)
    If $pController = 0 Then Return SetError(1, 0, 0)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pController)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[26]", $pVTable)

    ; get_ZoomFactor is at index 7
    Local $pGetZoom = DllStructGetData($tMethods, 1, 8)

    ; Call get_ZoomFactor(zoom*)
    Local $tZoom = DllStructCreate("double")
    Local $aResult = DllCallAddress("long", $pGetZoom, "ptr", $pController, "struct*", $tZoom)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], 0)
    EndIf

    Return DllStructGetData($tZoom, 1)
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetFocus
; Description ...: Move the keyboard focus to the WebView2 control
; Syntax ........: _WebView2_SetFocus($pController, [$sReason = "programmatic"])
; Parameters ....: $pController - Pointer to ICoreWebView2Controller or array from _WebView2_Create
;                  $sReason     - [optional] "programmatic" (default), "next" (Tab-equivalent)
;                  or "previous" (Shift+Tab-equivalent)
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - Invalid controller input
;                            2 - COM call failed
;                            3 - Unknown focus reason
; Author ........: Ralle1976
; Remarks .......: Calls ICoreWebView2Controller::MoveFocus. A WebView2 control never
;                  receives keyboard input (typing into web forms, Tab navigation inside the
;                  page) until it has focus, so call this after GUI switches or when the user
;                  activates the control from AutoIt.
; ===============================================================================================================================
Func _WebView2_SetFocus($pController, $sReason = "programmatic")
    ; Handle array input
    $pController = __WV2_ArrayElement($pController, 1)
    If $pController = 0 Then Return SetError(1, 0, False)

    ; COREWEBVIEW2_MOVE_FOCUS_REASON: programmatic=0, next=1, previous=2
    Local $iReason = 0
    If $sReason = "next" Then
        $iReason = 1
    ElseIf $sReason = "previous" Then
        $iReason = 2
    ElseIf $sReason <> "programmatic" Then
        Return SetError(3, 0, False)
    EndIf

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pController)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[26]", $pVTable)

    ; MoveFocus is at index 12
    Local $pMoveFocus = DllStructGetData($tMethods, 1, 13)

    ; Call MoveFocus(reason)
    Local $aResult = DllCallAddress("long", $pMoveFocus, "ptr", $pController, "int", $iReason)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetBounds
; Description ...: Set the WebView2 control bounds
; Syntax ........: _WebView2_SetBounds($pController, $iLeft, $iTop, $iWidth, $iHeight)
; Parameters ....: $pController - Pointer to ICoreWebView2Controller or array from _WebView2_Create
;                  $iLeft, $iTop, $iWidth, $iHeight - New bounds
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - No controller
;                            2 - The controller refused (@extended = HRESULT)
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_SetBounds($pController, $iLeft, $iTop, $iWidth, $iHeight)
    ; Handle array input
    $pController = __WV2_ArrayElement($pController, 1)

    ; A plain Return would set @error back
    Local $bSet = _WebView2_SetBoundsInternal($pController, $iLeft, $iTop, $iWidth, $iHeight)
    Return SetError(@error, @extended, $bSet)
EndFunc   ; ==> _WebView2_SetBounds

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_Close
; Description ...: Close the WebView2 control
; Syntax ........: _WebView2_Close($pController)
; Parameters ....: $pController - Pointer to ICoreWebView2Controller or array from _WebView2_Create
; Return values .: Success - True
;                  Failure - False and sets @error
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_Close($pController)
    ; Handle array input
    $pController = __WV2_ArrayElement($pController, 1)
    If $pController = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pController)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[26]", $pVTable)

    ; Close is at index 24
    Local $pClose = DllStructGetData($tMethods, 1, 25)

    Local $pWebView2 = 0
    For $i = 1 To $__g_aWV2_Instances[0][0]
        If $__g_aWV2_Instances[$i][2] = $pController Then
            $pWebView2 = $__g_aWV2_Instances[$i][3]
            ExitLoop
        EndIf
    Next
    ; The queue is told first: answers that arrive inside Close reach nobody.
    _WV2SQ_Closing($pWebView2)

    ; Call Close()
    Local $aResult = DllCallAddress("long", $pClose, "ptr", $pController)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        _WV2SQ_Reopen($pWebView2)
        Return SetError(2, $aResult[0], False)
    EndIf

    ; Closing detaches nothing: the events stay on the closed control. What goes
    ; are its rows, so that a pointer the runtime hands out again is not taken for it
    _WV2EV_Forget($pWebView2)
    _WV2FR_Forget($pWebView2)
    _WV2SQ_Prune()

    Return True
EndFunc   ; ==> _WebView2_Close

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetMessageCallback
; Description ...: Register the AutoIt function that receives messages posted from
;                  JavaScript (window.chrome.webview.postMessage)
; Syntax ........: _WebView2_SetMessageCallback($pWebView2, $vCallback)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $vCallback - Func($sMessage, $sSource), as a function name or a reference.
;                               The message is the string the page posted, or the JSON form for
;                               JSON posts; the source is the address of the top-level document that
;                               raised the event. One parameter still runs. False or "" removes the callback.
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - Invalid input (no WebView2, or no defined function)
;                            2 - Event registration failed (@extended = HRESULT of the
;                                runtime, or the error of DllCall when the call itself failed)
; Author ........: Ralle1976
; Remarks .......: Works without the helper DLL: registers the AutoIt-native
;                  ICoreWebView2WebMessageReceivedEventHandler once per WebView2 instance
;                  (the helper-DLL handler only posts a window message and can never call
;                  an AutoIt callback). The callback belongs to the instance it is set
;                  on: a second instance gets its own and is called only for the messages
;                  of its own page. Every message is also queued for its instance, so
;                  _WebView2_PollWebMessage can drain it independently. Register a
;                  callback OR poll - doing both receives each message twice.
; ===============================================================================================================================
Func _WebView2_SetMessageCallback($vWebView2, $vCallback)
    ; Accept both the _WebView2_Create array and a raw ICoreWebView2 pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 2)
    ; Only a pointer or a number can name an instance: "= 0" alone lets a numeric text through
    If Not (IsPtr($vWebView2) Or IsNumber($vWebView2)) Or $vWebView2 = 0 Then Return SetError(1, 0, False)

    ; Validate before touching the instance: a refused call must change nothing
    If IsBool($vCallback) Then
        If $vCallback Then Return SetError(1, 0, False)
        $vCallback = ""
    EndIf
    If Not _WV2EV_IsCallback($vCallback) Then Return SetError(1, 0, False)

    ; The event first: a failed registration leaves the callback of the instance as it was
    If Not _WebView2_EnsureWebMessageEvent($vWebView2) Then Return SetError(2, @extended, False)
    _WV2EV_SetMessageCallback($vWebView2, $vCallback)
    Return True
EndFunc   ; ==> _WebView2_SetMessageCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_PollWebMessage
; Description ...: Return the next message JavaScript posted via
;                  window.chrome.webview.postMessage
; Syntax ........: _WebView2_PollWebMessage($pWebView2)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
; Return values .: Success - The message: the string the page posted, or the JSON form
;                            for JSON posts
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input, or no message of this instance is pending
;                            2 - Event registration failed (@extended = HRESULT of the
;                                runtime, or the error of DllCall when the call itself failed)
; Author ........: Ralle1976
; Remarks .......: Pumps Windows messages so the WebMessageReceived event fires even in
;                  scripts without a GUI message loop, then pops the oldest message the
;                  page of this instance posted. The queue belongs to the instance, a
;                  second instance has its own. It holds at most 64 messages (older ones
;                  are dropped when a page posts faster than you poll).
; ===============================================================================================================================
Func _WebView2_PollWebMessage($vWebView2)
    ; Accept both the _WebView2_Create array and a raw ICoreWebView2 pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 2)
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 0, "")

    If Not _WebView2_EnsureWebMessageEvent($vWebView2) Then Return SetError(2, @extended, "")

    ; Pump pending messages so the COM event handler can fire on the UI thread
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")
    While _WV2CB_PeekMessage($tMSG, 0, 0, 0, 1)
        _WV2CB_TranslateMessage($tMSG)
        _WV2CB_DispatchMessage($tMSG)
    WEnd

    ; A plain Return would set @error back: 1 for an empty queue comes from the queue
    Local $sMessage = _WV2EV_PollMessage($vWebView2)
    Return SetError(@error, @extended, $sMessage)
EndFunc   ; ==> _WebView2_PollWebMessage

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetNavigationCallback
; Description ...: Set callback for navigation completed events
; Syntax ........: _WebView2_SetNavigationCallback($pWebView2, $vCallback)
; Parameters ....: $pWebView2 - Pointer to ICoreWebView2 or array from _WebView2_Create
;                  $vCallback - The callback: Func($bSuccess), as the name of the function
;                               or a reference to it, called when a navigation of this
;                               instance completed. False or "" removes the callback.
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - Invalid input (no WebView2, or no defined function)
;                            2 - Event registration failed (@extended = HRESULT of the
;                                runtime, or the error of DllCall when the call itself failed)
; Author ........: Ralle1976
; Remarks .......: Registers the AutoIt-native NavigationCompleted event handler once per
;                  WebView2 instance (the helper-DLL handler only posts a window message
;                  and can never call an AutoIt callback). The callback belongs to the
;                  instance it is set on: a navigation of a second instance does not
;                  call it.
; ===============================================================================================================================
Func _WebView2_SetNavigationCallback($vWebView2, $vCallback)
    ; Accept both the _WebView2_Create array and a raw ICoreWebView2 pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 2)
    ; Only a pointer or a number can name an instance: "= 0" alone lets a numeric text through
    If Not (IsPtr($vWebView2) Or IsNumber($vWebView2)) Or $vWebView2 = 0 Then Return SetError(1, 0, False)

    ; Validate before touching the instance: a refused call must change nothing
    If IsBool($vCallback) Then
        If $vCallback Then Return SetError(1, 0, False)
        $vCallback = ""
    EndIf
    If Not _WV2EV_IsCallback($vCallback) Then Return SetError(1, 0, False)

    ; The event first: a failed registration leaves the callback of the instance as it was
    If Not _WebView2_EnsureNavigationEvent($vWebView2) Then Return SetError(2, @extended, False)
    _WV2EV_SetNavigationCallback($vWebView2, $vCallback)
    Return True
EndFunc   ; ==> _WebView2_SetNavigationCallback

; ===============================================================================================================================
; Internal Helper Functions
; ===============================================================================================================================

; #INTERNAL_USE_ONLY# ===========================================================================================================
Func _WebView2_SetBoundsInternal($pController, $iLeft, $iTop, $iWidth, $iHeight)
    If $pController = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pController)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[26]", $pVTable)

    ; put_Bounds is at index 6
    Local $pPutBounds = DllStructGetData($tMethods, 1, 7)

    ; Create RECT structure (using right/bottom instead of width/height)
    Local $tRect = DllStructCreate("long left;long top;long right;long bottom")
    DllStructSetData($tRect, "left", $iLeft)
    DllStructSetData($tRect, "top", $iTop)
    DllStructSetData($tRect, "right", $iLeft + $iWidth)
    DllStructSetData($tRect, "bottom", $iTop + $iHeight)

    ; Call put_Bounds(rect) - the RECT is passed by value:
    ; x64 expects a pointer to it, x86 expects the four LONGs pushed individually
    Local $aResult
    If @AutoItX64 Then
        $aResult = DllCallAddress("long", $pPutBounds, "ptr", $pController, "struct*", $tRect)
    Else
        $aResult = DllCallAddress("long", $pPutBounds, "ptr", $pController, _
            "long", DllStructGetData($tRect, "left"), "long", DllStructGetData($tRect, "top"), _
            "long", DllStructGetData($tRect, "right"), "long", DllStructGetData($tRect, "bottom"))
    EndIf

    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; #INTERNAL_USE_ONLY# ===========================================================================================================
Func _WebView2_SetVisibleInternal($pController, $bVisible)
    If $pController = 0 Then Return SetError(1, 0, False)

    ; Get VTable
    Local $tVTable = DllStructCreate("ptr", $pController)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[26]", $pVTable)

    ; put_IsVisible is at index 4
    Local $pPutVisible = DllStructGetData($tMethods, 1, 5)

    ; Call put_IsVisible(visible)
    Local $aResult = DllCallAddress("long", $pPutVisible, "ptr", $pController, "bool", $bVisible)
    If @error Or $aResult[0] <> $WV2_S_OK Then
        Return SetError(2, $aResult[0], False)
    EndIf

    Return True
EndFunc

; ===============================================================================================================================
; End of WebView2_Native.au3
; ===============================================================================================================================
