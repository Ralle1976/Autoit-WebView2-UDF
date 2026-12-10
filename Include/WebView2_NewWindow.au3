#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Events.au3"
#include "WebView2_Reentrancy.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_NewWindow
; Description ...: A policy for ICoreWebView2NewWindowRequested: block, let the runtime decide,
;                  send the address to the system browser or ask a callback per request
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A page asks for a new window with window.open() or a link with target="_blank". The
; runtime then fires NewWindowRequested before any window exists, and until the event
; is marked handled it opens the window wherever it decides - outside your GUI, outside
; your control. This module turns that event into one call:
;
;     _WebView2_SetNewWindowPolicy($g_aWebView2, "deny")
;
; Four policies:
;     "deny"     the window is never created; window.open() returns null to the page
;     "allow"    the runtime decides (the behavior before this module existed)
;     "browser"  a web address (http or https) opens in the system browser instead
;     a callback YourFunc($sUri, $bUserInitiated) decides per request:
;                True lets the window open, False blocks it
;
; Like the dialog policy, one policy per process, one event per instance. The event
; only arrives while messages are pumped, and a callback runs on the UI thread while
; the page waits: keep it short and do not call WebView2 functions inside it.
;
; What is deliberately not here: put_NewWindow (to host the window yourself in your
; own GUI) and GetDeferral (to decide later than this call). A callback that needs
; those has no place in this synchronous API. remove_NewWindowRequested is not needed
; while the handler lives for the process lifetime, like every handler of the UDF.
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_SetNewWindowPolicy
; ===============================================================================================================================

; One policy per process, the event per instance
Global $__g_vWV2NW_Policy = "allow"

; The event handler object: one per process, kept alive for the process lifetime
Global $__g_hWV2_CB_NewWindow_QI = 0
Global $__g_hWV2_CB_NewWindow_AddRef = 0
Global $__g_hWV2_CB_NewWindow_Release = 0
Global $__g_hWV2_CB_NewWindow_Invoke = 0
Global $__g_tWV2_VT_NewWindowHandler = 0
Global $__g_tWV2_NewWindowHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetNewWindowPolicy
; Description ...: Decide for every request of a page to open a new window
; Syntax ........: _WebView2_SetNewWindowPolicy($vWebView2, $vPolicy = "deny")
; Parameters ....: $vWebView2 - The WebView2 object or the instance array from _WebView2_Create
;                  $vPolicy   - "deny" | "allow" | "browser", or the name/reference of a function
;                               that decides per request: YourFunc($sUri, $bUserInitiated),
;                               returning True to let the window open or False to block it
; Return values .: Success - True
;                  Failure - False and sets @error:
;                  |1 - the input is invalid ($iExtended: 1 no WebView2, 2 not a policy)
;                  |2 - the event could not be registered ($iExtended: 1)
; Remarks .......: Like _WebView2_SetScriptDialogCallback, one policy per process; the call
;                  is best placed before the first navigation, but unlike the dialog policy
;                  it also works on a document that already navigated - the runtime asks for
;                  every new window, it does not cache this setting.
; ===============================================================================================================================
Func _WebView2_SetNewWindowPolicy($vWebView2, $vPolicy = "deny")
    Local $pWebView2 = $vWebView2
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If Not IsPtr($pWebView2) Or $pWebView2 = 0 Then Return SetError(1, 1, False)

    If Not __WV2NW_IsValidPolicy($vPolicy) Then Return SetError(1, 2, False)

    If Not _WV2EV_Has($pWebView2, $WV2_EVENT_NEWWINDOW) Then
        If Not _WV2NW_AddEvent($pWebView2) Then Return SetError(2, 1, False)
        _WV2EV_Add($pWebView2, $WV2_EVENT_NEWWINDOW)
    EndIf

    $__g_vWV2NW_Policy = IsString($vPolicy) ? StringLower($vPolicy) : $vPolicy
    Return True
