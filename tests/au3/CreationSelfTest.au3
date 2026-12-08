#include "..\..\Include\WebView2_Native.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: CreationSelfTest
; Description ...: Self-test of what guards a creation and reads the helper DLL (Include/WebView2_Callbacks.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: the guard against a second creation, a
; user data folder that is a file or lies below one, the signed form of an HRESULT
; the helper posts, the end of a wait that nobody answers or the runtime refuses,
; which helper DLL the UDF loads, that the handler of the DLL itself reports a
; refusal on the window the UDF reads, also when that message was delivered before
; the wait, and that what is kept for a controller is put away before the runtime is
; asked for one. That the runtime really refuses a creation is covered live by
; Examples/Example_LiveSmoke.au3: for a parent window that is no window it refuses
; the controller, and _WebView2_Create answers error 4 with the HRESULT.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/CreationSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

_TestCreateGuard()
_TestMessageResult()
_TestWaitRefused()
_TestWaitTimeout()
_TestWaitPostedMessage()
_TestHelperSwitch()
_TestHelperWrongFile()
_TestHelperProtocol()
_TestControllerFence()
_TestUserDataFolder()
Exit _SelfTestDone("creation-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestCreateGuard
; Description ...: While one creation waits for the runtime, a second one is refused and the first goes on
; ===============================================================================================================================
Func _TestCreateGuard()
    $__g_bWV2_Creating = True
    _SelfTestSame(_Outcome(_WebView2_Create(0, 0, 0, 10, 10), @error, @extended), "0|6/0", _
            "a second creation is refused with error 6")
    _SelfTestCheck($__g_bWV2_Creating, "the flag of the creation in progress is left alone")
    $__g_bWV2_Creating = False
EndFunc   ; ==> _TestCreateGuard

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestMessageResult
; Description ...: The helper posts an HRESULT as an unsigned value; _WebView2_Create reports it signed
; ===============================================================================================================================
Func _TestMessageResult()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")
    DllStructSetData($tMSG, "wParam", 2147500037)
    _SelfTestSame(_WV2CB_MessageResult($tMSG), -2147467259, "an unsigned E_FAIL comes back signed")
    DllStructSetData($tMSG, "wParam", 0)
    _SelfTestSame(_WV2CB_MessageResult($tMSG), 0, "S_OK stays S_OK")
EndFunc   ; ==> _TestMessageResult

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWaitRefused
; Description ...: A creation the runtime refused ends the wait at once; one that succeeded is handed out
; ===============================================================================================================================
Func _TestWaitRefused()
    _WV2CB_ResetCreationState()
    $__g_bWV2_EnvironmentReady = True
    $__g_iWV2_EnvironmentResult = -2147467259
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(50), @error, @extended), "0|2/-2147467259", _
            "a refused environment ends the wait with error 2 and the HRESULT")

    $__g_bWV2_ControllerReady = True
    $__g_iWV2_ControllerResult = -2147467259
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(50), @error, @extended), "0|2/-2147467259", _
            "so does a refused controller")

    $__g_iWV2_EnvironmentResult = 0
    $__g_pWV2_PendingEnvironment = 4096
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(50), @error, @extended), "4096|0/0", _
            "a created environment is handed out")
    _WV2CB_ResetCreationState()
