#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"
#include "WebView2_Events.au3"
#include "WebView2_Reentrancy.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Navigation
; Description ...: A policy for ICoreWebView2NavigationStarting: deny, allow, an origin
;                  allow-list, or a callback per navigation
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A page navigates on its own: a link, a form, a script that sets location.href. The
; runtime fires NavigationStarting before the old document goes away, and this module
; turns that event into one call:
;
;     _WebView2_SetNavigationPolicy($g_aWebView2, "deny")
;
; Four policies:
;     "deny"     every navigation of the top-level document is canceled; the page stays
;     "allow"    the runtime decides (the behavior before this module existed)
;     an array   an allow-list of origins; YourFunc($sUri, $bUserInitiated, $bIsRedirected)
;     a callback decides per navigation: True lets it happen, False cancels it
;
; A list entry is an origin: "https://example.org", "https://example.org:8443". The
; scheme and the host compare without their case and the default port (80, 443) is
; left out of both sides. A path is not part of an origin and is ignored on both
; sides. An entry without "//" is a scheme rule: "data" lets every data: address
; through. A bare "http" would let every http address through - write the host.
; Addresses without an origin (about:, data:, file:) never match an origin entry;
; only a scheme rule matches them, by their scheme, and a callback sees their full
; address and decides.
;
; Like the new window policy, one policy per process, one event per instance. The
; event only arrives while messages are pumped, and a callback runs on the UI thread
; while the page waits: keep it short and do not call WebView2 functions inside it.
; A canceled navigation still completes, with a failed result: _WebView2_WaitForNavigation
; answers @error 4 for it.
;
; What is deliberately not here: the navigation of a frame (an iframe navigates its
; own rectangle and never reaches this policy - WebView2_FrameNavigation.au3 holds the
; policy for it) and GetDeferral (to decide later than this call).
; remove_NavigationStarting is not needed while the handler lives for the process
; lifetime, like every handler of the UDF.
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_SetNavigationPolicy
; ===============================================================================================================================

; One policy per process, the event per instance
Global $__g_vWV2NAV_Policy = "allow"

; The event handler object: one per process, kept alive for the process lifetime
Global $__g_hWV2_CB_NavStart_QI = 0
Global $__g_hWV2_CB_NavStart_AddRef = 0
Global $__g_hWV2_CB_NavStart_Release = 0
Global $__g_hWV2_CB_NavStart_Invoke = 0
Global $__g_tWV2_VT_NavStartHandler = 0
Global $__g_tWV2_NavStartHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetNavigationPolicy
; Description ...: Decide for every navigation the top-level document starts
; Syntax ........: _WebView2_SetNavigationPolicy($vWebView2, $vPolicy = "deny")
; Parameters ....: $vWebView2 - The WebView2 object or the instance array from _WebView2_Create
;                  $vPolicy   - "deny" | "allow", an array of origins (one per row),
;                               or the name/reference of a function that decides per
;                               navigation: YourFunc($sUri, $bUserInitiated, $bIsRedirected),
;                               returning True to let it happen or False to cancel it
; Return values .: Success - True
;                  Failure - False and sets @error:
;                  |1 - the input is invalid ($iExtended: 1 no WebView2, 2 not a policy)
;                  |2 - the event could not be registered ($iExtended: 1)
; Remarks .......: One policy per process, like _WebView2_SetNewWindowPolicy. The runtime
;                  asks for every navigation, so the policy also works on a document that
;                  already navigated. A list that should keep the start address working
;                  has to hold its origin before the first navigation is started with it.
; ===============================================================================================================================
Func _WebView2_SetNavigationPolicy($vWebView2, $vPolicy = "deny")
    Local $pWebView2 = $vWebView2
    $pWebView2 = __WV2_ArrayElement($pWebView2, 2)
    If Not IsPtr($pWebView2) Or $pWebView2 = 0 Then Return SetError(1, 1, False)

    Local $vStored = __WV2NAV_IsValidPolicy($vPolicy)
    If @error Then Return SetError(1, 2, False)

    If Not _WV2EV_Has($pWebView2, $WV2_EVENT_NAVSTART) Then
        If Not _WV2NAV_AddEvent($pWebView2) Then Return SetError(2, 1, False)
        _WV2EV_Add($pWebView2, $WV2_EVENT_NAVSTART)
    EndIf

    $__g_vWV2NAV_Policy = $vStored
    Return True
