#include-once

; #INDEX# =======================================================================================================================
; Title .........: WebView2_Json
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Description ...: JSON string literals for script arguments and script results
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; A JSON string literal is the one shape both directions of the script bridge agree on:
; _WebView2_JsonQuote turns AutoIt text into a JavaScript string, _WebView2_JsonUnquote
; turns the text that _WebView2_ExecuteScript returns back into AutoIt text. Only string
; literals are handled; for objects and arrays use a real JSON parser.
;
; ===============================================================================================================================

; #CURRENT# =====================================================================================================================
; _WebView2_JsonEscape
; _WebView2_JsonQuote
; _WebView2_JsonUnquote
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_JsonEscape
; Description ...: Escapes a string for use inside a JSON or JavaScript string literal
; Syntax ........: _WebView2_JsonEscape($sValue)
; Parameters ....: $sValue - Raw text
; Return values .: Escaped text without surrounding quotes
; Author ........: Ralle1976
; Remarks .......: Escapes backslash, double quote, control characters and the
;                  JavaScript line separators U+2028/U+2029. Always use this helper
;                  when dynamic data is passed into a script string or JSON payload;
;                  interpolating raw values allows script/JSON injection.
; ===============================================================================================================================
Func _WebView2_JsonEscape($sValue)
    Local $s = String($sValue)

    $s = StringReplace($s, "\", "\\", 0, 1)
    $s = StringReplace($s, '"', '\"', 0, 1)
    $s = StringReplace($s, Chr(8), "\b", 0, 1)
    $s = StringReplace($s, Chr(9), "\t", 0, 1)
    $s = StringReplace($s, Chr(10), "\n", 0, 1)
    $s = StringReplace($s, Chr(12), "\f", 0, 1)
    $s = StringReplace($s, Chr(13), "\r", 0, 1)
    $s = StringReplace($s, ChrW(0x2028), "\u2028", 0, 1)
    $s = StringReplace($s, ChrW(0x2029), "\u2029", 0, 1)

    ; Leftover control characters (0x00-0x1F) must not appear verbatim in JSON. NUL
    ; counts as one: the script travels as a wide string and would end at a NUL.
    For $i = 0 To 31
        Local $sCtrl = Chr($i)
        If StringInStr($s, $sCtrl) Then
            $s = StringReplace($s, $sCtrl, "\u" & Hex($i, 4), 0, 1)
        EndIf
    Next

    Return $s
EndFunc   ; ==> _WebView2_JsonEscape

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_JsonQuote
; Description ...: Escapes a string and wraps it in double quotes (JSON string literal)
; Syntax ........: _WebView2_JsonQuote($sValue)
; Parameters ....: $sValue - Raw text
; Return values .: Quoted and escaped JSON/JavaScript string literal
; Author ........: Ralle1976
; Example .......: _WebView2_ExecuteScript($pWV, "console.log(" & _WebView2_JsonQuote($sText) & ")")
; ===============================================================================================================================
Func _WebView2_JsonQuote($sValue)
    Return '"' & _WebView2_JsonEscape($sValue) & '"'
EndFunc   ; ==> _WebView2_JsonQuote

; #FUNCTION# ====================================================================================================================
; Name ..........: _WebView2_JsonUnquote
; Description ...: Decode a JSON string literal, such as the result of _WebView2_ExecuteScript
; Syntax ........: _WebView2_JsonUnquote($sJson)
; Parameters ....: $sJson - JSON string literal including the surrounding double quotes
; Return values .: Success - The decoded text (may be empty)
;                  Failure - Empty string and sets @error = 1, @extended = 1-based position of
;                            the first defect in $sJson
; Author ........: Ralle1976
; Remarks .......: Decodes \" \\ \/ \b \f \n \r \t and \uXXXX. _WebView2_ExecuteScript
;                  returns text results as such a literal. A result that is not text (null,
;                  a number, true or false) is rejected with @error = 1 and @extended = 1.
; ===============================================================================================================================
Func _WebView2_JsonUnquote($sJson)
    Local $iLen = StringLen($sJson)
    If $iLen = 0 Or StringLeft($sJson, 1) <> '"' Then Return SetError(1, 1, "")
    If $iLen < 2 Or StringRight($sJson, 1) <> '"' Then Return SetError(1, $iLen + 1, "")
    Local $sBody = StringMid($sJson, 2, $iLen - 2)

    Local $iSlash = StringInStr($sBody, "\", 0, 1)
    If $iSlash = 0 Then
        ; No escape sequence, so a raw quote is the only possible defect
        Local $iQuote = StringInStr($sBody, '"', 0, 1)
        If $iQuote > 0 Then Return SetError(1, $iQuote + 1, "")
        Return $sBody
    EndIf

    Local $sOut = "", $iPos = 1, $iStart = 1
    While 1
        $iSlash = StringInStr($sBody, "\", 0, 1, $iPos)
        If $iSlash = 0 Then ExitLoop
        If $iSlash > $iPos Then
            ; A raw quote between two escapes is a defect
            Local $iQuote = StringInStr($sBody, '"', 0, 1, $iPos, $iSlash - $iPos)
            If $iQuote > 0 Then Return SetError(1, $iQuote + 1, "")
        EndIf

        Local $iEscEnd = $iSlash + 2
        Local $sDecoded = ""
        If StringMid($sBody, $iSlash + 1, 1) == "u" Then
            $iEscEnd = $iSlash + 6
            ; One character at a time: a short or invalid sequence names its own position
            Local $sHex = ""
            For $i = 0 To 3
                Local $sDigit = StringMid($sBody, $iSlash + 2 + $i, 1)
                If $sDigit == "" Or AscW($sDigit) > 127 Or Not StringIsXDigit($sDigit) Then
                    Return SetError(1, $iSlash + 3 + $i, "")
                EndIf
                $sHex &= $sDigit
            Next
            $sDecoded = ChrW(Dec($sHex, 1))
        Else
            $sDecoded = _WV2JSON_SimpleEscape(StringMid($sBody, $iSlash + 1, 1))
            If @error Then Return SetError(1, $iSlash + 2, "")
        EndIf

        $sOut &= StringMid($sBody, $iStart, $iSlash - $iStart) & $sDecoded
        $iStart = $iEscEnd
        $iPos = $iEscEnd
    WEnd

    Local $sTail = StringMid($sBody, $iStart)
    Local $iQuote = StringInStr($sTail, '"', 0, 1)
    If $iQuote > 0 Then Return SetError(1, $iStart + $iQuote, "")
    Return $sOut & $sTail
EndFunc   ; ==> _WebView2_JsonUnquote

; #FUNCTION# ====================================================================================================================
; Name ..........: _WV2JSON_SimpleEscape
; Description ...: Internal: decode a two-character escape; anything else sets @error = 1
; Author ........: Ralle1976
; Remarks .......: Case-sensitive on purpose: \N is not \n
; ===============================================================================================================================
Func _WV2JSON_SimpleEscape($sEsc)
    If $sEsc == '"' Or $sEsc == "\" Or $sEsc == "/" Then Return $sEsc
    If $sEsc == "b" Then Return Chr(8)
    If $sEsc == "f" Then Return Chr(12)
    If $sEsc == "n" Then Return Chr(10)
    If $sEsc == "r" Then Return Chr(13)
    If $sEsc == "t" Then Return Chr(9)
    Return SetError(1, 0, "")
EndFunc   ; ==> _WV2JSON_SimpleEscape

; ===============================================================================================================================
; End of WebView2_Json.au3
; ===============================================================================================================================