EndFunc   ; ==> _WebView2_SetNewWindowPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NW_IsValidPolicy
; Description ...: Internal: the three texts, or a function the identifier guard accepts
; Remarks .......: Unlike the dialog guard, "" is no policy of its own here: a name that is
;                  refused by _WV2EV_IsCallback makes the whole call fail, there is no
;                  default to fall back to.
; ===============================================================================================================================
Func __WV2NW_IsValidPolicy($vPolicy)
    If IsString($vPolicy) Then
        Switch StringLower($vPolicy)
            Case "deny", "allow", "browser"
                Return True
        EndSwitch
        ; "" is no policy of its own here: _WV2EV_IsCallback reads it as "no
        ; callback" for the dialog guard, but a missing policy must fail, not
        ; fall back
        If $vPolicy = "" Then Return False
    EndIf
    ; any other value can only be a callback: a name the identifier guard accepts
    ; or a function reference
    Return _WV2EV_IsCallback($vPolicy)
EndFunc   ; ==> __WV2NW_IsValidPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NW_AddEvent
; Description ...: Internal: ICoreWebView2::add_NewWindowRequested
; Return values .: Success - True
;                  Failure - False and sets @error = 1
; ===============================================================================================================================
Func _WV2NW_AddEvent($pWebView2)
    Local $pHandler = _WV2NW_CreateHandler()
    If $pHandler = 0 Then Return SetError(1, 0, False)

    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; add_NewWindowRequested is at index 44
    Local $pAddEvent = DllStructGetData($tMethods, 1, 45)

    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddEvent, "ptr", $pWebView2, "ptr", $pHandler, "struct*", $tToken)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return SetError(1, 0, False)
    Return True
EndFunc   ; ==> _WV2NW_AddEvent

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NW_CreateHandler
; Description ...: Internal: create the ICoreWebView2NewWindowRequestedEventHandler
; Return values .: Success - Pointer to the handler object (kept for the process lifetime)
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func _WV2NW_CreateHandler()
    If IsDllStruct($__g_tWV2_NewWindowHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_NewWindowHandler)
        If $pExisting <> 0 Then Return $pExisting
    EndIf

    $__g_hWV2_CB_NewWindow_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr")
    $__g_hWV2_CB_NewWindow_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_NewWindow_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_NewWindow_Invoke = DllCallbackRegister("__WV2NW_Invoke", "long", "ptr;ptr;ptr")

    If @error Then Return SetError(1, 0, 0)

    $__g_tWV2_VT_NewWindowHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_NewWindowHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NewWindow_QI), 1)
    DllStructSetData($__g_tWV2_VT_NewWindowHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NewWindow_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_NewWindowHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NewWindow_Release), 3)
    DllStructSetData($__g_tWV2_VT_NewWindowHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NewWindow_Invoke), 4)

    $__g_tWV2_NewWindowHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_NewWindowHandler, 1, DllStructGetPtr($__g_tWV2_VT_NewWindowHandler))

    Return DllStructGetPtr($__g_tWV2_NewWindowHandler)
