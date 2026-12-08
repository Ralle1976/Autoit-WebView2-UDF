#include-once
#include "WebView2_COM.au3"
#include "WebView2_Callbacks.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Dialog
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Answer JavaScript dialogs (alert, confirm, prompt, beforeunload)
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A page that calls alert(), confirm() or prompt() stops its own script until the dialog
; is answered. The runtime shows its own dialog by default, so in an automation nobody
; answers it and every wait runs into its timeout. _WebView2_SetScriptDialogCallback
; answers the dialogs without a human: dismiss them (the default, as Playwright and
; Puppeteer do without a handler), accept them, or decide per dialog in an AutoIt
; function.
;
; Limits, by design:
; - One policy per process; each instance gets its own event, the last policy set wins.
; - The callback runs on the UI thread while the page waits. It must not call a WebView2
;   function: a nested script would use the same shared completion handler.
; - The event only arrives while Windows messages are pumped (the page interaction
;   functions and _WebView2_WaitForNavigation do that).
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_SetScriptDialogCallback
; ===============================================================================================================================

; The policy: False dismisses, True accepts, a function name decides per dialog
Global $__g_vWV2DIALOG_Callback = False

; Instances whose ScriptDialogOpening event is registered (one event per instance)
Global $__g_aWV2DIALOG_EventOn[1]
Global $__g_iWV2DIALOG_EventCount = 0

; The event handler object: one per process, kept alive for the process lifetime
Global $__g_hWV2_CB_Dialog_QI = 0
Global $__g_hWV2_CB_Dialog_AddRef = 0
Global $__g_hWV2_CB_Dialog_Release = 0
Global $__g_hWV2_CB_Dialog_Invoke = 0
Global $__g_tWV2_VT_DialogHandler = 0
Global $__g_tWV2_DialogHandler = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetScriptDialogCallback
; Description ...: Answer JavaScript dialogs (alert, confirm, prompt, beforeunload)
; Syntax ........: _WebView2_SetScriptDialogCallback($vWebView2 [, $vCallback = False])
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $vCallback - [optional] What happens with every dialog:
;                               False (default) - dismiss it: confirm returns false,
;                                    prompt returns null, beforeunload keeps the page
;                               True            - accept it: confirm returns true, prompt
;                                    returns its default text, beforeunload lets the
;                                    navigation continue
;                               function name   - called with four texts and decides
;                                    per dialog (see Remarks)
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer,
;                                2 callback is neither True/False nor a defined function)
;                            2 - The dialog event could not be set up (@extended:
;                                1 the settings of the instance could not be changed,
;                                2 the event handler could not be registered)
; Author ........: Ralle1976
; Remarks .......: Until this function is called, the runtime keeps its own dialogs: a
;                  page that calls confirm() still waits for a human. The first call
;                  disables those dialogs for the instance (the runtime only raises
;                  ScriptDialogOpening while AreDefaultScriptDialogsEnabled is FALSE)
;                  and registers the event once. A later call only changes the policy.
;
;                  Call it after _WebView2_Create and before the first navigation. The
;                  runtime reads the setting when it creates a document: a document that
;                  already exists keeps the dialogs it was created with (measured on
;                  Runtime 158.0.4370.61). Every later document of the instance is
;                  covered. The policy itself can be changed at any time, also while a
;                  document is loaded.
;
;                  A function name is called as
;                      $vAnswer = YourFunc($sKind, $sMessage, $sUri, $sDefaultText)
;                  $sKind is "alert", "confirm", "prompt", "beforeunload" or "unknown".
;                  Return True to accept, False (or nothing) to dismiss, or a text to
;                  accept and use that text as the result of prompt. Any other return
;                  value dismisses. The message, the address and the default text are
;                  untrusted page content; never pass them to Execute, Run, ShellExecute
;                  or IniWrite without _WebView2_JsonQuote.
;
;                  The callback runs on the UI thread while the page waits for its
;                  answer. It must not call a WebView2 function: no script, no
;                  navigation, no wait. Decide and return.
;
;                  The answer goes to the page as soon as the event arrives, so a click
;                  or a script that opens a dialog returns normally, and a dialog that
;                  opens while _WebView2_WaitForElement pumps messages does not turn the
;                  wait into a timeout. Whether a page dialog appears at all is decided
;                  by the page: a sandbox without allow-modals ignores alert(). 
;
;                  One policy per process: two instances share the policy, and the last
;                  call sets it for both. Every instance keeps its own event, so a
;                  second call on the same instance does not fire the callback twice.
; ===============================================================================================================================
Func _WebView2_SetScriptDialogCallback($vWebView2, $vCallback = False)
    Local $pWebView2 = $vWebView2
    If IsArray($pWebView2) Then
        If UBound($pWebView2) < 3 Or UBound($pWebView2, 2) <> 0 Then Return SetError(1, 1, False)
        $pWebView2 = $pWebView2[2]
    EndIf
    If Not IsPtr($pWebView2) Or $pWebView2 = 0 Then Return SetError(1, 1, False)

    ; Validate before touching the instance: a refused call must change nothing
    If Not __WV2DIALOG_IsValidCallback($vCallback) Then Return SetError(1, 2, False)

    ; The runtime raises ScriptDialogOpening only while its own dialogs are disabled
    Local $pSettings = _WV2DIALOG_GetSettings($pWebView2)
    If @error Then Return SetError(2, 1, False)

    Local $tVTable = DllStructCreate("ptr", $pSettings)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[21]", $pVTable)

    ; get_AreDefaultScriptDialogsEnabled is at index 7
    Local $pGetDefault = DllStructGetData($tMethods, 1, 8)
    ; put_AreDefaultScriptDialogsEnabled is at index 8
    Local $pPutDefault = DllStructGetData($tMethods, 1, 9)

    ; Remember the old value so a failed registration leaves the instance as it was
    Local $aOld = DllCallAddress("long", $pGetDefault, "ptr", $pSettings, "int*", 0)
    If @error Or $aOld[0] <> $WV2_S_OK Then Return SetError(2, 1, False)
    Local $bOldValue = ($aOld[2] <> 0)

    Local $aPut = DllCallAddress("long", $pPutDefault, "ptr", $pSettings, "bool", False)
    If @error Or $aPut[0] <> $WV2_S_OK Then Return SetError(2, 1, False)

    If Not _WV2DIALOG_IsEventRegistered($pWebView2) Then
        If Not _WV2DIALOG_AddEvent($pWebView2) Then
            ; Leave no half-set state: without the event the runtime would swallow
            ; dialogs silently, which is worse than the old dialog
            DllCallAddress("long", $pPutDefault, "ptr", $pSettings, "bool", $bOldValue)
            Return SetError(2, 2, False)
        EndIf
        _WV2DIALOG_MarkEvent($pWebView2)
    EndIf

    $__g_vWV2DIALOG_Callback = $vCallback
    Return True
