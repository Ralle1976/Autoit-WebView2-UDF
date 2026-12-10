#include-once
#include "WebView2_Execute.au3"
#include "WebView2_DomScripts.au3"
#include "WebView2_Reentrancy.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Dom
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Page interaction - wait for, read, fill and click elements
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Each function runs one short JavaScript snippet in the page, so a script can drive a
; page the way IE.au3 once drove the Internet Explorer: wait for an element, read it,
; set its value, click it. The page needs no knowledge of AutoIt.
;
; Every function here waits for the page, so none of them can run from inside a
; callback of the UDF: there they answer error 4 with @extended = 0x80010001 at once
; (WebView2_Reentrancy.au3).
;
; Selectors are CSS selectors; document.querySelector alone decides what is valid. Text
; read from the page is untrusted. Text written to the page travels as a JSON string
; literal built by _WebView2_JsonQuote, never as part of the script code.
;
; Limits, by design:
; - A wait blocks the AutoIt message loop for at most its timeout.
; - click() produces an untrusted event (isTrusted = false); some sites ignore those.
; - Only the top-level document is searched: no child frames, no shadow DOM.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_WaitForElement
; _WebView2_ElementExists
; _WebView2_GetElementText
; _WebView2_GetElementValue
; _WebView2_GetElementAttribute
; _WebView2_GetElementProperty
; _WebView2_SetElementValue
; _WebView2_ClickElement
; ===============================================================================================================================

; Serial number of the last script; each script labels its result with it
Global $__g_iWV2DOM_Serial = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_WaitForElement
; Description ...: Wait until an element matching a CSS selector exists
; Syntax ........: _WebView2_WaitForElement($vWebView2, $sSelector [, $iTimeout = 30000])
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
;                  $iTimeout  - [optional] Timeout in milliseconds. Default is 30000. 0 checks once.
; Return values .: Success - True, the element exists
;                  Failure - False and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector,
;                                3 timeout is not a number or is negative)
;                            2 - Script failed (@extended: 1 selector rejected by the page, 2 the page
;                                did not answer until the wait ran out, 3 unexpected result, 4 the page
;                                threw an exception)
;                            3 - Timeout: the page kept answering that there is no such element
;                            4 - With @extended = 0x80010001: the call came from inside a callback
;                                of the UDF and was refused at once; nothing was sent to the page
; Author ........: Ralle1976
; Remarks .......: Checks immediately, then every 50 ms. A rejected selector ends the wait
;                  at once instead of waiting for the timeout. A busy page (a long script,
;                  a script dialog) lets one check after the other run out of time; the
;                  wait keeps asking while time is left and ends like its last check:
;                  error 3 if the page said "not there", 2/2 if the page did not answer.
;                  One WebView2 at a time: a second call while this one waits is not supported.
;                  What counts as invalid is decided by the page: "#" is rejected, while
;                  "[unclosed" is accepted and matches nothing, which ends in a timeout.
; ===============================================================================================================================
Func _WebView2_WaitForElement($vWebView2, $sSelector, $iTimeout = 30000)
    Local $pWebView2 = _WV2DOM_Ptr($vWebView2, $sSelector)
    If @error Then Return SetError(@error, @extended, False)
    If Not IsNumber($iTimeout) Or $iTimeout < 0 Then Return SetError(1, 3, False)

    Local $hTimer = TimerInit()
    While 1
        ; One check never gets more time than the wait has left (5 seconds at most) and
        ; never less than 50 ms: a check that is bound to time out would only add noise
        Local $iCheck = $iTimeout - TimerDiff($hTimer)
        If $iTimeout = 0 Or $iCheck > 5000 Then $iCheck = 5000
        If $iCheck < 50 Then $iCheck = 50

        Local $hCheck = TimerInit()
        Local $sValue = ""
        _WV2DOM_Run($pWebView2, _WV2DOM_JsFind(), $sSelector, "", $sValue, $iCheck)
        Local $iError = @error, $iExtended = @extended
        If $iError = 0 Then Return SetError(0, 0, True)
        ; A refused call is final: polling on would be refused as well
        If $iError = 4 And $iExtended = $WV2RE_REFUSED Then Return SetError(4, $iExtended, False)
        ; Only "not there yet" is worth another round, and a check that used up its whole
        ; time met a busy page: the next one may get through. Anything else is final.
        If $iError <> 4 Then
            If $iError <> 2 Or $iExtended <> 2 Or TimerDiff($hCheck) < $iCheck Then
                Return SetError($iError, $iExtended, False)
            EndIf
        EndIf
        If TimerDiff($hTimer) >= $iTimeout Then
            If $iError = 2 Then Return SetError(2, 2, False)
            Return SetError(3, 0, False)
        EndIf
        Sleep(50)
    WEnd
