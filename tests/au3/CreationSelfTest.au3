#include "..\..\Include\WebView2_Native.au3"
#include <File.au3>
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: CreationSelfTest
; Description ...: Self-test of what guards a creation and which DLLs the UDF loads (Include/WebView2_Callbacks.au3) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: the guard against a second creation, a
; user data folder that is a file or lies below one, the end of a wait that nobody
; answers or the runtime refuses, that a window message with a pointer and a result
; code is no answer - posted to the thread or to the window of the UDF - which
; helper DLL the UDF loads, that one without the export the waits need is not
; used, and that a relative path of a DLL is taken relative to the folder of the
; script, not to the working directory. What the wait reads from the handler of
; the helper DLL is HelperProtocolSelfTest.au3. That the runtime really refuses a
; creation is covered live by Examples/Example_LiveSmoke.au3: for a parent window
; that is no window it refuses the controller, and _WebView2_Create answers error
; 4 with the HRESULT. That a second process cannot change a creation is covered
; live by Examples/Example_CreationMessage.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/CreationSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

_TestCreateGuard()
_TestWaitRefused()
_TestWaitTimeout()
_TestWaitPostedMessage()
_TestHelperSwitch()
_TestHelperWrongFile()
_TestHelperTooOld()
_TestHelperRelativePath()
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
; Name ..........: _TestWaitRefused
; Description ...: A creation the runtime refused ends the wait at once; one that succeeded is handed out
; Remarks .......: The handlers of AutoIt keep the answer in the globals: that is
;                  the path of a script without the helper DLL.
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
; Description ...: A message with a pointer and a result code is no answer, posted to the thread or to the window of the UDF
; Remarks .......: Without the helper DLL the handlers of AutoIt keep the answer in
;                  the globals; the wait has to look there only.
; ===============================================================================================================================
Func _TestWaitPostedMessage()
    _WV2CB_ResetCreationState()
    Local $aThread = DllCall("kernel32.dll", "dword", "GetCurrentThreadId")

    ; A thread message is what a wait finds in the queue of the thread
    DllCall("user32.dll", "bool", "PostThreadMessageW", "dword", $aThread[0], "uint", $WM_WV2_ENVIRONMENT_CREATED, _
            "wparam", 2147500037, "lparam", 4660)
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(150), @error, @extended), "0|1/0", _
            "a refusal that was posted to the thread is not an answer")
    _SelfTestCheck(Not $__g_bWV2_EnvironmentReady And $__g_iWV2_EnvironmentResult = 0 And $__g_pWV2_PendingEnvironment = 0, _
            "and nothing of it is kept for the environment")

    DllCall("user32.dll", "bool", "PostThreadMessageW", "dword", $aThread[0], "uint", $WM_WV2_CONTROLLER_CREATED, _
            "wparam", 0, "lparam", 4660)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|1/0", _
            "a controller pointer that was posted to the thread is not handed out")
    _SelfTestCheck(Not $__g_bWV2_ControllerReady And $__g_iWV2_ControllerResult = 0 And $__g_pWV2_PendingController = 0, _
            "and nothing of it is kept for the controller")

    ; A window message is what the procedure of the UDF receives
    Local $hNotify = _WV2CB_NotifyWindow()
    _SelfTestCheck($hNotify <> 0, "the window of the UDF is there")
    If $hNotify = 0 Then Return

    DllCall("user32.dll", "bool", "PostMessageW", "hwnd", $hNotify, "uint", $WM_WV2_ENVIRONMENT_CREATED, _
            "wparam", 0, "lparam", 4660)
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(150), @error, @extended), "0|1/0", _
            "an environment pointer that was posted to the window is not handed out")
    _SelfTestCheck(Not $__g_bWV2_EnvironmentReady And $__g_pWV2_PendingEnvironment = 0, _
            "and nothing of it is kept for the environment")

    DllCall("user32.dll", "bool", "PostMessageW", "hwnd", $hNotify, "uint", $WM_WV2_CONTROLLER_CREATED, _
            "wparam", 2147500037, "lparam", 0)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|1/0", _
            "a refusal that was posted to the window is not an answer")
    _SelfTestCheck(Not $__g_bWV2_ControllerReady And $__g_iWV2_ControllerResult = 0, _
            "and nothing of it is kept for the controller")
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
;                  architecture lies two levels above the script, in bin/. It leaves
;                  the helper loaded; _TestHelperTooOld puts it away again.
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
; Name ..........: _TestHelperTooOld
; Description ...: A DLL without WV2Helper_GetHandlerResult is not used; the next place is tried
; Remarks .......: user32.dll is a DLL without that export. It is tried first, the
;                  way a script names a helper in $sPath. It puts the helper away
;                  again, so that the next test starts without one.
; ===============================================================================================================================
Func _TestHelperTooOld()
    Local $hHelper = _WV2CB_LoadHelperDll(@SystemDir & "\user32.dll")
    Local $iError = @error
    _SelfTestCheck($hHelper > 0 And $iError = 0, "after a DLL without the export, the helper DLL is loaded")
    _SelfTestCheck(StringLower($__g_sWV2_HelperPath) <> StringLower(@SystemDir & "\user32.dll"), _
            "and the DLL without the export is not the one in use")
    _WV2CB_Cleanup()
