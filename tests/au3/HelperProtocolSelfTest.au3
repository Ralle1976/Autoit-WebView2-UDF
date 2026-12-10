#include "..\..\Include\WebView2_Native.au3"
#include "FakeComKit.au3"
#include "SelfTestKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: HelperProtocolSelfTest
; Description ...: Self-test of what the wait of a creation reads from the handler of the helper DLL (src/WebView2Helper.c) that needs no browser
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; What can be measured without WebView2: that the wait reads the result of a
; creation from the handler of the helper DLL itself, whatever a message says,
; also when that message was delivered before the wait, that an answer of
; another handler is not taken for the one in use, also when both arrive
; before the wait looks, and that what is kept for a controller is put away
; before the runtime is asked for one.
;
; The call the runtime makes into a handler is made by hand, so every test here
; needs the helper DLL of the architecture of the interpreter from bin/. What a
; creation guards, and the same waits without the helper DLL, are
; CreationSelfTest.au3.
;
; Usage (exit code 0 when every check passes):
;     AutoIt3.exe /ErrorStdOut tests/au3/HelperProtocolSelfTest.au3
;     python scripts/run_checks.py --autoit3 <AutoIt3.exe>
; ===============================================================================================================================

; The fakes of _FakeController: callbacks and objects, kept for the run
Global $g_hFakeRef = 0
Global $g_hFakeCore = 0
Global $g_apFakeCore[2] = [0, 0]
Global $g_apFakeCtrl[2] = [0, 0]