EndFunc   ; ==> _WebView2_WaitForElement

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ElementExists
; Description ...: Check whether an element matching a CSS selector exists
; Syntax ........: _WebView2_ElementExists($vWebView2, $sSelector)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
; Return values .: Success - True if the element exists, False if not (@error = 0 in both cases)
;                  Failure - False and sets @error: 1 invalid input or 2 script failed,
;                            codes as for _WebView2_WaitForElement; 4 with
;                            @extended = 0x80010001 when the call was refused
; Author ........: Ralle1976
; ===============================================================================================================================
Func _WebView2_ElementExists($vWebView2, $sSelector)
    Local $sValue = ""
    _WV2DOM_Run($vWebView2, _WV2DOM_JsFind(), $sSelector, "", $sValue)
    ; "No such element" is error 4 with no extension; a refused call is told apart by its extension
    If @error = 4 And @extended <> $WV2RE_REFUSED Then Return SetError(0, 0, False)
    If @error Then Return SetError(@error, @extended, False)
    Return SetError(0, 0, True)
EndFunc   ; ==> _WebView2_ElementExists

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetElementText
; Description ...: Get the displayed text of an element
; Syntax ........: _WebView2_GetElementText($vWebView2, $sSelector)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
; Return values .: Success - The text as displayed; empty if the element has none.
;                  An element that is not displayed (hidden, or in a collapsed section
;                  such as a closed <details>) is read like textContent.
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector)
;                            2 - Script failed (@extended: 1 to 4, as for _WebView2_WaitForElement)
;                            4 - No element matches the selector (@extended = 0), or the call was
;                                refused (@extended = 0x80010001, see _WebView2_WaitForElement)
; Author ........: Ralle1976
; Remarks .......: A displayed element gives its innerText: script and style content
;                  and hidden children are left out, block elements are separated by a
;                  line feed and inline elements are joined without a separator.
;                  The browser returns an empty innerText for everything inside a
;                  collapsed section, so the function reads textContent there, as the
;                  browser itself does for a hidden element. Such text is not formatted:
;                  no line feeds, hidden children included.
;                  The text is untrusted input: never use it in Execute(), Run(),
;                  ShellExecute(), IniWrite() or a script string without _WebView2_JsonQuote().
; ===============================================================================================================================
Func _WebView2_GetElementText($vWebView2, $sSelector)
    Local $sValue = ""
    _WV2DOM_Run($vWebView2, _WV2DOM_JsText(), $sSelector, "", $sValue)
    If @error Then Return SetError(@error, @extended, "")
    Return $sValue
EndFunc   ; ==> _WebView2_GetElementText

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetElementValue
; Description ...: Get the current value of a form element
; Syntax ........: _WebView2_GetElementValue($vWebView2, $sSelector)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
; Return values .: Success - The value as text; empty if the element has none
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector)
;                            2 - Script failed (@extended: 1 to 4, as for _WebView2_WaitForElement)
;                            4 - No element matches the selector (@extended = 0), or the call was
;                                refused (@extended = 0x80010001, see _WebView2_WaitForElement)
;                            5 - The element has no value property (@extended 1)
; Author ........: Ralle1976
; Remarks .......: Checkboxes and radios return the value they submit, not whether they are
;                  ticked; read the property "checked" with _WebView2_GetElementProperty instead.
;                  The value is untrusted input: never use it in Execute(), Run(), ShellExecute(),
;                  IniWrite() or a script string without _WebView2_JsonQuote().
; ===============================================================================================================================
Func _WebView2_GetElementValue($vWebView2, $sSelector)
    Local $sValue = ""
    _WV2DOM_Run($vWebView2, _WV2DOM_JsValue(), $sSelector, "", $sValue)
    If @error Then Return SetError(@error, @extended, "")
    Return $sValue
