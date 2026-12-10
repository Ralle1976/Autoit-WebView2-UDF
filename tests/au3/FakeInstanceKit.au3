#include-once
#include "FakeComKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: FakeInstanceKit
; Description ...: Two fake WebView2 instances, fake event arguments and a place for what the test callbacks saw
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The shared handlers of WebView2_Events.au3 tell the instances apart by the sender
; an event names. A fake instance is an object whose add_ slots remember the handler
; the UDF registers; _NavigationCompleted*() and _MessagePosted*() then call Invoke
; on that handler with the instance as the sender, the way the runtime does.
;
; Put a value in $g_iAddResultA or $g_iAddResultB before a _WebView2_Set*Callback()
; to make the "runtime" refuse the registration.
; ===============================================================================================================================

Global $g_pFakeA = 0
Global $g_pFakeB = 0

; What the instances registered
Global $g_pNavigationHandlerA = 0
Global $g_pNavigationHandlerB = 0
Global $g_pMessageHandlerA = 0
Global $g_pMessageHandlerB = 0
Global $g_iAddCallsA = 0
Global $g_iAddCallsB = 0
Global $g_iAddResultA = 0
Global $g_iAddResultB = 0

; The arguments of an event
Global $g_pFakeNavigationArgs = 0
Global $g_pFakeMessageArgs = 0
Global $g_iFakeIsSuccess = 1     ; what get_IsSuccess answers
Global $g_iFakeTryString = 0     ; what TryGetWebMessageAsString answers; anything but S_OK stands for a JSON post
Global $g_sFakePosted = ""       ; the text of a plain post
Global $g_sFakeJson = ""         ; the text of a JSON post
Global $g_sFakeSource = ""       ; what get_Source answers: the address of the document that raised the event
Global $g_iFakeSource = 0        ; what get_Source answers; anything but S_OK stands for a runtime that does not tell

; What the callbacks of the test saw
Global $g_iNavigationA = 0
Global $g_iNavigationB = 0
Global $g_iNavigationRef = 0
Global $g_sNavigationOutcome = ""
Global $g_iMessageA = 0
Global $g_iMessageB = 0
Global $g_iMessageRef = 0
Global $g_sMessageSeen = ""

; References to functions, registered as callbacks by the tests
Global $g_vNavigationRef = _SeenNavigationByReference
Global $g_vMessageRef = _SeenMessageByReference

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeInstances
; Description ...: The two fake instances and the two fake event arguments
; ===============================================================================================================================
Func _FakeInstances()
    Local $aSlots[61]
    $aSlots[15] = DllCallbackRegister("_FakeAddNavigationA", "long", "ptr;ptr;ptr")   ; add_NavigationCompleted
    $aSlots[34] = DllCallbackRegister("_FakeAddMessageA", "long", "ptr;ptr;ptr")      ; add_WebMessageReceived
    $g_pFakeA = _FakeComObject($aSlots)

    $aSlots[15] = DllCallbackRegister("_FakeAddNavigationB", "long", "ptr;ptr;ptr")
    $aSlots[34] = DllCallbackRegister("_FakeAddMessageB", "long", "ptr;ptr;ptr")
    $g_pFakeB = _FakeComObject($aSlots)

    Local $aArgs[6]
    $aArgs[3] = DllCallbackRegister("_FakeGetIsSuccess", "long", "ptr;ptr")
    $g_pFakeNavigationArgs = _FakeComObject($aArgs)

    $aArgs[3] = DllCallbackRegister("_FakeGetSource", "long", "ptr;ptr")      ; get_Source
    $aArgs[5] = DllCallbackRegister("_FakeTryGetString", "long", "ptr;ptr")   ; TryGetWebMessageAsString
    $aArgs[4] = DllCallbackRegister("_FakeGetJson", "long", "ptr;ptr")        ; get_WebMessageAsJson
    $g_pFakeMessageArgs = _FakeComObject($aArgs)
EndFunc   ; ==> _FakeInstances

; #FUNCTION# ====================================================================================================================
; Name ..........: _NavigationCompletedA, _NavigationCompletedB, _MessagePostedA, _MessagePostedB
; Description ...: Raise the event on the instance, through Invoke of the handler it registered
; ===============================================================================================================================
Func _NavigationCompletedA()
    _FakeComRaise($g_pNavigationHandlerA, $g_pFakeA, $g_pFakeNavigationArgs)
EndFunc   ; ==> _NavigationCompletedA

Func _NavigationCompletedB()
    _FakeComRaise($g_pNavigationHandlerB, $g_pFakeB, $g_pFakeNavigationArgs)
EndFunc   ; ==> _NavigationCompletedB

Func _MessagePostedA()
    _FakeComRaise($g_pMessageHandlerA, $g_pFakeA, $g_pFakeMessageArgs)
EndFunc   ; ==> _MessagePostedA

Func _MessagePostedB()
    _FakeComRaise($g_pMessageHandlerB, $g_pFakeB, $g_pFakeMessageArgs)
