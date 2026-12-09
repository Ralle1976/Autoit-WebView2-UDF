#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Events.au3"
#include "WebView2_Navigation.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_FrameNavigation
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: A policy for ICoreWebView2::add_FrameNavigationStarting - the
;                  navigation of an iframe, not of the top-level document
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A page embeds a frame, and the frame navigates on its own: a link inside it, a form,
; a script that sets the location of the frame. The runtime fires
; FrameNavigationStarting for it, and the policy of the top-level document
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
; Nothing changes for a script that does not call the function: the event is
; registered by the first call, one per instance, and the policy is one per process
; like the other policies of the UDF. A frame that a page creates later is covered
; as well - the runtime asks for every frame of the document.
;
; The address of a frame that is created and left empty is about:blank. A "deny"
; policy cancels that navigation as well, so a page that builds its frames with
; scripts needs the scheme rule "about" or an "allow" policy.
;
; The callback sees the address, the user flag and the redirect flag, the same three
; values as the policy of the top-level document. The name of the frame is not part
; of the event: ICoreWebView2::add_FrameNavigationStarting hands over the WebView2 as
; the sender, not the frame.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_SetFrameNavigationPolicy
; ===============================================================================================================================

; One policy per process, the event per instance
Global $__g_vWV2FNAV_Policy = "allow"

; The event handler object: one per process, kept alive for the process lifetime
Global $__g_hWV2_CB_FrameNav_QI = 0
Global $__g_hWV2_CB_FrameNav_AddRef = 0
Global $__g_hWV2_CB_FrameNav_Release = 0
Global $__g_hWV2_CB_FrameNav_Invoke = 0
Global $__g_tWV2_VT_FrameNavHandler = 0
Global $__g_tWV2_FrameNavHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetFrameNavigationPolicy
; Description ...: Decide for every navigation a frame of the document starts
; Syntax ........: _WebView2_SetFrameNavigationPolicy($vWebView2, $vPolicy = "deny")
; Parameters ....: $vWebView2 - The WebView2 object or the instance array from _WebView2_Create
;                  $vPolicy   - "deny" | "allow", an array of origins (one per row),
;                               or the name/reference of a function that decides per
;                               navigation: YourFunc($sUri, $bUserInitiated, $bIsRedirected),
;                               returning True to let it happen or False to cancel it
; Return values .: Success - True
;                  Failure - False and sets @error:
;                  |1 - the input is invalid ($iExtended: 1 no WebView2, 2 not a policy)
;                  |2 - the event could not be registered ($iExtended: 1)
; Remarks .......: One policy per process, like _WebView2_SetNavigationPolicy, and one
;                  event per instance. The event is registered by the first call, so a
;                  script that never calls the function keeps the behavior of the
;                  runtime. The policy of the top-level document and this policy are
;                  two values: a frame does not reach the first, the top-level document
;                  does not reach the second.
; ===============================================================================================================================
Func _WebView2_SetFrameNavigationPolicy($vWebView2, $vPolicy = "deny")
    Local $pWebView2 = $vWebView2
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If Not IsPtr($pWebView2) Or $pWebView2 = 0 Then Return SetError(1, 1, False)

    Local $vStored = __WV2NAV_IsValidPolicy($vPolicy)
    If @error Then Return SetError(1, 2, False)

    If Not _WV2EV_Has($pWebView2, $WV2_EVENT_FRAMENAVSTART) Then
        If Not _WV2FNAV_AddEvent($pWebView2) Then Return SetError(2, 1, False)
        _WV2EV_Add($pWebView2, $WV2_EVENT_FRAMENAVSTART)
    EndIf

    $__g_vWV2FNAV_Policy = $vStored
    Return True
EndFunc   ; ==> _WebView2_SetFrameNavigationPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FNAV_AddEvent
; Description ...: Internal: ICoreWebView2::add_FrameNavigationStarting
; Return values .: Success - True
;                  Failure - False and sets @error = 1
; Remarks .......: The runtime takes the same handler interface as for the navigation
;                  of the top-level document; only the event is another one.
; ===============================================================================================================================
Func _WV2FNAV_AddEvent($pWebView2)
    Local $pHandler = _WV2FNAV_CreateHandler()
    If $pHandler = 0 Then Return SetError(1, 0, False)

    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; add_FrameNavigationStarting is at index 17
    Local $pAddEvent = DllStructGetData($tMethods, 1, 18)

    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddEvent, "ptr", $pWebView2, "ptr", $pHandler, "struct*", $tToken)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return SetError(1, 0, False)
    Return True