EndFunc   ; ==> _WebView2_GetElementValue

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetElementAttribute
; Description ...: Get an attribute of an element as written in the markup
; Syntax ........: _WebView2_GetElementAttribute($vWebView2, $sSelector, $sName)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
;                  $sName     - Attribute name
; Return values .: Success - The attribute value as text
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector,
;                                4 empty attribute name)
;                            2 - Script failed (@extended: 1 to 4, as for _WebView2_WaitForElement)
;                            4 - No element matches the selector (@extended = 0), or the call was
;                                refused (@extended = 0x80010001, see _WebView2_WaitForElement)
;                            5 - The attribute is not set (@extended 1)
; Author ........: Ralle1976
; Remarks .......: The attribute is not the current state: checked, disabled and value change
;                  without the attribute. Read the current state with _WebView2_GetElementProperty.
;                  The attribute value is untrusted input: never use it in Execute(), Run(),
;                  ShellExecute(), IniWrite() or a script string without _WebView2_JsonQuote().
; ===============================================================================================================================
Func _WebView2_GetElementAttribute($vWebView2, $sSelector, $sName)
    Local $pWebView2 = _WV2DOM_Ptr($vWebView2, $sSelector)
    If @error Then Return SetError(@error, @extended, "")
    If Not IsString($sName) Or $sName == "" Then Return SetError(1, 4, "")

    Local $sValue = ""
    _WV2DOM_Run($pWebView2, _WV2DOM_JsAttribute(), $sSelector, $sName, $sValue)
    If @error Then Return SetError(@error, @extended, "")
    Return $sValue
EndFunc   ; ==> _WebView2_GetElementAttribute

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_GetElementProperty
; Description ...: Get the current value of a JavaScript property of an element
; Syntax ........: _WebView2_GetElementProperty($vWebView2, $sSelector, $sName)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
;                  $sName     - Property name, for example "checked", "disabled" or "selectedIndex"
; Return values .: Success - The property value as text
;                  Failure - Empty string and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector,
;                                4 empty property name)
;                            2 - Script failed (@extended: 1 to 4, as for _WebView2_WaitForElement)
;                            4 - No element matches the selector (@extended = 0), or the call was
;                                refused (@extended = 0x80010001, see _WebView2_WaitForElement)
;                            5 - The element has no such property (@extended 1)
; Author ........: Ralle1976
; Remarks .......: The value is untrusted input: never use it in Execute(), Run(),
;                  ShellExecute(), IniWrite() or a script string without _WebView2_JsonQuote().
; ===============================================================================================================================
Func _WebView2_GetElementProperty($vWebView2, $sSelector, $sName)
    Local $pWebView2 = _WV2DOM_Ptr($vWebView2, $sSelector)
    If @error Then Return SetError(@error, @extended, "")
    If Not IsString($sName) Or $sName == "" Then Return SetError(1, 4, "")

    Local $sValue = ""
    _WV2DOM_Run($pWebView2, _WV2DOM_JsProperty(), $sSelector, $sName, $sValue)
    If @error Then Return SetError(@error, @extended, "")
    Return $sValue
EndFunc   ; ==> _WebView2_GetElementProperty

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_SetElementValue
; Description ...: Set the value of a form element and fire input and change events
; Syntax ........: _WebView2_SetElementValue($vWebView2, $sSelector, $sValue)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
;                  $sValue    - New value: text or a number
; Return values .: Success - True, the element holds the value
;                  Failure - False and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector,
;                                5 value is neither text nor a number)
;                            2 - Script failed (@extended: 1 to 4, as for _WebView2_WaitForElement)
;                            4 - No element matches the selector (@extended = 0), or the call was
;                                refused (@extended = 0x80010001, see _WebView2_WaitForElement)
;                            5 - The value cannot be set (@extended: 1 element has no value property,
;                                2 value has no setter, 4 element is disabled, 5 file input,
;                                6 checkbox or radio, 7 select element without an option of that value,
;                                8 the browser did not take the value as it was given)
; Author ........: Ralle1976
; Remarks .......: The value goes through the setter on the prototype chain and is followed
;                  by an input and a change event, so frameworks such as React take notice.
;                  No other event is fired: a page that reacts to key events or on blur
;                  alone does not see the change.
;                  True means the element holds the value character for character. The
;                  browser does not take every value as given: a single-line input drops
;                  line breaks, a textarea turns CRLF into LF, a number input refuses text.
;                  That is reported as error 5/8 (the element may hold a changed value);
;                  remove line breaks or CR first. Readonly elements are set.
;                  A number is set as AutoIt writes it; a computed large number can come
;                  in exponent form, so pass text when the page expects plain digits.
;                  After a navigation, confirm the page before filling in secrets: a redirect
;                  can lead to another site that uses the same selector (see SECURITY.md).
; ===============================================================================================================================
Func _WebView2_SetElementValue($vWebView2, $sSelector, $sValue)
    Local $pWebView2 = _WV2DOM_Ptr($vWebView2, $sSelector)
    If @error Then Return SetError(@error, @extended, False)
    If Not IsString($sValue) And Not IsNumber($sValue) Then Return SetError(1, 5, False)

    Local $sResult = ""
    _WV2DOM_Run($pWebView2, _WV2DOM_JsSetValue(), $sSelector, $sValue, $sResult)
    If @error Then Return SetError(@error, @extended, False)
    Return True