EndFunc   ; ==> _WebView2_SetScriptDialogCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2DIALOG_IsValidCallback
; Description ...: Internal: is the policy either a boolean or a defined AutoIt function?
; Remarks .......: AutoIt 3.3.16.1 has no lookup "is this text a function name"; IsFunc
;                  takes a function object. A plain identifier is validated first, then
;                  Execute turns it into the object IsFunc expects. The guard keeps both
;                  Execute and Call free of anything that is not a function name.
; ===============================================================================================================================
Func __WV2DIALOG_IsValidCallback($vCallback)
    If IsBool($vCallback) Then Return True
    If Not IsString($vCallback) Or $vCallback = "" Then Return False
    ; A function name is letters, digits and underscores; nothing else may reach Execute
    If Not StringRegExp($vCallback, "^[A-Za-z_][A-Za-z0-9_]*\z") Then Return False

    Local $bIsFunc = Execute("IsFunc(" & $vCallback & ")")
    If @error Then Return False
    Return ($bIsFunc = 1)
EndFunc   ; ==> __WV2DIALOG_IsValidCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DIALOG_GetSettings
; Description ...: Internal: ICoreWebView2::get_Settings
; Return values .: Success - Pointer to ICoreWebView2Settings
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func _WV2DIALOG_GetSettings($pWebView2)
    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; get_Settings is at index 3
    Local $pGetSettings = DllStructGetData($tMethods, 1, 4)

    Local $aResult = DllCallAddress("long", $pGetSettings, "ptr", $pWebView2, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then Return SetError(1, 0, 0)
    Return $aResult[2]
EndFunc   ; ==> _WV2DIALOG_GetSettings

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DIALOG_AddEvent
; Description ...: Internal: ICoreWebView2::add_ScriptDialogOpening
; Return values .: Success - True
;                  Failure - False and sets @error = 1
; ===============================================================================================================================
Func _WV2DIALOG_AddEvent($pWebView2)
    Local $pHandler = _WV2DIALOG_CreateHandler()
    If $pHandler = 0 Then Return SetError(1, 0, False)

    Local $tVTable = DllStructCreate("ptr", $pWebView2)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[61]", $pVTable)

    ; add_ScriptDialogOpening is at index 21
    Local $pAddEvent = DllStructGetData($tMethods, 1, 22)

    Local $tToken = DllStructCreate("int64")
    Local $aResult = DllCallAddress("long", $pAddEvent, "ptr", $pWebView2, "ptr", $pHandler, "struct*", $tToken)
    If @error Or $aResult[0] <> $WV2_S_OK Then Return SetError(1, 0, False)
    Return True
EndFunc   ; ==> _WV2DIALOG_AddEvent

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DIALOG_IsEventRegistered
; Description ...: Internal: is the dialog event registered on this instance already?
; ===============================================================================================================================
Func _WV2DIALOG_IsEventRegistered($pWebView2)
    For $i = 0 To $__g_iWV2DIALOG_EventCount - 1
        If $__g_aWV2DIALOG_EventOn[$i] = $pWebView2 Then Return True
    Next
    Return False
EndFunc   ; ==> _WV2DIALOG_IsEventRegistered

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DIALOG_MarkEvent
; Description ...: Internal: remember that the dialog event is registered on this instance
; Remarks .......: A second add_ would fire the callback twice for one dialog
; ===============================================================================================================================
Func _WV2DIALOG_MarkEvent($pWebView2)
    If $__g_iWV2DIALOG_EventCount >= UBound($__g_aWV2DIALOG_EventOn) Then _
            ReDim $__g_aWV2DIALOG_EventOn[$__g_iWV2DIALOG_EventCount + 1]
    $__g_aWV2DIALOG_EventOn[$__g_iWV2DIALOG_EventCount] = $pWebView2
    $__g_iWV2DIALOG_EventCount += 1
EndFunc   ; ==> _WV2DIALOG_MarkEvent

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DIALOG_CreateHandler
; Description ...: Internal: create the ICoreWebView2ScriptDialogOpeningEventHandler
; Return values .: Success - Pointer to the handler object (kept for the process lifetime)
;                  Failure - 0 and sets @error = 1
; ===============================================================================================================================
Func _WV2DIALOG_CreateHandler()
    If IsDllStruct($__g_tWV2_DialogHandler) Then
        Local $pExisting = DllStructGetPtr($__g_tWV2_DialogHandler)
        If $pExisting <> 0 Then Return $pExisting
    EndIf

    $__g_hWV2_CB_Dialog_QI = DllCallbackRegister("__WV2CB_QueryInterface", "long", "ptr;ptr;ptr")
    $__g_hWV2_CB_Dialog_AddRef = DllCallbackRegister("__WV2CB_AddRef", "ulong", "ptr")
    $__g_hWV2_CB_Dialog_Release = DllCallbackRegister("__WV2CB_Release", "ulong", "ptr")
    $__g_hWV2_CB_Dialog_Invoke = DllCallbackRegister("__WV2DIALOG_Invoke", "long", "ptr;ptr;ptr")

    If @error Then Return SetError(1, 0, 0)

    $__g_tWV2_VT_DialogHandler = DllStructCreate("ptr[4]")
    DllStructSetData($__g_tWV2_VT_DialogHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Dialog_QI), 1)
    DllStructSetData($__g_tWV2_VT_DialogHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Dialog_AddRef), 2)
    DllStructSetData($__g_tWV2_VT_DialogHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Dialog_Release), 3)
    DllStructSetData($__g_tWV2_VT_DialogHandler, 1, DllCallbackGetPtr($__g_hWV2_CB_Dialog_Invoke), 4)

    $__g_tWV2_DialogHandler = DllStructCreate("ptr")
    DllStructSetData($__g_tWV2_DialogHandler, 1, DllStructGetPtr($__g_tWV2_VT_DialogHandler))

    Return DllStructGetPtr($__g_tWV2_DialogHandler)