EndFunc   ; ==> _TestWaitRefused

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWaitTimeout
; Description ...: Nobody answers: the wait ends with a timeout, not with a result
; ===============================================================================================================================
Func _TestWaitTimeout()
    _WV2CB_ResetCreationState()
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(30), @error, @extended), "0|1/0", "no environment in time is a timeout")
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(30), @error, @extended), "0|1/0", "no controller in time is a timeout")
EndFunc   ; ==> _TestWaitTimeout

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestWaitPostedMessage
; Description ...: A message the helper would post on the thread of the script is read, HRESULT and pointer
; ===============================================================================================================================
Func _TestWaitPostedMessage()
    _WV2CB_ResetCreationState()
    Local $aThread = DllCall("kernel32.dll", "dword", "GetCurrentThreadId")

    DllCall("user32.dll", "bool", "PostThreadMessageW", "dword", $aThread[0], "uint", $WM_WV2_ENVIRONMENT_CREATED, _
            "wparam", 2147500037, "lparam", 0)
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(2000), @error, @extended), "0|2/-2147467259", _
            "a refusal that was posted is read as the signed HRESULT")

    DllCall("user32.dll", "bool", "PostThreadMessageW", "dword", $aThread[0], "uint", $WM_WV2_CONTROLLER_CREATED, _
            "wparam", 0, "lparam", 4660)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(2000), @error, @extended), "4660|0/0", _
            "a controller that was posted is handed out")
    _WV2CB_ResetCreationState()
EndFunc   ; ==> _TestWaitPostedMessage

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHelperSwitch
; Description ...: $WV2_USE_HELPER_DLL = False keeps the UDF from loading the DLL
; ===============================================================================================================================
Func _TestHelperSwitch()
    _SelfTestCheck($__g_hWV2_HelperDll = 0, "no helper is loaded before")
    $WV2_USE_HELPER_DLL = False
    _SelfTestSame(_Outcome(_WV2CB_LoadHelperDll(), @error, @extended), "0|1/0", "the switch off loads nothing")
    _SelfTestCheck(Not _WV2CB_IsHelperAvailable(), "and reports no helper")
    $WV2_USE_HELPER_DLL = True
EndFunc   ; ==> _TestHelperSwitch

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHelperWrongFile
; Description ...: A file that is there and is no DLL for this architecture is skipped, and no handle is kept for it
; Remarks .......: SelfTestKit.au3 is that file. It is tried first; the DLL of this
;                  architecture lies in bin/ for a script in tests/au3. Last test: it
;                  leaves the helper loaded.
; ===============================================================================================================================
Func _TestHelperWrongFile()
    Local $hHelper = _WV2CB_LoadHelperDll(@ScriptDir & "\SelfTestKit.au3")
    Local $iError = @error
    _SelfTestCheck($hHelper > 0 And $iError = 0, "the DLL of this architecture is loaded after the file that is no DLL")
    Local $sArch = @AutoItX64 ? "_x64" : "_x86"
    _SelfTestCheck(StringRight($__g_sWV2_HelperPath, StringLen("WebView2Helper" & $sArch & ".dll")) = "WebView2Helper" & $sArch & ".dll", _
            "and it is the one for " & ($sArch = "_x64" ? "x64" : "x86"))
    _SelfTestCheck(_WV2CB_LoadHelperDll() = $hHelper, "a helper that is loaded is returned, not loaded again")
    _WV2CB_Cleanup()
    _SelfTestCheck($__g_hWV2_HelperDll = 0, "the cleanup puts the helper away")