EndFunc   ; ==> _WebView2_SetNavigationPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NAV_IsValidPolicy
; Description ...: Internal: the two texts, a list of origins, or a callback the guard accepts
; Return values .: Success - the policy in the form it is stored: a lowered text, the
;                  normalized list, or the callback unchanged
;                  Failure - sets @error = 1
; Remarks .......: Unlike the new window guard, "" is no policy of its own here: a name
;                  that is refused by _WV2EV_IsCallback makes the whole call fail, there
;                  is no default to fall back to.
; ===============================================================================================================================
Func __WV2NAV_IsValidPolicy($vPolicy)
    If IsArray($vPolicy) Then
        If UBound($vPolicy, 0) <> 1 Or UBound($vPolicy) < 1 Then Return SetError(1, 0, "")
        Local $aAllowed[UBound($vPolicy)]
        Local $i, $sOrigin
        For $i = 0 To UBound($vPolicy) - 1
            $sOrigin = __WV2NAV_Origin($vPolicy[$i])
            If $sOrigin = "" Then Return SetError(1, 0, "")
            $aAllowed[$i] = $sOrigin
        Next
        Return $aAllowed
    EndIf

    If IsString($vPolicy) Then
        Switch StringLower($vPolicy)
            Case "deny", "allow"
                Return StringLower($vPolicy)
        EndSwitch
        ; "" is no policy of its own here: _WV2EV_IsCallback reads it as "no
        ; callback", but a missing policy must fail, not fall back
        If $vPolicy = "" Then Return SetError(1, 0, "")
    EndIf

    ; any other value can only be a callback: a name the identifier guard accepts
    ; or a function reference
    If _WV2EV_IsCallback($vPolicy) Then Return $vPolicy
    Return SetError(1, 0, "")
EndFunc   ; ==> __WV2NAV_IsValidPolicy

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NAV_Origin
; Description ...: Internal: the origin of an address, scheme and host lowered, the
;                  default port left out; a scheme rule for an entry without "//"
; Parameters ....: $sUri - an address or a list entry
; Return values .: The origin as it is compared, or "" when the text is no address
; Remarks .......: Only http and https get a default port, another scheme keeps the
;                  port it carries. A scheme rule is a single word: "data", "about".
; ===============================================================================================================================
Func __WV2NAV_Origin($sUri)
    If Not IsString($sUri) Or $sUri = "" Then Return ""

    ; A scheme rule: one word, no "//", no separator of an address
    If StringRegExp($sUri, "(?i)^[A-Za-z][A-Za-z0-9+.-]*\z") Then Return StringLower($sUri)

    Local $aMatch = StringRegExp($sUri, _
            "(?i)^([A-Za-z][A-Za-z0-9+.-]*)://(\[[0-9A-Fa-f:.]+\]|[^\x00-\x20/:?#]+)(?::(\d{1,5}))?(?:[/?#]|\z)", 3)
    If @error Then Return ""
    ; Flag 3 lists the groups that took part: two elements without a port, three with one
    If Not IsArray($aMatch) Or UBound($aMatch) < 2 Then Return ""

    Local $sScheme = StringLower($aMatch[0])
    Local $sHost = StringLower($aMatch[1])
    Local $sPort = ""
    If UBound($aMatch) > 2 Then $sPort = $aMatch[2]

    ; The default port is left out of the comparison on both sides
    If ($sScheme = "http" And $sPort = "80") Or ($sScheme = "https" And $sPort = "443") Then $sPort = ""
    If $sPort <> "" Then Return $sScheme & "://" & $sHost & ":" & $sPort
    Return $sScheme & "://" & $sHost
EndFunc   ; ==> __WV2NAV_Origin

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NAV_UriScheme
; Description ...: Internal: the scheme of an address without looking at the rest
; Parameters ....: $sUri - an address
; Return values .: The scheme lowered, or "" when the text starts like no address
; Remarks .......: Unlike __WV2NAV_Origin this also reads data:, about: and every other
;                  scheme-only address; it is what a scheme rule compares against.
; ===============================================================================================================================
Func __WV2NAV_UriScheme($sUri)
    If Not IsString($sUri) Or $sUri = "" Then Return ""
    Local $aMatch = StringRegExp($sUri, "(?i)^([A-Za-z][A-Za-z0-9+.-]*):", 3)
    If @error Then Return ""
    ; Flag 3 answers the capture groups only: the scheme is element 0
    If Not IsArray($aMatch) Or UBound($aMatch) < 1 Then Return ""
    Return StringLower($aMatch[0])
EndFunc   ; ==> __WV2NAV_UriScheme

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NAV_AddEvent
; Description ...: Internal: ICoreWebView2::add_NavigationStarting
; Return values .: Success - True
;                  Failure - False and sets @error = 1
; ===============================================================================================================================
Func _WV2NAV_AddEvent($pWebView2)
    Local $pHandler = _WV2NAV_CreateHandler()
    If $pHandler = 0 Then Return SetError(1, 0, False)

    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; add_NavigationStarting is at index 7
    Local $pAddEvent = DllStructGetData($tMethods, 1, 8)

    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddEvent, "ptr", $pWebView2, "ptr", $pHandler, "struct*", $tToken)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return SetError(1, 0, False)
    Return True
