#include-once
#include <StringConstants.au3>
#include "WebView2_Json.au3"

; #INDEX# =======================================================================================================================
; Title .........: WebView2_DomScripts
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: Scripts behind the page interaction functions and the reading of their results
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; No public functions. WebView2_Dom.au3 fills the script templates below and runs them.
;
; Every script returns exactly one of these shapes:
; - true or false (done, or no element matches the selector)
; - a JSON string literal (a value read from the page)
; - a number from 1 to 8 (the action was refused; the list is in the headers of the
;   public functions of WebView2_Dom.au3)
; - {s:"..."} when the page rejected the selector, {e:"..."} when it threw afterwards
; A value is always quoted, so it can never be mistaken for one of the other shapes.
;
; Every text that leaves the page goes through w(): WebView2 never delivers a result
; that holds an unpaired surrogate, so the script would wait for an answer until it
; times out. w() replaces such a unit with U+FFFD; a complete pair stays as it is.
;
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_Fill
; Description ...: Internal: put selector and argument into a script template
; Syntax ........: _WV2DOM_Fill($sTemplate, $sSelector, $sArg)
; Return values .: Success - The script, with the placeholders replaced by JSON string literals
;                  Failure - "" and sets @error = 1 (placeholder missing or repeated)
; Remarks .......: Splitting instead of StringReplace keeps a placeholder inside the
;                  selector or the value untouched.
; ===============================================================================================================================
Func _WV2DOM_Fill($sTemplate, $sSelector, $sArg)
    Local $aParts = StringSplit($sTemplate, "__SELECTOR__", $STR_ENTIRESPLIT)
    If $aParts[0] <> 2 Then Return SetError(1, 0, "")
    Local $sScript = $aParts[1] & _WebView2_JsonQuote($sSelector) & $aParts[2]

    ; Only the templates that take an argument contain the second placeholder. The count
    ; alone decides: an empty argument is a valid value (it clears a field).
    Local $aArg = StringSplit($aParts[2], "__ARG__", $STR_ENTIRESPLIT)
    If $aArg[0] = 1 Then Return SetError(0, 0, $sScript)
    If $aArg[0] <> 2 Then Return SetError(1, 0, "")
    $sScript = $aParts[1] & _WebView2_JsonQuote($sSelector) & $aArg[1] & _WebView2_JsonQuote($sArg) & $aArg[2]
    Return SetError(0, 0, $sScript)
EndFunc   ; ==> _WV2DOM_Fill

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_Classify
; Description ...: Internal: turn the result of an element script into a value or an error
; Syntax ........: _WV2DOM_Classify($sRaw, ByRef $sValue)
; Return values .: 1 and sets $sValue and @error for the public functions (see their headers)
; Remarks .......: A number of 1 to 8 is returned as @error 5 with the number in @extended.
;                  A value that is not a valid JSON string literal is an unexpected result.
; ===============================================================================================================================
Func _WV2DOM_Classify($sRaw, ByRef $sValue)
    $sValue = ""
    If $sRaw == "true" Then Return SetError(0, 0, 1)
    If $sRaw == "false" Then Return SetError(4, 0, 0)

    If StringRegExp($sRaw, '^[1-8]$') Then Return SetError(5, Number($sRaw), 0)

    If StringLeft($sRaw, 1) = "{" Then
        ; The page threw while the script ran: {"s":"..."} for a rejected selector,
        ; {"e":"..."} for anything after it
        Local $aThrow = StringRegExp($sRaw, '^\{"([se])":"(.*)"\}$', 1)
        If Not @error Then
            Local $sMessage = _WebView2_JsonUnquote('"' & $aThrow[1] & '"')
            If Not @error Then
                Local $iCode = 4
                If $aThrow[0] == "s" Then
                    $iCode = 1
                    _WV2DOM_Report("selector rejected", $sMessage)
                Else
                    _WV2DOM_Report("script failed", $sMessage)
                EndIf
                Return SetError(2, $iCode, 0)
            EndIf
        EndIf
        _WV2DOM_Report("unexpected result", $sRaw)
        Return SetError(2, 3, 0)
    EndIf

    $sValue = _WebView2_JsonUnquote($sRaw)
    If @error Then
        $sValue = ""
        _WV2DOM_Report("unexpected result", $sRaw)
        Return SetError(2, 3, 0)
    EndIf
    Return SetError(0, 0, 1)
EndFunc   ; ==> _WV2DOM_Classify

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_Report
; Description ...: Internal: print one line for a failed element script
; Remarks .......: The message comes from the page. Control characters are replaced so
;                  that it cannot forge console lines, and long messages are cut.
; ===============================================================================================================================
Func _WV2DOM_Report($sWhat, $sMessage)
    Local $sClean = StringRegExpReplace(StringLeft($sMessage, 300), '[\x00-\x1F\x7F\x80-\x9F]', " ")
    ConsoleWrite("[WebView2] " & $sWhat & ": " & $sClean & @CRLF)
EndFunc   ; ==> _WV2DOM_Report

