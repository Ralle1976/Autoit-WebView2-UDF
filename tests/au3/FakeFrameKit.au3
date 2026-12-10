#include-once
#include "FakeComKit.au3"

; #INDEX# =======================================================================================================================
; Title .........: FakeFrameKit
; Description ...: Fake instances, frames and event arguments for the self-test of the frame navigation
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; The frame navigation has two layers: the wide event of the instance and the event a
; frame gets when it is created. A fake instance is an object whose add_ slots remember
; the handler the UDF registers, a fake frame one whose get_Name answers for the frame.
; _FakeWideNavigation(), _FakeFrameNavigation() and _FakeFrameBorn() then call Invoke on
; the handler the UDF registered, the way the runtime does.
;
; The interfaces below are the ones WebView2.h declares (SDK 1.0.3650.58), written down
; here and not taken from the UDF: a wrong identifier in the UDF shows in this test.
;
; Four instances: 0, 1 and 2 answer QueryInterface for ICoreWebView2_4, instance 3 does
; not - a runtime from before 1.0.902.49.
;
; References are counted: get_Frame and QueryInterface give one, Release takes it back.
; _FakeFrameRefsHeld() tells how many the UDF kept.
;
; Put $g_iFakeE_FAIL in $g_iFakeAddResult to make the "runtime" refuse the next add_ on an
; instance, in $g_iFakeFrameAddResult for the next add_ on a frame.
; Set $g_bFakeRefuseCreated to refuse add_FrameCreated alone.
;
; An event nothing was registered for raises nothing: the check that expects its effect
; falls red instead of the process dying on a call to address 0.
; ===============================================================================================================================

; The interfaces of the SDK, for the fake QueryInterface
Global Const $g_sFakeIID_ICoreWebView2_4 = "{20D02D59-6DF2-42DC-BD06-F98A694B1302}"
Global Const $g_sFakeIID_ICoreWebView2Frame = "{F1131A5E-9BA9-11EB-A8B3-0242AC130003}"
Global Const $g_sFakeIID_ICoreWebView2Frame2 = "{7A6A5834-D185-4DBF-B63F-4A9BC43107D4}"
Global Const $g_sFakeIID_ICoreWebView2Frame7 = "{3598CFA2-D85D-5A9F-9228-4DDE1F59EC64}"
Global Const $g_sFakeGuid = "ulong Data1;ushort Data2;ushort Data3;byte Data4[8]"
Global Const $g_iFakeS_OK = 0
Global Const $g_iFakeE_NOINTERFACE = 0x80004002
Global Const $g_iFakeE_FAIL = 0x80004005

; The instances
Global $g_pFakeView[4] = [0, 0, 0, 0]
Global $g_iFakeViewRefs[4] = [0, 0, 0, 0]
Global $g_pFakeWideHandler[4] = [0, 0, 0, 0]      ; what add_FrameNavigationStarting received
Global $g_pFakeCreatedHandler[4] = [0, 0, 0, 0]   ; what add_FrameCreated received
Global $g_iFakeWideAdds[4] = [0, 0, 0, 0]
Global $g_iFakeCreatedAdds[4] = [0, 0, 0, 0]
Global $g_iFakeAddResult = 0                       ; what the next add_ on an instance answers
Global $g_bFakeRefuseCreated = False               ; add_FrameCreated alone is refused

; The frames
Global $g_iFakeFrames = 0
Global $g_pFakeFrame[16]
Global $g_sFakeFrameName[16]
Global $g_bFakeFrameNameless[16]    ; get_Name hands over no text at all
Global $g_iFakeFrameKnows[16]       ; 1 ICoreWebView2Frame2, 2 ICoreWebView2Frame7
Global $g_iFakeFrameRefs[16]
Global $g_bFakeFrameOwnEvent[16]    ; add_NavigationStarting was registered on the frame
Global $g_iFakeFrameChildEvents = 0 ; how often add_FrameCreated was registered on a frame
Global $g_iFakeFrameAddResult = 0   ; what the next add_ on a frame answers
Global $g_iFakeNameReads = 0
Global $g_pFakeFrameHandler = 0     ; the handler of the frame navigation the frames received

; The arguments of the events
Global $g_pFakeWideArgs = 0
Global $g_pFakeFrameArgs = 0
Global $g_pFakeCreatedArgs = 0
Global $g_sFakeUri = "https://example.org/frame"
Global $g_bFakeUserInitiated = True
Global $g_bFakeRedirected = False
Global $g_iFakeNavigationId = 1
Global $g_iFakeWideCancels = 0
Global $g_iFakeFrameCancels = 0
Global $g_bFakeLastWideCancel = False
Global $g_bFakeLastFrameCancel = False
Global $g_pFakeBornFrame = 0        ; the frame get_Frame hands over