EndFunc   ; ==> _WV2NAV_AddEvent

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NAV_CreateHandler
; Description ...: Internal: create the ICoreWebView2NavigationStartingEventHandler
; Return values .: Success - Pointer to the handler object (kept for the process lifetime)
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func _WV2NAV_CreateHandler()
    If IsDllStruct($__g_tWV2_NavStartHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_NavStartHandler)
        If $pExisting <> 0 Then Return $pExisting
    EndIf

    $__g_hWV2_CB_NavStart_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr")
    $__g_hWV2_CB_NavStart_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_NavStart_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_NavStart_Invoke = DllCallbackRegister("__WV2NAV_Invoke", "long", "ptr;ptr;ptr")

    If @error Then Return SetError(1, 0, 0)

    $__g_tWV2_VT_NavStartHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_NavStartHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavStart_QI), 1)
    DllStructSetData($__g_tWV2_VT_NavStartHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavStart_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_NavStartHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavStart_Release), 3)
    DllStructSetData($__g_tWV2_VT_NavStartHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_NavStart_Invoke), 4)

    $__g_tWV2_NavStartHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_NavStartHandler, 1, DllStructGetPtr($__g_tWV2_VT_NavStartHandler))

    Return DllStructGetPtr($__g_tWV2_NavStartHandler)
EndFunc   ; ==> _WV2NAV_CreateHandler

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NAV_ReadArgs
; Description ...: Internal: the address and the two flags of a NavigationStarting event
; Syntax ........: _WV2NAV_ReadArgs($pArgs, ByRef $sUri, ByRef $bUserInitiated, ByRef $bIsRedirected)
; Parameters ....: $pArgs - the ICoreWebView2NavigationStartingEventArgs of the event
; Remarks .......: The event of the top-level document and the event of a frame hand
;                  over the same interface, so both read their arguments here.
; ===============================================================================================================================
Func _WV2NAV_ReadArgs($pArgs, ByRef $sUri, ByRef $bUserInitiated, ByRef $bIsRedirected)
    $sUri = ""
    $bUserInitiated = False
    $bIsRedirected = False
    If $pArgs = 0 Then Return False

    Local $tVTable = DllStructCreate("ptr", $pArgs)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[10]", $pVTable)

    ; get_Uri is at index 3
    Local $pGetUri = DllStructGetData($tMethods, 1, 4)
    ; get_IsUserInitiated is at index 4
    Local $pGetIsUserInitiated = DllStructGetData($tMethods, 1, 5)
    ; get_IsRedirected is at index 5
    Local $pGetIsRedirected = DllStructGetData($tMethods, 1, 6)

    $sUri = _WV2NAV_StringArg($pGetUri, $pArgs)

    Local $aUser = DllCallAddress("long", $pGetIsUserInitiated, "ptr", $pArgs, "int*", 0)
    If Not @error And $aUser[0] = $WV2_S_OK Then $bUserInitiated = $aUser[2] <> 0

    Local $aRedirect = DllCallAddress("long", $pGetIsRedirected, "ptr", $pArgs, "int*", 0)
    If Not @error And $aRedirect[0] = $WV2_S_OK Then $bIsRedirected = $aRedirect[2] <> 0

    Return True
EndFunc   ; ==> _WV2NAV_ReadArgs

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NAV_Cancel
; Description ...: Internal: cancel the navigation of a NavigationStarting event
; Syntax ........: _WV2NAV_Cancel($pArgs)
; Return values .: True when the runtime took the cancel, False otherwise
; ===============================================================================================================================
Func _WV2NAV_Cancel($pArgs)
    If $pArgs = 0 Then Return False

    Local $tVTable = DllStructCreate("ptr", $pArgs)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[10]", $pVTable)

    ; put_Cancel is at index 8
    Local $pPutCancel = DllStructGetData($tMethods, 1, 9)

    Local $aResult = DllCallAddress("long", $pPutCancel, "ptr", $pArgs, "bool", True)
    Return (Not @error) And $aResult[0] = $WV2_S_OK