EndFunc   ; ==> _TestHelperWrongFile

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHelperProtocol
; Description ...: The handler of the helper DLL itself reports a refusal on the window the UDF reads
; Remarks .......: The call the runtime makes into the handler is made by hand:
;                  Invoke with the HRESULT and no object. This is the agreement
;                  between src/WebView2Helper.c and the UDF, so it needs the DLL of
;                  this architecture from bin/. A success is not at stake here: the
;                  wait reads the pointer the helper keeps as well, a refusal comes
;                  by message only. The helper is not initialized first, the way
;                  _WebView2_Create does it: the handler has to stand that; its
;                  lock is there from the start of the DLL.
; ===============================================================================================================================
Func _TestHelperProtocol()
    _WV2CB_ResetCreationState()
    Local $hHelper = _WV2CB_LoadHelperDll()
    _SelfTestCheck($hHelper > 0, "the helper DLL of this architecture is loaded from bin/")
    If $hHelper = 0 Then Return

    ; What the fallback would hand out: the helper's handler has to be another one
    Local $pAutoIt = _WV2CB_CreateControllerHandler_AutoIt()
    Local $hWnd = GUICreate("creation-selftest protocol")
    Local $pHandler = _WV2CB_CreateControllerHandler($hWnd)
    _SelfTestCheck($pHandler <> 0 And $pHandler <> $pAutoIt, "the UDF hands out the handler of the helper DLL")
    If $pHandler = 0 Or $pHandler = $pAutoIt Then Return GUIDelete($hWnd)
    _SelfTestCheck(_WV2CB_NotifyWindow() <> 0 And _WV2CB_NotifyWindow() <> $hWnd, _
            "the handler reports on a window of the UDF, not on the window of the script")

    ; Invoke is the fourth slot of a handler: QueryInterface, AddRef, Release, Invoke
    Local $pInvoke = DllStructGetData(DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pHandler), 1)), 1, 4)
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(1000), @error, @extended), "0|2/-2146959355", _
            "a refusal the helper posts ends the wait with the HRESULT, not with a timeout")

    ; A message is delivered to its window before the wait pumps, here or by AutoIt
    ; between two statements: what it says has to be kept for the wait, or a
    ; refused creation ends as a timeout
    _WV2CB_ResetCreationState()
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _DeliverMessages()
    _SelfTestCheck($__g_bWV2_ControllerReady, "a refusal of the controller that was delivered is kept for the wait")
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(300), @error, @extended), "0|2/-2146959355", _
            "and the wait answers it with the HRESULT, not with a timeout")

    Local $pEnvironment = _WV2CB_CreateEnvironmentHandler($hWnd)
    _WV2CB_ResetCreationState()
    Local $pEnvInvoke = DllStructGetData(DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pEnvironment), 1)), 1, 4)
    DllCallAddress("long", $pEnvInvoke, "ptr", $pEnvironment, "long", -2147467259, "ptr", 0)
    _DeliverMessages()
    _SelfTestCheck($__g_bWV2_EnvironmentReady, "so is a refusal of the environment")
    _WV2CB_ResetCreationState()
    GUIDelete($hWnd)
EndFunc   ; ==> _TestHelperProtocol

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestControllerFence
; Description ...: A late answer of an earlier creation is not the answer of the next one
; Remarks .......: Needs the helper DLL of this architecture, like _TestHelperProtocol.
;                  Its handler is made to report a refusal, the way the runtime reports
;                  one for a creation that was given up: that message is delivered
;                  before the next creation asks the runtime for a controller. A
;                  success is not at stake here, that comes by message and by the DLL.
; ===============================================================================================================================
Func _TestControllerFence()
    _WV2CB_ResetCreationState()
    Local $hHelper = _WV2CB_LoadHelperDll()
    _SelfTestCheck($hHelper > 0, "the helper DLL of this architecture is loaded for the fence")
    If $hHelper = 0 Then Return

    Local $pAutoIt = _WV2CB_CreateControllerHandler_AutoIt()
    Local $pHandler = _WV2CB_CreateControllerHandler(0)
    _SelfTestCheck($pHandler <> 0 And $pHandler <> $pAutoIt, "the UDF hands out the handler of the helper DLL")
    If $pHandler = 0 Or $pHandler = $pAutoIt Then Return

    ; Invoke is the fourth slot of a handler: QueryInterface, AddRef, Release, Invoke
    Local $pInvoke = DllStructGetData(DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pHandler), 1)), 1, 4)

    ; What the wait for the environment leaves, and a message delivered meanwhile
    $__g_bWV2_EnvironmentReady = True
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _DeliverMessages()
    _SelfTestCheck($__g_bWV2_ControllerReady, "a late answer of an earlier creation is kept meanwhile")

    _WV2CB_FenceControllerState()
    _SelfTestCheck(Not $__g_bWV2_ControllerReady And $__g_pWV2_PendingController = 0 And $__g_pWV2_PendingWebView2 = 0 _
            And $__g_iWV2_ControllerResult = 0, "the fence puts away what is kept for a controller")
    _SelfTestCheck($__g_bWV2_EnvironmentReady, "and leaves what is kept for the environment")
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(30), @error, @extended), "0|1/0", _
            "so the wait for the next controller does not answer with the old result")

    Local $sNative = FileRead(@ScriptDir & "\..\..\Include\WebView2_Native.au3")
    Local $iFence = StringInStr($sNative, "_WV2CB_FenceControllerState()")
    _SelfTestCheck($iFence > 0 And StringInStr($sNative, 'DllCallAddress("long", $pCreateController') > $iFence, _
            "_WebView2_Create puts it away before it asks the runtime for a controller")
    _WV2CB_ResetCreationState()