EndFunc   ; ==> _WV2NW_CreateHandler

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NW_Invoke
; Description ...: Internal Invoke of the ICoreWebView2NewWindowRequestedEventHandler
; Remarks .......: Reads the address and whether the page itself asked, lets the policy
;                  decide, then marks the event handled. Blocking means: not calling
;                  put_NewWindow; the page sees null from window.open().
; ===============================================================================================================================
Func __WV2NW_Invoke($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK

    Local $tVTable = DllStructCreate("ptr", $pArgs)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[11]", $pVTable)

    ; get_Uri is at index 3
    Local $pGetUri = DllStructGetData($tMethods, 1, 4)
    ; get_IsUserInitiated is at index 8
    Local $pGetIsUserInitiated = DllStructGetData($tMethods, 1, 9)
    ; put_Handled is at index 6
    Local $pPutHandled = DllStructGetData($tMethods, 1, 7)

    Local $sUri = _WV2NW_StringArg($pGetUri, $pArgs)

    Local $bUserInitiated = False
    Local $aUser = DllCallAddress("long", $pGetIsUserInitiated, "ptr", $pArgs, "int*", 0)
    If Not @error And $aUser[0] = $WV2_S_OK Then $bUserInitiated = $aUser[2] <> 0

    Local $bOpenBrowser = False
    Local $bBlock = __WV2NW_Decide($sUri, $bUserInitiated, $bOpenBrowser)
    Local $iDecisionError = @error
    If $iDecisionError Then
        ; A callback that cannot be called behaves like the default policy: block.
        ; The line names no page content on purpose.
        $bBlock = True
        ConsoleWrite("[WebView2] The new window callback could not be called; the window was blocked" & @CRLF)
    EndIf

    If $bBlock Then
        If $bOpenBrowser Then __WV2NW_OpenInBrowser($sUri)
        DllCallAddress("long", $pPutHandled, "ptr", $pArgs, "bool", True)
    EndIf
    Return $WV2_S_OK
EndFunc   ; ==> __WV2NW_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NW_StringArg
; Description ...: Internal: read a string property of the event args (COM frees the copy)
; ===============================================================================================================================
Func _WV2NW_StringArg($pMethod, $pArgs)
    Local $aResult = DllCallAddress("long", $pMethod, "ptr", $pArgs, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then Return ""
    Local $sText = _WV2COM_PtrToWStr($aResult[2])
    _WV2COM_CoTaskMemFree($aResult[2])
    Return $sText
EndFunc   ; ==> _WV2NW_StringArg

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NW_Decide
; Description ...: Internal: what the policy makes of one request
; Parameters ....: $sUri           - the address the page asked for
;                  $bUserInitiated - whether the user clicked (not a script timer)
;                  $bOpenBrowser   - [out] True when the system browser should open the address
; Return values .: True to block the window, False to let the runtime open it;
;                  sets @error = 1 when the callback policy could not be called (blocks)
; Remarks .......: Pure: no WebView2 call, no ShellExecute - the Invoke does those. That is
;                  what lets the self-test run without a browser and without side effects.
; ===============================================================================================================================
Func __WV2NW_Decide($sUri, $bUserInitiated, ByRef $bOpenBrowser)
    $bOpenBrowser = False
    Local $vPolicy = $__g_vWV2NW_Policy

    If IsString($vPolicy) Then
        Switch StringLower($vPolicy)
            Case "deny"
                Return True
            Case "allow"
                Return False
            Case "browser"
                If __WV2NW_IsWebUri($sUri) Then $bOpenBrowser = True
                Return True
        EndSwitch
    EndIf

    ; anything else is a callback: a name or a reference decides per request.
    ; A name that cannot be called sets @error - that block is the defensive answer.
    Local $vAnswer = _WV2RE_Call($vPolicy, 2, $sUri, $bUserInitiated)
    If @error Then Return SetError(1, 1, True)
    ; Only an explicit True lets the window open
    Return Not (IsBool($vAnswer) And $vAnswer)
EndFunc   ; ==> __WV2NW_Decide

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NW_IsWebUri
; Description ...: Internal: an address the system browser may receive
; Remarks .......: http and https only, no whitespace, quotes or control characters - a
;                  page controls this text, and ShellExecute would follow it anywhere.
; ===============================================================================================================================
Func __WV2NW_IsWebUri($sUri)
    Return StringRegExp($sUri, "(?i)^https?://[^\x00-\x20""'<>\\]{1,2048}\z") = 1
EndFunc   ; ==> __WV2NW_IsWebUri

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NW_OpenInBrowser
; Description ...: Internal: hand the address to the system browser
; Remarks .......: Only called for an address __WV2NW_IsWebUri accepted.
; ===============================================================================================================================
Func __WV2NW_OpenInBrowser($sUri)
    ShellExecute($sUri)
    If @error Then ConsoleWrite("[WebView2] The system browser did not open the window address" & @CRLF)
EndFunc   ; ==> __WV2NW_OpenInBrowser

; ===============================================================================================================================
; End of WebView2_NewWindow.au3
; ===============================================================================================================================
