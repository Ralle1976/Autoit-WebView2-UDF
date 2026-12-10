#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Navigation.au3"
#include "WebView2_Frames.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_FrameNavigation
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: A policy for the navigation of an iframe - not of the top-level document
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A page embeds a frame, and the frame navigates on its own: a link inside it, a form,
; a script that sets the location of the frame. The policy of the top-level document
; (_WebView2_SetNavigationPolicy) never sees it - a frame is its own rectangle.
;
;     _WebView2_SetFrameNavigationPolicy($g_aWebView2, "deny")
;
; The same four policies as for the top-level document:
;     "deny"     every navigation of a frame is canceled; the frame stays as it is
;     "allow"    the runtime decides (the behavior before this module existed)
;     an array   an allow-list of origins; the rules of WebView2_Navigation apply
;     a callback decides per navigation: True lets it happen, False cancels it
;
; Nothing changes for a script that does not call the function: the events are
; registered by the first call, once per instance, and the policy is one per process
; like the other policies of the UDF.
;
; The callback sees the address, the user flag and the redirect flag - and as the
; fourth argument the name of the frame:
;
;     Func _OnFrameNavigation($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
;
; A callback with three parameters stays valid: it is called with three and decides
; too, and the instance gets one console line that says so. The name is page
; content. The callback decides by it, but it is stored nowhere and written nowhere,
; and two frames may carry the same name.
;
; Call the function before the first navigation. Every frame created after the call
; gets an event of its own, and that decides alone. A frame that existed before the
; call - or lives on a runtime from before ICoreWebView2Frame2 (SDK 1.0.1108.44) - is
; decided by the wide event of the instance: that one knows no name, so a callback
; policy cancels the frame and the instance gets one console line. A reload makes the
; callback decide.
;
; The address of a frame that is created and left empty is about:blank. A "deny"
; policy cancels that navigation as well, so a page that builds its frames with
; scripts needs the scheme rule "about" or an "allow" policy.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_SetFrameNavigationPolicy
; ===============================================================================================================================

; One policy per process, the events per instance
Global $__g_vWV2FNAV_Policy = "allow"

; Three handler objects for the whole process, kept alive for the process lifetime
Global Const $WV2FNAV_HANDLER_WIDE = 0       ; FrameNavigationStarting of the instance
Global Const $WV2FNAV_HANDLER_CREATED = 1    ; FrameCreated, on the instance and on every frame
Global Const $WV2FNAV_HANDLER_FRAME = 2      ; NavigationStarting of the single frame
Global Const $__g_aWV2FNAV_Invoke = ["__WV2FNAV_Invoke", "__WV2FNAV_FrameCreated", "__WV2FNAV_FrameNavigate"]
Global $__g_aWV2FNAV_Handle[3][4]            ; QueryInterface, AddRef, Release, Invoke
Global $__g_aWV2FNAV_VTable[3]
Global $__g_aWV2FNAV_Object[3]

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetFrameNavigationPolicy
; Description ...: Decide for every navigation a frame of the document starts
; Syntax ........: _WebView2_SetFrameNavigationPolicy($vWebView2, $vPolicy = "deny")
; Parameters ....: $vWebView2 - The WebView2 object or the instance array from _WebView2_Create
;                  $vPolicy   - "deny" | "allow", an array of origins (one per row),
;                               or the name/reference of a function that decides per
;                               navigation: YourFunc($sUri, $bUserInitiated, $bIsRedirected, $sFrameName),
;                               returning True to let it happen or False to cancel it.
;                               A function with three parameters stays valid (without the name)
; Return values .: Success - True
;                  Failure - False and sets @error:
;                  |1 - the input is invalid ($iExtended: 1 no WebView2, 2 not a policy)
;                  |2 - the events could not be registered ($iExtended: 1 the runtime refused one,
;                  |    2 the runtime has no ICoreWebView2_4, from 1.0.902.49 on - nothing is registered)
; Remarks .......: One policy per process, like _WebView2_SetNavigationPolicy, and the
;                  events once per instance: a second call registers nothing again. A
;                  script that never calls the function keeps the behavior of the
;                  runtime. The policy of the top-level document and this policy are
;                  two values: a frame does not reach the first, the top-level document
;                  does not reach the second.
;                  Call it before the first navigation: a frame created before the
;                  call is decided without the name (see the header of this file).
; ===============================================================================================================================
Func _WebView2_SetFrameNavigationPolicy($vWebView2, $vPolicy = "deny")
    Local $pWebView2 = $vWebView2
    $pWebView2 = __WV2_ArrayElement($vWebView2, 2)
    If Not IsPtr($pWebView2) Or $pWebView2 = 0 Then Return SetError(1, 1, False)

    Local $vStored = __WV2NAV_IsValidPolicy($vPolicy)
    If @error Then Return SetError(1, 2, False)

    Local $pWide = __WV2FNAV_Handler($WV2FNAV_HANDLER_WIDE)
    Local $pCreated = __WV2FNAV_Handler($WV2FNAV_HANDLER_CREATED)
    Local $pFrame = __WV2FNAV_Handler($WV2FNAV_HANDLER_FRAME)
    If $pWide = 0 Or $pCreated = 0 Or $pFrame = 0 Then Return SetError(2, 1, False)

    If Not _WV2FR_Register($pWebView2, $pWide, $pCreated, $pFrame) Then Return SetError(2, @extended, False)

    $__g_vWV2FNAV_Policy = $vStored
    Return True
EndFunc   ; ==> _WebView2_SetFrameNavigationPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_Handler
; Description ...: Internal: one of the three handler objects, made on the first call
; Return values .: Success - Pointer to the handler object (kept for the process lifetime)
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func __WV2FNAV_Handler($iHandler)
    If IsDllStruct($__g_aWV2FNAV_Object[$iHandler]) Then Return DllStructGetPtr($__g_aWV2FNAV_Object[$iHandler])

    $__g_aWV2FNAV_Handle[$iHandler][0] = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr")
    $__g_aWV2FNAV_Handle[$iHandler][1] = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_aWV2FNAV_Handle[$iHandler][2] = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_aWV2FNAV_Handle[$iHandler][3] = DllCallbackRegister($__g_aWV2FNAV_Invoke[$iHandler], "long", "ptr;ptr;ptr")
    If $__g_aWV2FNAV_Handle[$iHandler][0] = 0 Or $__g_aWV2FNAV_Handle[$iHandler][1] = 0 Or _
        $__g_aWV2FNAV_Handle[$iHandler][2] = 0 Or $__g_aWV2FNAV_Handle[$iHandler][3] = 0 Then Return SetError(1, 0, 0)

    $__g_aWV2FNAV_VTable[$iHandler] = DllStructCreate("ptr[4]")
    DllStructSetData($__g_aWV2FNAV_VTable[$iHandler], 1, DllCallbackGetPtr($__g_aWV2FNAV_Handle[$iHandler][0]), 1)
    DllStructSetData($__g_aWV2FNAV_VTable[$iHandler], 1, DllCallbackGetPtr($__g_aWV2FNAV_Handle[$iHandler][1]), 2)
    DllStructSetData($__g_aWV2FNAV_VTable[$iHandler], 1, DllCallbackGetPtr($__g_aWV2FNAV_Handle[$iHandler][2]), 3)
    DllStructSetData($__g_aWV2FNAV_VTable[$iHandler], 1, DllCallbackGetPtr($__g_aWV2FNAV_Handle[$iHandler][3]), 4)

    $__g_aWV2FNAV_Object[$iHandler] = DllStructCreate("ptr")
    DllStructSetData($__g_aWV2FNAV_Object[$iHandler], 1, DllStructGetPtr($__g_aWV2FNAV_VTable[$iHandler]))
    Return DllStructGetPtr($__g_aWV2FNAV_Object[$iHandler])
EndFunc   ; ==> __WV2FNAV_Handler

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_Invoke
; Description ...: Internal Invoke of the wide event: FrameNavigationStarting of the instance
; Remarks .......: The event hands over the instance and not the frame, so it never calls
;                  the callback and reads no name. A fixed policy decides here; under a
;                  callback policy it cancels, and a frame with an event of its own
;                  lets the navigation happen there. The mark tells the wide event
;                  whether a frame handler reported the navigation (WebView2_Frames.au3).
; ===============================================================================================================================
Func __WV2FNAV_Invoke($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK

    Local $sUri, $bUserInitiated, $bIsRedirected
    _WV2NAV_ReadArgs($pArgs, $sUri, $bUserInitiated, $bIsRedirected)

    Local $bCallback = __WV2FNAV_IsCallback($__g_vWV2FNAV_Policy)
    Local $bCancel = True
    If Not $bCallback Then $bCancel = __WV2NAV_DecideFor($__g_vWV2FNAV_Policy, $sUri, $bUserInitiated, $bIsRedirected)
    If $bCancel Then _WV2NAV_Cancel($pArgs)
    If $bCallback Then _WV2FR_Remember($pSender, _WV2FR_NavigationId($pArgs))
    Return $WV2_S_OK
EndFunc   ; ==> __WV2FNAV_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_FrameCreated
; Description ...: Internal Invoke of FrameCreated, on the instance and on every frame
; Remarks .......: Gives the new frame an event of its own, and the registration for
;                  the frames nested in it. The reference to the frame goes back at once.
; ===============================================================================================================================
Func __WV2FNAV_FrameCreated($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK
    Local $pFrame = _WV2FR_CreatedFrame($pArgs)
    If $pFrame = 0 Then Return $WV2_S_OK

    ; The sender is the instance when a frame of the document is born, a frame for a nested one
    If _WV2FR_GiveOwnEvent($pFrame) Then _WV2FR_Set($pSender, $WV2FR_COL_OWN_EVENT, True)
    _WV2FR_GiveChildEvent($pFrame)
    _WV2FR_Release($pFrame)
    Return $WV2_S_OK
EndFunc   ; ==> __WV2FNAV_FrameCreated

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_FrameNavigate
; Description ...: Internal Invoke of NavigationStarting of a single frame
; Remarks .......: The sender is the frame: its name is read now and goes to the
;                  callback alone. The frame decides alone, so its decision is always
;                  written, the allow as well: the documentation of the runtime says
;                  that both events share one arguments object and that the handler
;                  which changes Cancel last decides (add_NavigationStarting of
;                  ICoreWebView2Frame2).
; ===============================================================================================================================
Func __WV2FNAV_FrameNavigate($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK

    Local $sName = _WV2FR_Name($pSender)
    Local $sUri, $bUserInitiated, $bIsRedirected
    _WV2NAV_ReadArgs($pArgs, $sUri, $bUserInitiated, $bIsRedirected)

    ; Before the callback: one that lets messages pass must not meet the mark standing
    Local $aOwners[1]
    Local $iOwners = _WV2FR_TakeMark(_WV2FR_NavigationId($pArgs), $aOwners)
    If $iOwners > 0 Then $__g_iWV2FR_WideFirst += 1
    If $iOwners > 0 Or __WV2FNAV_IsCallback($__g_vWV2FNAV_Policy) Then $__g_iWV2FR_Asked += 1

    Local $bCancel = __WV2FNAV_Decide($sUri, $bUserInitiated, $bIsRedirected, $sName)
    Local $iDecisionError = @error, $bThree = (@extended = 1)

    _WV2FR_PutCancel($pArgs, $bCancel)
    If $iDecisionError Then
        ; A callback that cannot be called behaves like the default policy: cancel.
        ; The line names no page content on purpose.
        ConsoleWrite("[WebView2] The frame navigation callback could not be called; the navigation was canceled" & @CRLF)
    ElseIf $bThree Then
        ; One line per instance; the instance is the one whose mark the navigation carried
        For $i = 0 To $iOwners - 1
            _WV2FR_Tell($aOwners[$i], $WV2FR_COL_TOLD, $WV2FR_LINE_THREE)
        Next
    EndIf
    Return $WV2_S_OK
EndFunc   ; ==> __WV2FNAV_FrameNavigate

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_IsCallback
; Description ...: Internal: whether the frame policy is a callback (and not a fixed one)
; ===============================================================================================================================
Func __WV2FNAV_IsCallback($vPolicy)
    If IsArray($vPolicy) Then Return False
    If Not IsString($vPolicy) Then Return True
    Return $vPolicy <> "deny" And $vPolicy <> "allow"
EndFunc   ; ==> __WV2FNAV_IsCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_Decide
; Description ...: Internal: what the frame policy makes of one navigation
; Parameters ....: $sUri           - the address the frame navigates to
;                  $bUserInitiated - whether a user gesture started it
;                  $bIsRedirected  - whether this start continues a redirect chain
;                  $sFrameName     - the name of the frame, "" for a frame without one
; Return values .: True to cancel the navigation, False to let it happen;
;                  sets @error = 1 when the callback policy could not be called (cancels),
;                  @extended = 1 when the callback was called without the name (three parameters)
; Remarks .......: Pure, like __WV2NAV_Decide: the rules are the ones of the top-level
;                  policy, the value is the one of this module.
; ===============================================================================================================================
Func __WV2FNAV_Decide($sUri, $bUserInitiated, $bIsRedirected, $sFrameName = "")
    Local $vPolicy = $__g_vWV2FNAV_Policy
    Local $bCancel
    If __WV2FNAV_IsCallback($vPolicy) Then
        $bCancel = __WV2FNAV_CallFrame($vPolicy, $sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    Else
        $bCancel = __WV2NAV_DecideFor($vPolicy, $sUri, $bUserInitiated, $bIsRedirected)
    EndIf
    ; The error of the decision has to be carried out by hand: a plain Return of a call
    ; resets @error
    Local $iError = @error, $iExtended = @extended
    Return SetError($iError, $iExtended, $bCancel)
EndFunc   ; ==> __WV2FNAV_Decide

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_CallFrame
; Description ...: Internal: call the frame callback - with the name, or without when it has three parameters
; Return values .: True to cancel the navigation, False to let it happen;
;                  sets @error = 1 when the callback could not be called (cancels),
;                  @extended = 1 when it ran with three arguments
; Remarks .......: Call() answers a signature that does not fit with 0xDEAD/0xBEEF and
;                  runs nothing, so the second call has no side effect. The callback of
;                  the top-level document keeps three arguments (WebView2_Navigation.au3).
; ===============================================================================================================================
Func __WV2FNAV_CallFrame($vCallback, $sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    Local $vAnswer = Call($vCallback, $sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    If @error = 0xDEAD And @extended = 0xBEEF Then
        ; A callback from before the fourth parameter existed
        $vAnswer = Call($vCallback, $sUri, $bUserInitiated, $bIsRedirected)
        If @error Then Return SetError(1, 1, True)
        Return SetError(0, 1, Not (IsBool($vAnswer) And $vAnswer))
    EndIf
    If @error Then Return SetError(1, 1, True)
    Return SetError(0, 0, Not (IsBool($vAnswer) And $vAnswer))
EndFunc   ; ==> __WV2FNAV_CallFrame

; ===============================================================================================================================
; End of WebView2_FrameNavigation.au3
; ===============================================================================================================================