_TestHelperProtocol()
_TestStaleAnswer()
_TestControllerFence()
Exit _SelfTestDone("helper-protocol-selftest")

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestHelperProtocol
; Description ...: The wait reads the result of a creation from the handler of the helper DLL, not from a message
; Remarks .......: The call the runtime makes into the handler is made by hand:
;                  Invoke with the HRESULT and no object. This is the agreement
;                  between src/WebView2Helper.c and the UDF, so it needs the DLL of
;                  this architecture from bin/. The helper is not initialized first,
;                  the way _WebView2_Create does it: the handler has to stand that;
;                  its lock is there from the start of the DLL.
; ===============================================================================================================================
Func _TestHelperProtocol()
    _WV2CB_ResetCreationState()
    Local $hHelper = _WV2CB_LoadHelperDll()
    _SelfTestCheck($hHelper > 0, "the helper DLL of this architecture is loaded from bin/")
    If $hHelper = 0 Then Return

    ; What the fallback would hand out: the helper's handler has to be another one
    Local $pAutoIt = _WV2CB_CreateControllerHandler_AutoIt()
    Local $hWnd = GUICreate("helper-protocol-selftest")
    Local $pHandler = _WV2CB_CreateControllerHandler($hWnd)
    _SelfTestCheck($pHandler <> 0 And $pHandler <> $pAutoIt, "the UDF hands out the handler of the helper DLL")
    If $pHandler = 0 Or $pHandler = $pAutoIt Then Return GUIDelete($hWnd)
    _SelfTestCheck($__g_pWV2_ControllerHandler = $pHandler, "and keeps that handler for the wait")
    _SelfTestCheck(_WV2CB_NotifyWindow() <> 0 And _WV2CB_NotifyWindow() <> $hWnd, _
            "the handler reports on a window of the UDF, not on the window of the script")

    ; The runtime did not call this handler, so there is nothing to read
    Local $iResult = 1, $pObject = 1, $pWebView = 1
    _SelfTestCheck(Not _WV2CB_HandlerAnswer($pHandler, $iResult, $pObject, $pWebView) And $iResult = 0 And $pObject = 0 And $pWebView = 0, _
            "the helper answers nothing for a handler the runtime did not call")
    _SelfTestCheck(Not _WV2CB_HandlerAnswer(0, $iResult, $pObject, $pWebView), "nor for no handler")
    _SelfTestCheck(Not _WV2CB_HandlerAnswer(Ptr(0x1234), $iResult, $pObject, $pWebView), "nor for a pointer that leads nowhere")
    ; Memory that is readable and says at the place of the answer that there is one
    Local $tNoHandler = DllStructCreate("int[16]")
    For $i = 1 To 16
        DllStructSetData($tNoHandler, 1, 1, $i)
    Next
    _SelfTestCheck(Not _WV2CB_HandlerAnswer(DllStructGetPtr($tNoHandler), $iResult, $pObject, $pWebView), _
            "nor for memory that is no handler, whatever it says at the place of the answer")

    ; Nobody has answered this handler: a message with a pointer and a result code
    ; changes nothing about that, with the helper DLL loaded
    DllCall("user32.dll", "bool", "PostMessageW", "hwnd", _WV2CB_NotifyWindow(), "uint", $WM_WV2_CONTROLLER_CREATED, _
            "wparam", 0, "lparam", 4660)
    _DeliverMessages()
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|1/0", _
            "a message with a pointer and a result code is no answer from a handler of the helper")
    _SelfTestCheck($__g_pWV2_PendingController = 0 And Not $__g_bWV2_ControllerReady, _
            "and nothing of it is kept for the controller")

    ; Invoke is the fourth slot of a handler: QueryInterface, AddRef, Release, Invoke
    Local $pInvoke = _HandlerInvoke($pHandler)
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _SelfTestCheck(_WV2CB_HandlerAnswer($pHandler, $iResult, $pObject, $pWebView) And $iResult = -2146959355 _
            And $pObject = 0 And $pWebView = 0, "the helper answers the refusal it keeps for that handler, signed, with no object")
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(1000), @error, @extended), "0|2/-2146959355", _
            "a refusal the helper keeps ends the wait with the HRESULT, not with a timeout")

    ; A message is delivered to its window before the wait pumps, here or by AutoIt
    ; between two statements: it writes nothing into the UDF, the answer is with the
    ; helper. What _WebView2_Create does between the handler and the wait is the fence
    _WV2CB_FenceControllerState()
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _DeliverMessages()
    _SelfTestCheck($__g_pWV2_ControllerHandler = $pHandler And Not $__g_bWV2_ControllerReady And $__g_iWV2_ControllerResult = 0, _
            "a refusal of the controller that was delivered writes nothing into the UDF, and the handler is still the one in use")
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(300), @error, @extended), "0|2/-2146959355", _
            "and the wait still answers it with the HRESULT, not with a timeout")

    Local $pEnvironment = _WV2CB_CreateEnvironmentHandler($hWnd)
    _WV2CB_FenceControllerState()
    DllCallAddress("long", _HandlerInvoke($pEnvironment), "ptr", $pEnvironment, "long", -2147467259, "ptr", 0)
    _DeliverMessages()
    _SelfTestCheck(Not $__g_bWV2_EnvironmentReady And $__g_iWV2_EnvironmentResult = 0, _
            "the message of the environment writes nothing into the UDF either")
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(300), @error, @extended), "0|2/-2147467259", _
            "and the wait for the environment answers the HRESULT of its handler")

    ; Called with S_OK and no controller: there is none to hand out, and that is no timeout
    Local $pEmpty = _WV2CB_CreateControllerHandler(0)
    DllCallAddress("long", _HandlerInvoke($pEmpty), "ptr", $pEmpty, "long", 0, "ptr", 0)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|2/0", _
            "a handler called with S_OK and no controller ends the wait with error 2")

    ; The DLL is loaded and a call for one of its handlers failed: the handlers of
    ; AutoIt report through the globals, and the wait reads those
    _WV2CB_ResetCreationState()
    $__g_bWV2_EnvironmentReady = True
    $__g_iWV2_EnvironmentResult = -2147467259
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(150), @error, @extended), "0|2/-2147467259", _
            "with the helper DLL loaded, the globals of the AutoIt handlers end the wait for the environment")
    $__g_bWV2_ControllerReady = True
    $__g_iWV2_ControllerResult = -2147467259
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|2/-2147467259", _
            "and the one for the controller")

    _WV2CB_ResetCreationState()
    GUIDelete($hWnd)