EndFunc   ; ==> _WV2FNAV_AddEvent

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2FNAV_CreateHandler
; Description ...: Internal: create the handler for the frame navigation event
; Return values .: Success - Pointer to the handler object (kept for the process lifetime)
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func _WV2FNAV_CreateHandler()
    If IsDllStruct($__g_tWV2_FrameNavHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_FrameNavHandler)
        If $pExisting <> 0 Then Return $pExisting
    EndIf

    $__g_hWV2_CB_FrameNav_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr")
    $__g_hWV2_CB_FrameNav_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_FrameNav_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_FrameNav_Invoke = DllCallbackRegister("__WV2FNAV_Invoke", "long", "ptr;ptr;ptr")

    If @error Then Return SetError(1, 0, 0)

    $__g_tWV2_VT_FrameNavHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_FrameNavHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_FrameNav_QI), 1)
    DllStructSetData($__g_tWV2_VT_FrameNavHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_FrameNav_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_FrameNavHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_FrameNav_Release), 3)
    DllStructSetData($__g_tWV2_VT_FrameNavHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_FrameNav_Invoke), 4)

    $__g_tWV2_FrameNavHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_FrameNavHandler, 1, DllStructGetPtr($__g_tWV2_VT_FrameNavHandler))

    Return DllStructGetPtr($__g_tWV2_FrameNavHandler)
EndFunc   ; ==> _WV2FNAV_CreateHandler

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_Invoke
; Description ...: Internal Invoke of the handler for a frame navigation
; Remarks .......: Reads the arguments of the event, lets the frame policy decide and
;                  cancels what it refused. A canceled frame navigation ends in the
;                  frame alone; the top-level document is not touched.
; ===============================================================================================================================
Func __WV2FNAV_Invoke($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK

    Local $sUri, $bUserInitiated, $bIsRedirected
    _WV2NAV_ReadArgs($pArgs, $sUri, $bUserInitiated, $bIsRedirected)

    Local $bCancel = __WV2FNAV_Decide($sUri, $bUserInitiated, $bIsRedirected)
    Local $iDecisionError = @error
    If $iDecisionError Then
        ; A callback that cannot be called behaves like the default policy: cancel.
        ; The line names no page content on purpose.
        $bCancel = True
        ConsoleWrite("[WebView2] The frame navigation callback could not be called; the navigation was canceled" & @CRLF)
    EndIf

    If $bCancel Then _WV2NAV_Cancel($pArgs)
    Return $WV2_S_OK
EndFunc   ; ==> __WV2FNAV_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2FNAV_Decide
; Description ...: Internal: what the frame policy makes of one navigation
; Parameters ....: $sUri           - the address the frame navigates to
;                  $bUserInitiated - whether a user gesture started it
;                  $bIsRedirected  - whether this start continues a redirect chain
; Return values .: True to cancel the navigation, False to let it happen;
;                  sets @error = 1 when the callback policy could not be called (cancels)
; Remarks .......: Pure, like __WV2NAV_Decide: the rules are the ones of the top-level
;                  policy, the value is the one of this module.
; ===============================================================================================================================
Func __WV2FNAV_Decide($sUri, $bUserInitiated, $bIsRedirected)
    ; The error of the decision has to be carried out by hand: a plain Return of a call
    ; resets @error
    Local $bCancel = __WV2NAV_DecideFor($__g_vWV2FNAV_Policy, $sUri, $bUserInitiated, $bIsRedirected)
    Local $iError = @error, $iExtended = @extended
    Return SetError($iError, $iExtended, $bCancel)
EndFunc   ; ==> __WV2FNAV_Decide

; ===============================================================================================================================
; End of WebView2_FrameNavigation.au3
; ===============================================================================================================================