EndFunc   ; ==> _WV2DIALOG_CreateHandler

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2DIALOG_Invoke
; Description ...: Internal Invoke of the ICoreWebView2ScriptDialogOpeningEventHandler
; Remarks .......: Reads kind, message, address and default text from the event args,
;                  lets the policy decide, then accepts with a result text or dismisses.
;                  Dismissing means: do not call Accept; the page sees false / null.
; ===============================================================================================================================
Func __WV2DIALOG_Invoke($pSelf, $pSender, $pArgs)
    If $pArgs = 0 Then Return $WV2_S_OK

    Local $tVTable = DllStructCreate("ptr", $pArgs)
    Local $pVTable = DllStructGetData($tVTable, 1)
    Local $tMethods = DllStructCreate("ptr[11]", $pVTable)

    ; get_Uri is at index 3
    Local $pGetUri = DllStructGetData($tMethods, 1, 4)
    ; get_Kind is at index 4
    Local $pGetKind = DllStructGetData($tMethods, 1, 5)
    ; get_Message is at index 5
    Local $pGetMessage = DllStructGetData($tMethods, 1, 6)
    ; Accept is at index 6
    Local $pAccept = DllStructGetData($tMethods, 1, 7)
    ; get_DefaultText is at index 7
    Local $pGetDefault = DllStructGetData($tMethods, 1, 8)
    ; put_ResultText is at index 9
    Local $pPutResult = DllStructGetData($tMethods, 1, 10)

    Local $sUri = _WV2DIALOG_StringArg($pGetUri, $pArgs)
    Local $sMessage = _WV2DIALOG_StringArg($pGetMessage, $pArgs)
    Local $sDefaultText = _WV2DIALOG_StringArg($pGetDefault, $pArgs)

    Local $iKind = 0
    Local $aKind = DllCallAddress("long", $pGetKind, "ptr", $pArgs, "int*", 0)
    If Not @error And $aKind[0] = $WV2_S_OK Then $iKind = $aKind[2]

    ; The macros are captured immediately: every following call resets them
    Local $sResultText = ""
    Local $bHasResultText = False
    Local $bAccept = __WV2DIALOG_Decide(__WV2DIALOG_KindName($iKind), $sMessage, $sUri, $sDefaultText, _
            $sResultText, $bHasResultText)
    Local $iDecisionError = @error
    If $iDecisionError Then
        ; A callback that cannot be called behaves like the default policy: dismiss.
        ; The line names no page content on purpose.
        $bAccept = False
        ConsoleWrite("[WebView2] The script dialog callback could not be called; the dialog was dismissed" & @CRLF)
    EndIf

    If $bAccept Then
        If $bHasResultText Then DllCallAddress("long", $pPutResult, "ptr", $pArgs, "wstr", $sResultText)
        DllCallAddress("long", $pAccept, "ptr", $pArgs)
    EndIf
    Return $WV2_S_OK