EndFunc   ; ==> _TestHelperProtocol

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestStaleAnswer
; Description ...: Two handlers answer before the wait looks, the earlier one last: the wait hands out what its own handler got
; Remarks .......: Needs the helper DLL of this architecture, like _TestHelperProtocol.
;                  Two answers that come within one round of the wait reach it
;                  together, in the order the messages were delivered. The
;                  controllers are fakes with the three calls the helper makes:
;                  AddRef, Release and get_CoreWebView2.
; ===============================================================================================================================
Func _TestStaleAnswer()
    _WV2CB_ResetCreationState()
    Local $hHelper = _WV2CB_LoadHelperDll()
    _SelfTestCheck($hHelper > 0, "the helper DLL of this architecture is loaded for the late answers")
    If $hHelper = 0 Then Return

    Local $pEarlier = _WV2CB_CreateControllerHandler(0)
    Local $pOwn = _WV2CB_CreateControllerHandler(0)
    _SelfTestCheck($pEarlier <> 0 And $pOwn <> 0 And $pEarlier <> $pOwn, "two creations have a handler each")
    If $pEarlier = 0 Or $pOwn = 0 Or $pEarlier = $pOwn Then Return _WV2CB_ResetCreationState()

    Local $pCtrlEarlier = _FakeController(0), $pCtrlOwn = _FakeController(1)
    ; The later creation is answered first, then the earlier one, and only then does the wait look
    DllCallAddress("long", _HandlerInvoke($pOwn), "ptr", $pOwn, "long", 0, "ptr", $pCtrlOwn)
    DllCallAddress("long", _HandlerInvoke($pEarlier), "ptr", $pEarlier, "long", 0, "ptr", $pCtrlEarlier)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(300), @error, @extended), $pCtrlOwn & "|0/0", _
            "the wait hands out the controller its own handler was given, not the one of the earlier creation")
    _SelfTestCheck($__g_pWV2_PendingWebView2 = $g_apFakeCore[1], "and the CoreWebView2 of that controller")

    ; The next creation is refused, and an earlier one succeeds afterwards: a refusal
    ; is what the runtime said about this one
    Local $pRefused = _WV2CB_CreateControllerHandler(0)
    DllCallAddress("long", _HandlerInvoke($pRefused), "ptr", $pRefused, "long", -2147467259, "ptr", 0)
    DllCallAddress("long", _HandlerInvoke($pEarlier), "ptr", $pEarlier, "long", 0, "ptr", $pCtrlEarlier)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(300), @error, @extended), "0|2/-2147467259", _
            "a refusal of its own handler is not covered by the success of an earlier one")

    ; The same for the environment
    Local $pEnvEarlier = _WV2CB_CreateEnvironmentHandler(0)
    Local $pEnvOwn = _WV2CB_CreateEnvironmentHandler(0)
    DllCallAddress("long", _HandlerInvoke($pEnvOwn), "ptr", $pEnvOwn, "long", 0, "ptr", $pCtrlOwn)
    DllCallAddress("long", _HandlerInvoke($pEnvEarlier), "ptr", $pEnvEarlier, "long", 0, "ptr", $pCtrlEarlier)
    _SelfTestSame(_Outcome(_WV2CB_WaitForEnvironment(300), @error, @extended), $pCtrlOwn & "|0/0", _
            "and the wait for the environment hands out the environment its own handler was given")

    ; Asked afterwards, the earlier handlers answer with what they were given
    Local $iResult = 0, $pObject = 0, $pWebView = 0
    _WV2CB_HandlerAnswer($pEarlier, $iResult, $pObject, $pWebView)
    _SelfTestCheck($pObject = $pCtrlEarlier And $pWebView = $g_apFakeCore[0], "the earlier controller handler keeps the earlier controller and core")
    _WV2CB_HandlerAnswer($pEnvEarlier, $iResult, $pObject, $pWebView)
    _SelfTestCheck($pObject = $pCtrlEarlier And $pWebView = 0, "the earlier environment handler keeps the earlier environment")

    _WV2CB_ResetCreationState()
EndFunc   ; ==> _TestStaleAnswer