; The callbacks of the frames are registered once and shared
Global $g_hFakeFrameQuery = 0
Global $g_hFakeFrameRelease = 0
Global $g_hFakeFrameGetName = 0
Global $g_hFakeFrameAddNavigation = 0
Global $g_hFakeFrameAddChild = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeFrameViews
; Description ...: The four fake instances and the three fake event arguments
; ===============================================================================================================================
Func _FakeFrameViews()
    ; 77 slots: the vtable of ICoreWebView2_4
    Local $aSlots[77]
    $aSlots[0] = DllCallbackRegister("_FakeFrameViewQuery", "long", "ptr;ptr;ptr")
    $aSlots[2] = DllCallbackRegister("_FakeFrameReleaseView", "ulong", "ptr")
    $aSlots[17] = DllCallbackRegister("_FakeFrameAddWide", "long", "ptr;ptr;ptr")
    $aSlots[73] = DllCallbackRegister("_FakeFrameAddCreated", "long", "ptr;ptr;ptr")
    Local $i
    For $i = 0 To 3
        $g_pFakeView[$i] = _FakeComObject($aSlots)
    Next

    ; The arguments of both navigation events: one interface, two objects
    Local $aArgs[10]
    $aArgs[3] = DllCallbackRegister("_FakeFrameGetUri", "long", "ptr;ptr")
    $aArgs[4] = DllCallbackRegister("_FakeFrameGetUserInitiated", "long", "ptr;ptr")
    $aArgs[5] = DllCallbackRegister("_FakeFrameGetRedirected", "long", "ptr;ptr")
    $aArgs[8] = DllCallbackRegister("_FakeFramePutCancel", "long", "ptr;int")
    $aArgs[9] = DllCallbackRegister("_FakeFrameGetNavigationId", "long", "ptr;ptr")
    $g_pFakeWideArgs = _FakeComObject($aArgs)
    $g_pFakeFrameArgs = _FakeComObject($aArgs)

    ; The arguments of FrameCreated
    Local $aCreated[4]
    $aCreated[3] = DllCallbackRegister("_FakeFrameGetFrame", "long", "ptr;ptr")
    $g_pFakeCreatedArgs = _FakeComObject($aCreated)
EndFunc   ; ==> _FakeFrameViews

; #FUNCTION# ====================================================================================================================
; Name ..........: _FakeFrame
; Description ...: A frame that answers get_Name with the given name
; Syntax ........: _FakeFrame($sName [, $iKnows = 3 [, $bNameless = False]])
; Parameters ....: $iKnows - 1 the frame knows ICoreWebView2Frame2, 2 ICoreWebView2Frame7
; Return values .: Pointer to the frame
; ===============================================================================================================================
Func _FakeFrame($sName, $iKnows = 3, $bNameless = False)
    If $g_hFakeFrameQuery = 0 Then
        $g_hFakeFrameQuery = DllCallbackRegister("_FakeFrameQuery", "long", "ptr;ptr;ptr")
        $g_hFakeFrameRelease = DllCallbackRegister("_FakeFrameReleaseFrame", "ulong", "ptr")
        $g_hFakeFrameGetName = DllCallbackRegister("_FakeFrameGetName", "long", "ptr;ptr")
        $g_hFakeFrameAddNavigation = DllCallbackRegister("_FakeFrameAddNavigation", "long", "ptr;ptr;ptr")
        $g_hFakeFrameAddChild = DllCallbackRegister("_FakeFrameAddChild", "long", "ptr;ptr;ptr")
    EndIf

    ; 32 slots: the vtable of ICoreWebView2Frame7
    Local $aSlots[32]
    $aSlots[0] = $g_hFakeFrameQuery
    $aSlots[2] = $g_hFakeFrameRelease
    $aSlots[3] = $g_hFakeFrameGetName
    $aSlots[11] = $g_hFakeFrameAddNavigation
    $aSlots[30] = $g_hFakeFrameAddChild

    Local $i = $g_iFakeFrames
    $g_pFakeFrame[$i] = _FakeComObject($aSlots)
    $g_sFakeFrameName[$i] = $sName
    $g_bFakeFrameNameless[$i] = $bNameless
    $g_iFakeFrameKnows[$i] = $iKnows
    $g_iFakeFrames += 1
    Return $g_pFakeFrame[$i]
EndFunc   ; ==> _FakeFrame

; --- raising an event ----------------------------------------------------------------------------------------------

; The wide event: FrameNavigationStarting of the whole instance, the instance as the sender
Func _FakeWideNavigation($iInstance, $iNavigationId)
    If $g_pFakeWideHandler[$iInstance] = 0 Then Return False
    $g_iFakeNavigationId = $iNavigationId
    _FakeComRaise($g_pFakeWideHandler[$iInstance], $g_pFakeView[$iInstance], $g_pFakeWideArgs)
    Return True