EndFunc   ; ==> _MessagePostedB

; #FUNCTION# ====================================================================================================================
; Name ..........: _ResetSeen
; Description ...: Nothing was seen since the last event
; ===============================================================================================================================
Func _ResetSeen()
    $g_iNavigationA = 0
    $g_iNavigationB = 0
    $g_iNavigationRef = 0
    $g_sNavigationOutcome = ""
    $g_iMessageA = 0
    $g_iMessageB = 0
    $g_iMessageRef = 0
    $g_sMessageSeen = ""
EndFunc   ; ==> _ResetSeen

; #FUNCTION# ====================================================================================================================
; Name ..........: _Outcome
; Description ...: Result and @error/@extended of a call as one text: result|error/extended
; Remarks .......: The macros are read in the arguments: a function starts with both at 0.
; ===============================================================================================================================
Func _Outcome($vResult, $iError, $iExtended)
    Return $vResult & "|" & $iError & "/" & $iExtended
EndFunc   ; ==> _Outcome

; ===============================================================================================================================
; The add_ slots of the fake instances
; ===============================================================================================================================
Func _FakeAddNavigationA($pSelf, $pHandler, $pToken)
    $g_pNavigationHandlerA = $pHandler
    $g_iAddCallsA += 1
    DllStructSetData(DllStructCreate("int64", $pToken), 1, 1)
    Return $g_iAddResultA
EndFunc   ; ==> _FakeAddNavigationA

Func _FakeAddNavigationB($pSelf, $pHandler, $pToken)
    $g_pNavigationHandlerB = $pHandler
    $g_iAddCallsB += 1
    DllStructSetData(DllStructCreate("int64", $pToken), 1, 1)
    Return $g_iAddResultB
EndFunc   ; ==> _FakeAddNavigationB

Func _FakeAddMessageA($pSelf, $pHandler, $pToken)
    $g_pMessageHandlerA = $pHandler
    DllStructSetData(DllStructCreate("int64", $pToken), 1, 1)
    Return $g_iAddResultA
EndFunc   ; ==> _FakeAddMessageA

Func _FakeAddMessageB($pSelf, $pHandler, $pToken)
    $g_pMessageHandlerB = $pHandler
    DllStructSetData(DllStructCreate("int64", $pToken), 1, 1)
    Return $g_iAddResultB
EndFunc   ; ==> _FakeAddMessageB

; ===============================================================================================================================
; The methods of the fake event arguments
; ===============================================================================================================================
Func _FakeGetIsSuccess($pSelf, $pOut)
    DllStructSetData(DllStructCreate("int", $pOut), 1, $g_iFakeIsSuccess)
    Return 0
EndFunc   ; ==> _FakeGetIsSuccess

Func _FakeGetSource($pSelf, $ppText)
    If $g_iFakeSource <> 0 Then Return $g_iFakeSource
    DllStructSetData(DllStructCreate("ptr", $ppText), 1, _FakeComWideString($g_sFakeSource))
    Return 0
EndFunc   ; ==> _FakeGetSource

Func _FakeTryGetString($pSelf, $ppText)
    If $g_iFakeTryString <> 0 Then Return $g_iFakeTryString
    DllStructSetData(DllStructCreate("ptr", $ppText), 1, _FakeComWideString($g_sFakePosted))
    Return 0
EndFunc   ; ==> _FakeTryGetString

Func _FakeGetJson($pSelf, $ppText)
    DllStructSetData(DllStructCreate("ptr", $ppText), 1, _FakeComWideString($g_sFakeJson))
    Return 0
EndFunc   ; ==> _FakeGetJson

; ===============================================================================================================================
; The callbacks the tests register
; ===============================================================================================================================
Func _SeenNavigationA($bSuccess)
    $g_iNavigationA += 1
    $g_sNavigationOutcome = $bSuccess
EndFunc   ; ==> _SeenNavigationA

Func _SeenNavigationB($bSuccess)
    $g_iNavigationB += 1
    $g_sNavigationOutcome = $bSuccess
EndFunc   ; ==> _SeenNavigationB

Func _SeenNavigationByReference($bSuccess)
    $g_iNavigationRef += 1
    $g_sNavigationOutcome = $bSuccess
EndFunc   ; ==> _SeenNavigationByReference

Func _SeenMessageA($sMessage)
    $g_iMessageA += 1
    $g_sMessageSeen = $sMessage
EndFunc   ; ==> _SeenMessageA

Func _SeenMessageB($sMessage)
    $g_iMessageB += 1
    $g_sMessageSeen = $sMessage
EndFunc   ; ==> _SeenMessageB

Func _SeenMessageByReference($sMessage)
    $g_iMessageRef += 1
    $g_sMessageSeen = $sMessage
EndFunc   ; ==> _SeenMessageByReference

; ===============================================================================================================================
; End of FakeInstanceKit.au3
; ===============================================================================================================================