; #FUNCTION# ====================================================================================================================
; Name ..........: _TestControllerFence
; Description ...: A late answer of an earlier creation is not the answer of the next one
; Remarks .......: Needs the helper DLL of this architecture, like _TestHelperProtocol.
;                  Its handler is made to report a refusal, the way the runtime reports
;                  one for a creation that was given up.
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
    Local $pInvoke = _HandlerInvoke($pHandler)

    ; What the wait for the environment leaves, and a late answer of the controller
    ; of that creation, delivered meanwhile: the UDF keeps nothing of it
    $__g_bWV2_EnvironmentReady = True
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _DeliverMessages()
    _SelfTestCheck(Not $__g_bWV2_ControllerReady And $__g_pWV2_PendingController = 0, _
            "a late answer of an earlier creation is kept out of the UDF")

    ; The next creation gets a handler of its own before the fence runs, the way
    ; _WebView2_Create makes it and then puts away what is kept for a controller
    Local $pNext = _WV2CB_CreateControllerHandler(0)
    _SelfTestCheck($pNext <> 0 And $pNext <> $pHandler, "the next creation gets a handler of its own")
    If $pNext = 0 Or $pNext = $pHandler Then Return _WV2CB_ResetCreationState()
    _WV2CB_FenceControllerState()
    _SelfTestCheck(Not $__g_bWV2_ControllerReady And $__g_pWV2_PendingController = 0 And $__g_pWV2_PendingWebView2 = 0 _
            And $__g_iWV2_ControllerResult = 0, "the fence puts away what is kept for a controller")
    _SelfTestCheck($__g_bWV2_EnvironmentReady, "and leaves what is kept for the environment")
    _SelfTestCheck($__g_pWV2_ControllerHandler = $pNext, "and the handler of the creation that runs")
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(30), @error, @extended), "0|1/0", _
            "so the wait for the next controller does not answer with the old result")

    ; The runtime reports the earlier one given up before the next one waits: that
    ; answer goes to the handler of the earlier creation, not to the one in use
    DllCallAddress("long", $pInvoke, "ptr", $pHandler, "long", -2146959355, "ptr", 0)
    _DeliverMessages()
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|1/0", _
            "the late refusal of the earlier handler does not end the wait of the next one")

    DllCallAddress("long", _HandlerInvoke($pNext), "ptr", $pNext, "long", -2147467259, "ptr", 0)
    _SelfTestSame(_Outcome(_WV2CB_WaitForController(150), @error, @extended), "0|2/-2147467259", _
            "the wait answers with what the handler of this creation was called with")

    Local $sNative = FileRead(@ScriptDir & "\..\..\Include\WebView2_Native.au3")
    Local $iFence = StringInStr($sNative, "_WV2CB_FenceControllerState()")
    _SelfTestCheck($iFence > 0 And StringInStr($sNative, 'DllCallAddress("long", $pCreateController') > $iFence, _
            "_WebView2_Create puts it away before it asks the runtime for a controller")
    _WV2CB_ResetCreationState()
EndFunc   ; ==> _TestControllerFence

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeController
; Description ...: An object with the three calls the helper makes on a controller, and a CoreWebView2 of its own
; Syntax ........: _FakeController($iIndex)
; Parameters ....: $iIndex - 0 or 1: which controller, and which CoreWebView2 it hands out
; Return values .: Pointer to the object
; Remarks .......: Slots from 0: AddRef at 1, Release at 2, get_CoreWebView2 at 25.
;                  A CoreWebView2 needs AddRef only. The callbacks of the fakes are
;                  registered without ByRef: DllCallbackRegister answers no handle
;                  for a function with a ByRef parameter.
; ===============================================================================================================================
Func _FakeController($iIndex)
    If $g_hFakeRef = 0 Then
        $g_hFakeRef = DllCallbackRegister("_FakeRef", "ulong", "ptr")
        $g_hFakeCore = DllCallbackRegister("_FakeGetCore", "long", "ptr;ptr")
    EndIf

    Local $aCore[3] = [0, $g_hFakeRef, $g_hFakeRef]
    $g_apFakeCore[$iIndex] = _FakeComObject($aCore)
    Local $aController[26] = [0, $g_hFakeRef, $g_hFakeRef]
    $aController[25] = $g_hFakeCore
    $g_apFakeCtrl[$iIndex] = _FakeComObject($aController)
    Return $g_apFakeCtrl[$iIndex]
EndFunc   ; ==> _FakeController

Func _FakeRef($pSelf)
    Return 1
EndFunc   ; ==> _FakeRef

Func _FakeGetCore($pSelf, $pOut)
    Local $iIndex = ($pSelf = $g_apFakeCtrl[1]) ? 1 : 0
    DllStructSetData(DllStructCreate("ptr", $pOut), 1, $g_apFakeCore[$iIndex])
    Return 0
EndFunc   ; ==> _FakeGetCore

; #FUNCTION# ====================================================================================================================
; Name ..........: _HandlerInvoke
; Description ...: Invoke of a completed handler of the helper DLL: the call the runtime makes into it
; Remarks .......: Invoke is the fourth slot of a handler: QueryInterface, AddRef, Release, Invoke
; ===============================================================================================================================
Func _HandlerInvoke($pHandler)
    Return DllStructGetData(DllStructCreate("ptr[4]", DllStructGetData(DllStructCreate("ptr", $pHandler), 1)), 1, 4)
EndFunc   ; ==> _HandlerInvoke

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

; ========================================================================================================================
; End of HelperProtocolSelfTest.au3
; ===============================================================================================================================