EndFunc   ; ==> _TestControllerFence

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestUserDataFolder
; Description ...: A user data folder that is a file or lies below one is found out before the runtime is started
; Remarks .......: Last test: it loads the loader DLL, which stays loaded.
; ===============================================================================================================================
Func _TestUserDataFolder()
    Local $sBase = @TempDir & "\wv2-creation-selftest-" & @AutoItPID
    DirRemove($sBase, 1)
    DirCreate($sBase & "\folder")
    FileWrite($sBase & "\file.au3", ";")

    _SelfTestCheck(_WV2_FolderBelowFile($sBase & "\file.au3"), "the folder is a file")
    _SelfTestCheck(_WV2_FolderBelowFile($sBase & "\file.au3\WebView2"), "the folder lies below a file")
    _SelfTestCheck(_WV2_FolderBelowFile($sBase & "\file.au3\a\b\"), "deep below a file, with a trailing backslash")
    _SelfTestCheck(Not _WV2_FolderBelowFile($sBase & "\folder"), "an existing folder passes")
    _SelfTestCheck(Not _WV2_FolderBelowFile($sBase & "\folder\new\deeper"), "a folder that is not there yet passes")
    _SelfTestCheck(Not _WV2_FolderBelowFile($sBase & "\new\deeper"), "below a folder that is not there yet passes")
    _SelfTestCheck(Not _WV2_FolderBelowFile("relative-" & @AutoItPID), "a relative folder passes")
    _SelfTestCheck(Not _WV2_FolderBelowFile("Z:\no-such-" & @AutoItPID), "a path that leads nowhere is left to the runtime")

    _SelfTestSame(_Outcome(_WebView2_Create(0, 0, 0, 10, 10, $sBase & "\file.au3\WebView2", False), @error, @extended), _
            "0|7/0", "_WebView2_Create refuses the folder below a file with error 7")
    _SelfTestCheck(Not $__g_bWV2_Creating, "and the creation is ended")
    DirRemove($sBase, 1)
EndFunc   ; ==> _TestUserDataFolder

; #FUNCTION# ====================================================================================================================
; Name ..........: _DeliverMessages
; Description ...: Delivers the messages of the thread to their windows, the way a wait does before it looks
; ===============================================================================================================================
Func _DeliverMessages()
    Local $tMSG = DllStructCreate("hwnd hWnd;uint message;wparam wParam;lparam lParam;dword time;int pt[2]")
    While DllCall("user32.dll", "bool", "PeekMessageW", "struct*", $tMSG, "hwnd", 0, "uint", 0, "uint", 0, "uint", 1)[0]
        DllCall("user32.dll", "lresult", "DispatchMessageW", "struct*", $tMSG)
    WEnd
EndFunc   ; ==> _DeliverMessages

; #FUNCTION# ====================================================================================================================
; Name ..........: _Outcome
; Description ...: Result and @error/@extended of a call as one text: result|error/extended
; Remarks .......: The macros are read in the arguments: a function starts with both at 0.
; ===============================================================================================================================
Func _Outcome($vResult, $iError, $iExtended)
    Return $vResult & "|" & $iError & "/" & $iExtended
EndFunc   ; ==> _Outcome

; ===============================================================================================================================
; End of CreationSelfTest.au3
; ===============================================================================================================================