EndFunc   ; ==> _WV2NAV_Cancel

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NAV_Invoke
; Description ...: Internal Invoke of the ICoreWebView2NavigationStartingEventHandler
; Remarks .......: Reads the address, the flags and the redirect state, lets the policy
;                  decide, then cancels what it refused. A canceled navigation still
;                  completes, with a failed result.
; ===============================================================================================================================
Func __WV2NAV_Invoke($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK

    Local $sUri, $bUserInitiated, $bIsRedirected
    _WV2NAV_ReadArgs($pArgs, $sUri, $bUserInitiated, $bIsRedirected)

    Local $bCancel = __WV2NAV_Decide($sUri, $bUserInitiated, $bIsRedirected)
    Local $iDecisionError = @error
    If $iDecisionError Then
        ; A callback that cannot be called behaves like the default policy: cancel.
        ; The line names no page content on purpose.
        $bCancel = True
        ConsoleWrite("[WebView2] The navigation callback could not be called; the navigation was canceled" & @CRLF)
    EndIf

    If $bCancel Then _WV2NAV_Cancel($pArgs)
    Return $WV2_S_OK
EndFunc   ; ==> __WV2NAV_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2NAV_StringArg
; Description ...: Internal: read a string property of the event args (COM frees the copy)
; ===============================================================================================================================
Func _WV2NAV_StringArg($pMethod, $pArgs)
    Local $aResult = DllCallAddress("long", $pMethod, "ptr", $pArgs, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then Return ""
    Local $sText = _WV2COM_PtrToWStr($aResult[2])
    _WV2COM_CoTaskMemFree($aResult[2])
    Return $sText
EndFunc   ; ==> _WV2NAV_StringArg

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NAV_Decide
; Description ...: Internal: what the policy of this process makes of one navigation
; Parameters ....: $sUri           - the address the page navigates to
;                  $bUserInitiated - whether a user gesture started it
;                  $bIsRedirected  - whether this start continues a redirect chain
; Return values .: True to cancel the navigation, False to let it happen;
;                  sets @error = 1 when the callback policy could not be called (cancels)
; Remarks .......: Pure: no WebView2 call - that is what lets the self-test run without
;                  a browser and without side effects.
; ===============================================================================================================================
Func __WV2NAV_Decide($sUri, $bUserInitiated, $bIsRedirected)
    ; The error of the decision has to be carried out by hand: a plain Return of a call
    ; resets @error
    Local $bCancel = __WV2NAV_DecideFor($__g_vWV2NAV_Policy, $sUri, $bUserInitiated, $bIsRedirected)
    Local $iError = @error, $iExtended = @extended
    Return SetError($iError, $iExtended, $bCancel)
EndFunc   ; ==> __WV2NAV_Decide

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2NAV_DecideFor
; Description ...: Internal: what one policy makes of one navigation
; Parameters ....: $vPolicy       - the policy in the form __WV2NAV_IsValidPolicy stored it
;                  $sUri           - the address the page navigates to
;                  $bUserInitiated - whether a user gesture started it
;                  $bIsRedirected  - whether this start continues a redirect chain
; Return values .: True to cancel the navigation, False to let it happen;
;                  sets @error = 1 when the callback policy could not be called (cancels)
; Remarks .......: The policy of the top-level document and the policy of a frame are
;                  two values with the same rules; both decide here.
; ===============================================================================================================================
Func __WV2NAV_DecideFor($vPolicy, $sUri, $bUserInitiated, $bIsRedirected)
    If IsString($vPolicy) Then
        Switch StringLower($vPolicy)
            Case "deny"
                Return True
            Case "allow"
                Return False
        EndSwitch
    EndIf

    If IsArray($vPolicy) Then
        Local $sOrigin = __WV2NAV_Origin($sUri)
        ; A scheme rule ("data") matches every address of its scheme, by the scheme
        ; alone; an origin entry compares the origin of the address
        Local $sScheme = __WV2NAV_UriScheme($sUri)
        Local $i
        For $i = 0 To UBound($vPolicy) - 1
            If StringInStr($vPolicy[$i], "://") Then
                If $sOrigin <> "" And $vPolicy[$i] = $sOrigin Then Return False
            ElseIf $sScheme <> "" And $vPolicy[$i] = $sScheme Then
                Return False
            EndIf
        Next
        Return True
    EndIf

    ; anything else is a callback: a name or a reference decides per navigation.
    ; A name that cannot be called sets @error - that cancel is the defensive answer.
    Local $vAnswer = _WV2RE_Call($vPolicy, 3, $sUri, $bUserInitiated, $bIsRedirected)
    If @error Then Return SetError(1, 1, True)
    ; Only an explicit True lets the navigation happen
    Return Not (IsBool($vAnswer) And $vAnswer)
EndFunc   ; ==> __WV2NAV_DecideFor

; ===============================================================================================================================
; End of WebView2_Navigation.au3
; ===============================================================================================================================