EndFunc   ; ==> _FakeWideNavigation

; The event of a frame: NavigationStarting with the frame as the sender
Func _FakeFrameNavigation($pFrame, $iNavigationId)
    If $g_pFakeFrameHandler = 0 Then Return False
    $g_iFakeNavigationId = $iNavigationId
    _FakeComRaise($g_pFakeFrameHandler, $pFrame, $g_pFakeFrameArgs)
    Return True
EndFunc   ; ==> _FakeFrameNavigation

; FrameCreated on the instance: the runtime hands over a reference to the frame
Func _FakeFrameBorn($iInstance, $pFrame)
    If $g_pFakeCreatedHandler[$iInstance] = 0 Then Return False
    $g_pFakeBornFrame = $pFrame
    $g_iFakeFrameRefs[_FakeFrameIndex($pFrame)] += 1
    _FakeComRaise($g_pFakeCreatedHandler[$iInstance], $g_pFakeView[$iInstance], $g_pFakeCreatedArgs)
    Return True
EndFunc   ; ==> _FakeFrameBorn

; How many references to frames the UDF still holds
Func _FakeFrameRefsHeld()
    Local $iSum = 0
    For $i = 0 To $g_iFakeFrames - 1
        $iSum += $g_iFakeFrameRefs[$i]
    Next
    Return $iSum
EndFunc   ; ==> _FakeFrameRefsHeld

; How many references to instances the UDF still holds
Func _FakeFrameViewRefsHeld()
    Return $g_iFakeViewRefs[0] + $g_iFakeViewRefs[1] + $g_iFakeViewRefs[2] + $g_iFakeViewRefs[3]
EndFunc   ; ==> _FakeFrameViewRefsHeld

; --- the slots of the instances ------------------------------------------------------------------------------------

Func _FakeFrameViewIndex($pSelf)
    For $i = 0 To 3
        If $g_pFakeView[$i] = $pSelf Then Return $i
    Next
    Return 0
EndFunc   ; ==> _FakeFrameViewIndex

; True when the identifier at $pRIID is the one $sIID names, field by field
Func _FakeFrameIsIID($pRIID, $sIID)
    Local $tAsked = DllStructCreate($g_sFakeGuid, $pRIID)
    Local $aWords = StringSplit(StringMid($sIID, 2, 36), "-")
    ; The first field does not fit a signed 32-bit number: compare its digits
    If Hex(DllStructGetData($tAsked, 1), 8) <> $aWords[1] Then Return False
    If DllStructGetData($tAsked, 2) <> Dec($aWords[2]) Then Return False
    If DllStructGetData($tAsked, 3) <> Dec($aWords[3]) Then Return False
    Local $sBytes = $aWords[4] & $aWords[5]
    For $i = 0 To 7
        If DllStructGetData($tAsked, 4, $i + 1) <> Dec(StringMid($sBytes, $i * 2 + 1, 2)) Then Return False
    Next
    Return True
EndFunc   ; ==> _FakeFrameIsIID

; Instance 3 is a runtime without ICoreWebView2_4
Func _FakeFrameViewQuery($pSelf, $pRIID, $ppvObject)
    Local $i = _FakeFrameViewIndex($pSelf)
    Local $tOut = DllStructCreate("ptr", $ppvObject)
    If $i = 3 And _FakeFrameIsIID($pRIID, $g_sFakeIID_ICoreWebView2_4) Then
        DllStructSetData($tOut, 1, 0)
        Return $g_iFakeE_NOINTERFACE
    EndIf
    DllStructSetData($tOut, 1, $pSelf)
    $g_iFakeViewRefs[$i] += 1
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameViewQuery

Func _FakeFrameReleaseView($pSelf)
    Local $i = _FakeFrameViewIndex($pSelf)
    $g_iFakeViewRefs[$i] -= 1
    Return $g_iFakeViewRefs[$i]
EndFunc   ; ==> _FakeFrameReleaseView

Func _FakeFrameAddWide($pSelf, $pHandler, $pToken)
    Local $i = _FakeFrameViewIndex($pSelf)
    If $g_iFakeAddResult = $g_iFakeS_OK Then
        $g_pFakeWideHandler[$i] = $pHandler
        $g_iFakeWideAdds[$i] += 1
    EndIf
    Return $g_iFakeAddResult
EndFunc   ; ==> _FakeFrameAddWide

Func _FakeFrameAddCreated($pSelf, $pHandler, $pToken)
    Local $i = _FakeFrameViewIndex($pSelf)
    Local $iResult = $g_iFakeAddResult
    If $g_bFakeRefuseCreated Then $iResult = $g_iFakeE_FAIL
    If $iResult = $g_iFakeS_OK Then
        $g_pFakeCreatedHandler[$i] = $pHandler
        $g_iFakeCreatedAdds[$i] += 1
    EndIf
    Return $iResult