EndFunc   ; ==> _TestHelperTooOld

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHelperRelativePath
; Description ...: A relative path in $sPath counts from the folder of the script, never from the working directory
; Remarks .......: Copies of the two DLLs of this architecture lie under the working
;                  directory, two levels down: one each under a name of their own,
;                  and once more under their own name in bin\ above the working
;                  directory, where ..\..\bin leads from there. The path that counts
;                  from the folder of the script leads two levels up. The DLL in the
;                  process is told apart by the file the loader names for it. The
;                  UDF keeps the loader, so the test puts it away by hand for its
;                  second call; it stays loaded, and the working directory is put
;                  back.
; ===============================================================================================================================
Func _TestHelperRelativePath()
    Local $sArch = @AutoItX64 ? "_x64" : "_x86"
    Local $sBin = _PathFull(@ScriptDir & "\..\..\bin")
    Local $sBase = @TempDir & "\wv2-creation-selftest-path-" & @AutoItPID
    Local $sDir = @WorkingDir
    DirRemove($sBase, 1)
    DirCreate($sBase & "\one\cwd\sub")
    DirCreate($sBase & "\bin")
    FileCopy($sBin & "\WebView2Helper" & $sArch & ".dll", $sBase & "\one\cwd\sub\planted-helper.dll")
    FileCopy($sBin & "\WebView2Loader" & $sArch & ".dll", $sBase & "\one\cwd\sub\planted-loader.dll")
    FileCopy($sBin & "\WebView2Helper" & $sArch & ".dll", $sBase & "\bin\WebView2Helper" & $sArch & ".dll")
    FileCopy($sBin & "\WebView2Loader" & $sArch & ".dll", $sBase & "\bin\WebView2Loader" & $sArch & ".dll")
    FileChangeDir($sBase & "\one\cwd")

    ; The path of the script leads below the working directory. Taken from the
    ; folder of the script it is not there, and the search ends in bin/ above it
    _WV2CB_Cleanup()
    Local $hHelper = _WV2CB_LoadHelperDll("sub\planted-helper.dll")
    _SelfTestCheck($hHelper > 0 And _LoadedModuleName("planted-helper.dll") = "", _
            "a helper DLL that a relative path reaches from the working directory is not loaded")
    _SelfTestSame($__g_sWV2_HelperPath, @ScriptDir & "\..\..\bin\WebView2Helper" & $sArch & ".dll", _
            "the helper in use is the one the search finds two levels above the script")
    _SelfTestSame(StringLower(_LoadedModuleName("WebView2Helper" & $sArch & ".dll")), StringLower($sBin & "\WebView2Helper" & $sArch & ".dll"), _
            "and that is the file the process has loaded")

    Local $hLoader = _WebView2_GetLoaderDll("sub\planted-loader.dll")
    _SelfTestCheck($hLoader > 0 And _LoadedModuleName("planted-loader.dll") = "", _
            "a loader DLL that a relative path reaches from the working directory is not loaded")
    _SelfTestSame($__g_sWV2_LoaderPath, @ScriptDir & "\..\..\bin\WebView2Loader" & $sArch & ".dll", _
            "the loader in use is the one the search finds two levels above the script")

    ; The path of the script leads up to bin\. Taken from the working directory it
    ; would lead to the copies there
    _WV2CB_Cleanup()
    $hHelper = _WV2CB_LoadHelperDll("..\..\bin\WebView2Helper" & $sArch & ".dll")
    _SelfTestSame(StringLower(_LoadedModuleName("WebView2Helper" & $sArch & ".dll")), StringLower($sBin & "\WebView2Helper" & $sArch & ".dll"), _
            "a relative path to the helper counts from the folder of the script, not from the working directory")

    DllClose($__g_hWV2_LoaderDll)
    $__g_hWV2_LoaderDll = 0
    $__g_sWV2_LoaderPath = ""
    $hLoader = _WebView2_GetLoaderDll("..\..\bin\WebView2Loader" & $sArch & ".dll")
    _SelfTestCheck($hLoader > 0, "the loader is loaded again")
    _SelfTestSame(StringLower(_LoadedModuleName("WebView2Loader" & $sArch & ".dll")), StringLower($sBin & "\WebView2Loader" & $sArch & ".dll"), _
            "a relative path to the loader counts from the folder of the script, not from the working directory")

    FileChangeDir($sDir)
    DirRemove($sBase, 1)
EndFunc   ; ==> _TestHelperRelativePath

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestUserDataFolder
; Description ...: A user data folder that is a file or lies below one is found out before the runtime is started
; Remarks .......: Last test: the loader DLL that _TestHelperRelativePath loaded stays for the process.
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
; Name ..........: _Outcome
; Description ...: Result and @error/@extended of a call as one text: result|error/extended
; Remarks .......: The macros are read in the arguments: a function starts with both at 0.
; ===============================================================================================================================
Func _Outcome($vResult, $iError, $iExtended)
    Return $vResult & "|" & $iError & "/" & $iExtended
EndFunc   ; ==> _Outcome

; #FUNCTION# ====================================================================================================================
; Name ..........: _LoadedModuleName
; Description ...: The file the process loaded under a name, in the spelling of the loader; "" when there is none
; ===============================================================================================================================
Func _LoadedModuleName($sFile)
    Local $aModule = DllCall("kernel32.dll", "ptr", "GetModuleHandleW", "wstr", $sFile)
    If $aModule[0] = 0 Then Return ""
    Local $aName = DllCall("kernel32.dll", "dword", "GetModuleFileNameW", "ptr", $aModule[0], "wstr", "", "dword", 520)
    Return $aName[2]
EndFunc   ; ==> _LoadedModuleName

; ===============================================================================================================================
; End of CreationSelfTest.au3
; ===============================================================================================================================