EndFunc   ; ==> _WebView2_SetElementValue

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_ClickElement
; Description ...: Click an element
; Syntax ........: _WebView2_ClickElement($vWebView2, $sSelector)
; Parameters ....: $vWebView2 - Array returned by _WebView2_Create or a raw ICoreWebView2 pointer
;                  $sSelector - CSS selector
; Return values .: Success - True
;                  Failure - False and sets @error:
;                            1 - Invalid input (@extended: 1 no WebView2 pointer, 2 empty selector)
;                            2 - Script failed (@extended: 1 to 4, as for _WebView2_WaitForElement)
;                            4 - No element matches the selector (@extended = 0), or the call was
;                                refused (@extended = 0x80010001, see _WebView2_WaitForElement)
;                            5 - Not clickable (@extended: 3 element has no click method,
;                                4 element is disabled)
; Author ........: Ralle1976
; Remarks .......: A scripted click is untrusted (isTrusted = false); some sites ignore it.
;                  True means the click was dispatched, not that the page reacted to it.
; ===============================================================================================================================
Func _WebView2_ClickElement($vWebView2, $sSelector)
    Local $sResult = ""
    _WV2DOM_Run($vWebView2, _WV2DOM_JsClick(), $sSelector, "", $sResult)
    If @error Then Return SetError(@error, @extended, False)
    Return True
EndFunc   ; ==> _WebView2_ClickElement

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_Ptr
; Description ...: Internal: resolve the first parameter and validate the selector
; ===============================================================================================================================
Func _WV2DOM_Ptr($vWebView2, $sSelector)
    ; Accept the _WebView2_Create array (the ICoreWebView2 pointer is its third element)
    ; or a raw ICoreWebView2 pointer
    $vWebView2 = __WV2_ArrayElement($vWebView2, 2)
    If Not IsPtr($vWebView2) Or $vWebView2 = 0 Then Return SetError(1, 1, 0)
    If Not IsString($sSelector) Or $sSelector == "" Then Return SetError(1, 2, 0)
    Return SetError(0, 0, $vWebView2)
EndFunc   ; ==> _WV2DOM_Ptr

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_Run
; Description ...: Internal: run one element script and classify its result
; Syntax ........: _WV2DOM_Run($vWebView2, $sTemplate, $sSelector, $sArg, ByRef $sValue [, $iTimeout = 5000])
; Return values .: 1 and sets $sValue / @error for the public functions (see their headers)
; ===============================================================================================================================
Func _WV2DOM_Run($vWebView2, $sTemplate, $sSelector, $sArg, ByRef $sValue, $iTimeout = 5000)
    $sValue = ""
    Local $pWebView2 = _WV2DOM_Ptr($vWebView2, $sSelector)
    If @error Then Return SetError(@error, @extended, 0)

    Local $sJs = _WV2DOM_Fill($sTemplate, $sSelector, $sArg)
    If @error Then Return SetError(2, 3, 0)

    ; Every script labels its result with a serial number: ["<serial>",<result>]. The
    ; label lets the wait drop the late answer of a script that timed out before. An
    ; array on purpose: WebView2 sorts the keys of an object, so the label would not
    ; come first.
    $__g_iWV2DOM_Serial = $__g_iWV2DOM_Serial + 1
    Local $sToken = Hex($__g_iWV2DOM_Serial, 8)
    Local $sPrefix = '["' & $sToken & '",'
    $sJs = '(function(){return [' & _WebView2_JsonQuote($sToken) & ',' & $sJs & '];})()'

    Local $sRaw = _WV2EXE_ExecuteScriptMatching($pWebView2, $sJs, $sPrefix, $iTimeout)
    ; A refused call hands its error and extension on before anything is classified
    If @error = 4 And @extended = $WV2RE_REFUSED Then Return SetError(4, @extended, 0)
    ; An empty answer means the script did not run at all
    If @error Or $sRaw == "" Then Return SetError(2, 2, 0)

    ; The wait guarantees the label, so only the inner result has to be classified.
    ; The result goes into a variable first: a plain Return would reset @error.
    Local $iFound = _WV2DOM_Classify(StringTrimRight(StringTrimLeft($sRaw, StringLen($sPrefix)), 1), $sValue)
    Return SetError(@error, @extended, $iFound)
EndFunc   ; ==> _WV2DOM_Run

; ===============================================================================================================================
; End of WebView2_Dom.au3
; ===============================================================================================================================