EndFunc   ; ==> _FakeFrameAddCreated

; --- the slots of the frames ---------------------------------------------------------------------------------------

Func _FakeFrameIndex($pFrame)
    For $i = 0 To $g_iFakeFrames - 1
        If $g_pFakeFrame[$i] = $pFrame Then Return $i
    Next
    Return 0
EndFunc   ; ==> _FakeFrameIndex

; The frame answers for the interfaces it knows: the first one always, Frame2 and Frame7 as made
Func _FakeFrameQuery($pSelf, $pRIID, $ppvObject)
    Local $i = _FakeFrameIndex($pSelf)
    Local $tOut = DllStructCreate("ptr", $ppvObject)
    Local $bKnown = _FakeFrameIsIID($pRIID, $g_sFakeIID_ICoreWebView2Frame)
    If BitAND($g_iFakeFrameKnows[$i], 1) And _FakeFrameIsIID($pRIID, $g_sFakeIID_ICoreWebView2Frame2) Then $bKnown = True
    If BitAND($g_iFakeFrameKnows[$i], 2) And _FakeFrameIsIID($pRIID, $g_sFakeIID_ICoreWebView2Frame7) Then $bKnown = True
    If Not $bKnown Then
        DllStructSetData($tOut, 1, 0)
        Return $g_iFakeE_NOINTERFACE
    EndIf
    DllStructSetData($tOut, 1, $pSelf)
    $g_iFakeFrameRefs[$i] += 1
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameQuery

Func _FakeFrameReleaseFrame($pSelf)
    Local $i = _FakeFrameIndex($pSelf)
    $g_iFakeFrameRefs[$i] -= 1
    Return $g_iFakeFrameRefs[$i]
EndFunc   ; ==> _FakeFrameReleaseFrame

; The name the way the runtime hands it out: memory the UDF frees
Func _FakeFrameGetName($pSelf, $pOut)
    Local $i = _FakeFrameIndex($pSelf)
    $g_iFakeNameReads += 1
    Local $tOut = DllStructCreate("ptr", $pOut)
    If $g_bFakeFrameNameless[$i] Then
        DllStructSetData($tOut, 1, 0)
        Return $g_iFakeS_OK
    EndIf
    DllStructSetData($tOut, 1, _FakeComWideString($g_sFakeFrameName[$i]))
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameGetName

Func _FakeFrameAddNavigation($pSelf, $pHandler, $pToken)
    Local $i = _FakeFrameIndex($pSelf)
    If $g_iFakeFrameAddResult = $g_iFakeS_OK Then
        $g_pFakeFrameHandler = $pHandler
        $g_bFakeFrameOwnEvent[$i] = True
    EndIf
    Return $g_iFakeFrameAddResult
EndFunc   ; ==> _FakeFrameAddNavigation

Func _FakeFrameAddChild($pSelf, $pHandler, $pToken)
    If $g_iFakeFrameAddResult = $g_iFakeS_OK Then $g_iFakeFrameChildEvents += 1
    Return $g_iFakeFrameAddResult
EndFunc   ; ==> _FakeFrameAddChild

; --- the slots of the arguments ------------------------------------------------------------------------------------

Func _FakeFrameGetUri($pSelf, $pOut)
    DllStructSetData(DllStructCreate("ptr", $pOut), 1, _FakeComWideString($g_sFakeUri))
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameGetUri

Func _FakeFrameGetUserInitiated($pSelf, $pOut)
    DllStructSetData(DllStructCreate("int", $pOut), 1, $g_bFakeUserInitiated ? 1 : 0)
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameGetUserInitiated

Func _FakeFrameGetRedirected($pSelf, $pOut)
    DllStructSetData(DllStructCreate("int", $pOut), 1, $g_bFakeRedirected ? 1 : 0)
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameGetRedirected

; put_Cancel: what was written on which arguments, and how often
Func _FakeFramePutCancel($pSelf, $iCancel)
    If $pSelf = $g_pFakeWideArgs Then
        $g_iFakeWideCancels += 1
        $g_bFakeLastWideCancel = $iCancel <> 0
    Else
        $g_iFakeFrameCancels += 1
        $g_bFakeLastFrameCancel = $iCancel <> 0
    EndIf
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFramePutCancel

Func _FakeFrameGetNavigationId($pSelf, $pOut)
    DllStructSetData(DllStructCreate("uint64", $pOut), 1, $g_iFakeNavigationId)
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameGetNavigationId

Func _FakeFrameGetFrame($pSelf, $pOut)
    DllStructSetData(DllStructCreate("ptr", $pOut), 1, $g_pFakeBornFrame)
    Return $g_iFakeS_OK
EndFunc   ; ==> _FakeFrameGetFrame

; ===============================================================================================================================
; End of FakeFrameKit.au3
; ===============================================================================================================================