EndFunc   ; ==> __WV2DIALOG_Invoke

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DIALOG_StringArg
; Description ...: Internal: read a string property of the event args (COM frees the copy)
; ===============================================================================================================================
Func _WV2DIALOG_StringArg($pMethod, $pArgs)
    Local $aResult = DllCallAddress("long", $pMethod, "ptr", $pArgs, "ptr*", 0)
    If @error Or $aResult[0] <> $WV2_S_OK Or $aResult[2] = 0 Then Return ""
    Local $sText = _WV2COM_PtrToWStr($aResult[2])
    _WV2COM_CoTaskMemFree($aResult[2])
    Return $sText
EndFunc   ; ==> _WV2DIALOG_StringArg

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2DIALOG_KindName
; Description ...: Internal: COREWEBVIEW2_SCRIPT_DIALOG_KIND as the text the callback sees
; ===============================================================================================================================
Func __WV2DIALOG_KindName($iKind)
    Switch $iKind
        Case $COREWEBVIEW2_SCRIPT_DIALOG_KIND_ALERT
            Return "alert"
        Case $COREWEBVIEW2_SCRIPT_DIALOG_KIND_CONFIRM
            Return "confirm"
        Case $COREWEBVIEW2_SCRIPT_DIALOG_KIND_PROMPT
            Return "prompt"
        Case $COREWEBVIEW2_SCRIPT_DIALOG_KIND_BEFOREUNLOAD
            Return "beforeunload"
    EndSwitch
    Return "unknown"
EndFunc   ; ==> __WV2DIALOG_KindName

; #FUNCTION# ====================================================================================================================
; Name ..........: __WV2DIALOG_Decide
; Description ...: Internal: apply the policy to one dialog
; Syntax ........: __WV2DIALOG_Decide($sKind, $sMessage, $sUri, $sDefaultText, _
;                                    ByRef $sResultText, ByRef $bHasResultText)
; Return values .: True to accept, False to dismiss
;                  @error = 1 when the registered function could not be called
; Remarks .......: The function is called only when the policy names one; True and False
;                  decide without a call. A returned text means accept with that text.
; ===============================================================================================================================
Func __WV2DIALOG_Decide($sKind, $sMessage, $sUri, $sDefaultText, ByRef $sResultText, ByRef $bHasResultText)
    $sResultText = ""
    $bHasResultText = False

    Local $vCallback = $__g_vWV2DIALOG_Callback
    If IsBool($vCallback) Then Return $vCallback

    Local $vAnswer = Call($vCallback, $sKind, $sMessage, $sUri, $sDefaultText)
    If @error Then Return SetError(1, @error, False)

    If IsString($vAnswer) Then
        $sResultText = $vAnswer
        $bHasResultText = True
        Return SetError(0, 0, True)
    EndIf

    ; Only a boolean accepts: a forgotten return value or any other type dismisses
    Return SetError(0, 0, IsBool($vAnswer) And $vAnswer = True)
EndFunc   ; ==> __WV2DIALOG_Decide

; ===============================================================================================================================
; End of WebView2_Dialog.au3
; ===============================================================================================================================