; The script templates below are plain string literals on purpose: tests/lib/page-interaction-tests.js
; extracts them and runs them against a fake page. __SELECTOR__ and __ARG__ are filled in
; by _WV2DOM_Fill.

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsHead
; Description ...: Internal: opening of every element script - find the element, start the action
; ===============================================================================================================================
Func _WV2DOM_JsHead()
    Local $sJs = '(function(){var e;'
    $sJs &= 'function w(s){s=String(s);return s.toWellFormed?s.toWellFormed():s.replace(/[\uD800-\uDBFF][\uDC00-\uDFFF]|[\uD800-\uDFFF]/g,function(m){return m.length===2?m:"\uFFFD";});}'
    $sJs &= 'try{e=document.querySelector(__SELECTOR__);}catch(x){return {s:w(x)};}'
    $sJs &= 'if(!e){return false;}'
    $sJs &= 'try{'
    Return $sJs
EndFunc   ; ==> _WV2DOM_JsHead

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsTail
; Description ...: Internal: closing of every element script - report an exception of the action
; ===============================================================================================================================
Func _WV2DOM_JsTail()
    Local $sJs = '}catch(x){return {e:w(x)};}})()'
    Return $sJs
EndFunc   ; ==> _WV2DOM_JsTail

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsFind
; ===============================================================================================================================
Func _WV2DOM_JsFind()
    Local $sJs = _WV2DOM_JsHead()
    $sJs &= 'return true;'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsFind

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsText
; ===============================================================================================================================
Func _WV2DOM_JsText()
    Local $sJs = _WV2DOM_JsHead()
    ; innerText is the text as displayed. Chromium gives an empty innerText for every
    ; element inside a collapsed section (a closed details element), while a merely
    ; hidden element gives its textContent. An element that is not displayed is read
    ; like a hidden one; a displayed element keeps its displayed text.
    $sJs &= 'var t=e.innerText;'
    $sJs &= 'if(t===""&&e.textContent!==""&&typeof e.checkVisibility==="function"&&!e.checkVisibility()){t=e.textContent;}'
    $sJs &= 'return w(t);'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsText

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsValue
; ===============================================================================================================================
Func _WV2DOM_JsValue()
    Local $sJs = _WV2DOM_JsHead()
    $sJs &= 'if(e.value===undefined||e.value===null){return 1;}'
    $sJs &= 'return w(e.value);'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsValue

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsAttribute
; ===============================================================================================================================
Func _WV2DOM_JsAttribute()
    Local $sJs = _WV2DOM_JsHead()
    $sJs &= 'var a=e.getAttribute(__ARG__);'
    $sJs &= 'if(a===null){return 1;}'
    $sJs &= 'return w(a);'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsAttribute

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsProperty
; ===============================================================================================================================
Func _WV2DOM_JsProperty()
    Local $sJs = _WV2DOM_JsHead()
    $sJs &= 'var a=e[__ARG__];'
    $sJs &= 'if(a===undefined||a===null){return 1;}'
    $sJs &= 'return w(a);'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsProperty

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsSetValue
; Remarks .......: The setter is taken from the prototype chain on purpose: frameworks
;                  such as React watch assignments through their own property on the
;                  instance and ignore a plain e.value = v.
;                  True means the element holds the value as it was given. The browser
;                  can change or ignore a value (line breaks in a single-line input,
;                  text in a number input); that is reported as 8 instead of true. The
;                  check runs before the events, so a page that reformats on input is
;                  not punished for it.
; ===============================================================================================================================
Func _WV2DOM_JsSetValue()
    Local $sJs = _WV2DOM_JsHead()
    $sJs &= 'var v=__ARG__;var t=e.type;'
    $sJs &= 'if(e.value===undefined||e.value===null){return 1;}'
    $sJs &= 'if(t==="file"){return 5;}'
    $sJs &= 'if(t==="checkbox"||t==="radio"){return 6;}'
    $sJs &= 'if(e.tagName==="SELECT"&&!Array.prototype.some.call(e.options,function(o){return o.value===v;})){return 7;}'
    $sJs &= 'if(e.matches(":disabled")){return 4;}'
    $sJs &= 'var p=Object.getPrototypeOf(e),d=null;'
    $sJs &= 'while(p){d=Object.getOwnPropertyDescriptor(p,"value");'
    $sJs &= 'if(d&&d.set){break;}p=Object.getPrototypeOf(p);}'
    $sJs &= 'if(!d||!d.set){return 2;}'
    $sJs &= 'd.set.call(e,v);'
    $sJs &= 'if(String(e.value)!==v){return 8;}'
    $sJs &= 'e.dispatchEvent(new Event("input",{bubbles:true}));'
    $sJs &= 'e.dispatchEvent(new Event("change",{bubbles:true}));'
    $sJs &= 'return true;'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsSetValue

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2DOM_JsClick
; ===============================================================================================================================
Func _WV2DOM_JsClick()
    Local $sJs = _WV2DOM_JsHead()
    $sJs &= 'if(typeof e.click!=="function"){return 3;}'
    $sJs &= 'if(e.matches(":disabled")){return 4;}'
    $sJs &= 'e.click();'
    $sJs &= 'return true;'
    Return $sJs & _WV2DOM_JsTail()
EndFunc   ; ==> _WV2DOM_JsClick

; ===============================================================================================================================
; End of WebView2_DomScripts.au3
; ===============================================================================================================================
