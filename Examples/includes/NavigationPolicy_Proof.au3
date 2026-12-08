#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"
#include "NavigationPolicy_Page.au3"

; #INDEX# =======================================================================================================================
; Title .........: NavigationPolicy_Proof (support file of Example_NavigationPolicy.au3)
; Description ...: The checks behind the /proof switch of the navigation policy example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_NavigationPolicy.au3 loads the demo page and hands the
; WebView2 array and the name of a function that takes one report line to
; _NavigationPolicy_RunProof.
;
; Every navigation in the checks stays offline: the only address a policy lets through
; is the generated page the example authors itself (offered by the host with
; NavigateToString), and everything else goes to an .invalid address the policy cancels
; before a connection is attempted. A canceled navigation changes nothing, so the page
; itself is the readout: the checks write a mark into it first and read the mark back
; afterwards.
;
; Two kinds of wait, and they are not interchangeable:
;   - A navigation the host started with Navigate/NavigateToString arms
;     _WebView2_WaitForNavigation: it waits for exactly that navigation, allowed or
;     canceled (a canceled one completes as a failure, error 4).
;   - A navigation the page started (a click, a script) is not armed this way; a wait
;     would read the outcome of the navigation before it. These flows settle instead:
;     a few script round trips pump the event queue until the policy has answered.
;
; A failure line names the check and the place of a difference, never the text: the
; report must not carry page content.
; ===============================================================================================================================

Global $g_iNavCount = 0
Global $g_aNavUri[8]
Global $g_aNavUser[8]
Global $g_aNavRedir[8]

; What the page read under each policy: one row for the picture, taken where the
; checks read it.
Global $g_iPolicyRows = 0
Global $g_aPolicyLabel[8]
Global $g_aPolicyValue[8]

; #FUNCTION# ====================================================================================================================
; Name ..........: _NavigationPolicy_RunProof
; Description ...: Runs every check against the loaded demo page and leaves the result on the page
; Syntax ........: _NavigationPolicy_RunProof($aWebView2, $sSink)
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _NavigationPolicy_RunProof($aWebView2, $sSink)
    $g_sProofSink = $sSink
    $g_iProofFailed = 0
    $g_iProofPassed = 0
    $g_iPolicyRows = 0

    _ProofInvalidInput($aWebView2)
    _ProofCallback($aWebView2)
    _ProofSchemeRule($aWebView2)
    _ProofOriginList($aWebView2)

    ; Both go to the page for the picture
    _ProofShowPolicies($aWebView2)
    Local $sDetail = "WebView2 " & _WebView2_GetVersion($aWebView2) & " - " & (@AutoItX64 ? "x64" : "x86")
    _WebView2_ExecuteScript($aWebView2, "markNavigation(" & $g_iProofPassed & "," & $g_iProofFailed & "," & _
            _WebView2_JsonQuote($sDetail) & ")")
    Return $g_iProofFailed
EndFunc   ; ==> _NavigationPolicy_RunProof

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofInvalidInput
; Description ...: Broken input is refused before the instance is touched
; ===============================================================================================================================
Func _ProofInvalidInput($aWebView2)
    _ProofSection("invalid input changes nothing")

    _ProofCheck("no WebView2 gives 1/1", _WebView2_SetNavigationPolicy(0), @error, @extended, False, 1, 1)
    _ProofCheck("a short array gives 1/1", _WebView2_SetNavigationPolicy(_TwoValues()), @error, @extended, _
            False, 1, 1)
    _ProofCheck("a number as policy gives 1/2", _WebView2_SetNavigationPolicy($aWebView2, 5), _
            @error, @extended, False, 1, 2)
    _ProofCheck("a text that is no address gives 1/2", _WebView2_SetNavigationPolicy($aWebView2, "not an address"), _
            @error, @extended, False, 1, 2)
    _ProofCheck("an empty list gives 1/2", _WebView2_SetNavigationPolicy($aWebView2, _NoRows()), _
            @error, @extended, False, 1, 2)
    _ProofCheck("a name with code gives 1/2", _WebView2_SetNavigationPolicy($aWebView2, "MsgBox(0)"), _
            @error, @extended, False, 1, 2)
    _ProofCheck("an undefined function gives 1/2", _WebView2_SetNavigationPolicy($aWebView2, "NoSuchNavigationFunc"), _
            @error, @extended, False, 1, 2)
    _ProofInfo("the checks below run on the policy the example installed")
EndFunc   ; ==> _ProofInvalidInput

Func _TwoValues()
    Local $a[2] = [1, 2]
    Return $a
EndFunc   ; ==> _TwoValues

Func _NoRows()
    Local $a[0]
    Return $a
EndFunc   ; ==> _NoRows

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofCallback
; Description ...: A function decides per navigation: the content load, a link, a script
;                   navigation, a host navigation, then the generated page it lets through
; ===============================================================================================================================
Func _ProofCallback($aWebView2)
    _ProofSection("a function decides per navigation")

    _ProofCheck("the callback policy is accepted", _WebView2_SetNavigationPolicy($aWebView2, "_NavForProof"), _
            @error, @extended, True, 0)
    ; A second call must not register a second event: one navigation, one callback
    _ProofCheck("a second call is accepted", _WebView2_SetNavigationPolicy($aWebView2, "_NavForProof"), _
            @error, @extended, True, 0)

    ; The content of NavigateToString travels as a data: address - measured, not
    ; assumed. The load differs from the example's first load by the trailing comment,
    ; so the runtime asks the policy again instead of skipping a repeated address.
    ; NavigateToString arms the wait: it waits for exactly this load.
    $g_iNavCount = 0
    _WebView2_NavigateToString($aWebView2, _NavigationPolicy_Html() & "<!--proof1-->")
    _ProofCheck("the demo page loads under the callback", _WebView2_WaitForNavigation($aWebView2, 15000), _
            @error, @extended, True, 0)
    _ProofCheck("one load, one callback", _ProofSame($g_iNavCount, 1), 0, 0, True, 0)
    _ProofCheck("the content load travels as a data: address", _
            _ProofSame(StringLeft($g_aNavUri[0], 5), "data:"), 0, 0, True, 0)
    _ProofCheck("the content load reports no user gesture", _ProofSame($g_aNavUser[0], False), 0, 0, True, 0)
    _ProofCheck("the page that loaded answers", _ProofSame(_StayText($aWebView2), "still here"), 0, 0, True, 0)

    ; A click on a real link. The mark makes "the page stayed" readable: no
    ; navigation survives the mark, so only a stayed page still reads it.
    _MarkSet($aWebView2, "mark1")
    $g_iNavCount = 0
    _ProofCheck("a click on a link returns", _WebView2_ClickElement($aWebView2, "#link"), _
            @error, @extended, True, 0)
    _NavSettle($aWebView2, 6)
    _ProofCheck("one request, one callback", _ProofSame($g_iNavCount, 1), 0, 0, True, 0)
    _ProofCheck("the address is the one the link asks for", _
            _ProofSame($g_aNavUri[0], "https://link-nav-proof.invalid/"), 0, 0, True, 0)
    ; Measured, not assumed: the click helper dispatches an untrusted click
    ; (isTrusted = false), but the runtime still reports it as user initiated
    _ProofCheck("a link click reports a user gesture", _ProofSame($g_aNavUser[0], True), 0, 0, True, 0)
    _ProofCheck("a fresh link click is no redirect", _ProofSame($g_aNavRedir[0], False), 0, 0, True, 0)
    _ProofCheck("the callback canceled, the mark is still there", _ProofSame(_MarkIs($aWebView2, "mark1"), True), _
            0, 0, True, 0)
    _ProofPolicy("a link click under the callback", "canceled")

    ; A script navigation, started on a delay so the settle below runs after it
    _MarkSet($aWebView2, "mark2")
    $g_iNavCount = 0
    _WebView2_ExecuteScript($aWebView2, "goJsSoon()")
    _NavSettle($aWebView2, 8)
    _ProofCheck("one more request, one more callback", _ProofSame($g_iNavCount, 1), 0, 0, True, 0)
    ; Measured on this runtime: a location.href assignment counts as user initiated
    _ProofCheck("a script navigation reports a user gesture too", _ProofSame($g_aNavUser[0], True), 0, 0, True, 0)
    _ProofCheck("the script navigation canceled, the mark is still there", _
            _ProofSame(_MarkIs($aWebView2, "mark2"), True), 0, 0, True, 0)
    _ProofPolicy("a script navigation under the callback", "canceled")

    ; The host starting a navigation itself. Navigate arms the wait, so this is the
    ; genuine end-to-end proof of a canceled navigation: the runtime completes it
    ; as a failure and the wait reports error 4.
    _MarkSet($aWebView2, "mark3")
    $g_iNavCount = 0
    _WebView2_Navigate($aWebView2, "https://host-nav-proof.invalid/h" & Random(1000, 9999, 1))
    _ProofCheck("a canceled host navigation completes as a failure", _
            _WebView2_WaitForNavigation($aWebView2, 5000), @error, @extended, False, 4, 0)
    _ProofCheck("one more request, one more callback", _ProofSame($g_iNavCount, 1), 0, 0, True, 0)
    ; Measured on this runtime: even a host navigation counts as user initiated
    _ProofCheck("a host navigation reports a user gesture too", _ProofSame($g_aNavUser[0], True), 0, 0, True, 0)
    _ProofCheck("the host navigation canceled, the mark is still there", _
            _ProofSame(_MarkIs($aWebView2, "mark3"), True), 0, 0, True, 0)
    _ProofPolicy("a host navigation under the callback", "canceled")

    ; The one address the callback lets through: the generated page, offered by the
    ; host. The demo page has no #d1, so waiting for it waits for the new page itself.
    $g_iNavCount = 0
    _WebView2_NavigateToString($aWebView2, _NavigationPolicy_AllowedHtml())
    _ProofCheck("the host offers the generated page", _WebView2_WaitForNavigation($aWebView2, 15000), _
            @error, @extended, True, 0)
    _ProofCheck("one request, one callback", _ProofSame($g_iNavCount, 1), 0, 0, True, 0)
    _ProofCheck("the offered address is a data: address", _
            _ProofSame(StringLeft($g_aNavUri[0], 5), "data:"), 0, 0, True, 0)
    _ProofCheck("the generated page replaced the demo page", _WebView2_WaitForElement($aWebView2, "#d1", 5000), _
            @error, @extended, True, 0)
    _ProofCheck("the generated page answers", _ProofSame(_DataText($aWebView2), "Allowed by the policy"), _
            0, 0, True, 0)
    _ProofPolicy("the generated page under the callback", "let through")
EndFunc   ; ==> _ProofCallback

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofSchemeRule
; Description ...: A scheme rule matches every address of its scheme, without a callback
; ===============================================================================================================================
Func _ProofSchemeRule($aWebView2)
    _ProofSection("a scheme rule decides by the scheme alone")

    _ProofCheck("the scheme rule is accepted", _WebView2_SetNavigationPolicy($aWebView2, _DataRule()), _
            @error, @extended, True, 0)

    ; An https: click is not of the data: scheme, so the rule cancels it
    _MarkSet($aWebView2, "mark4")
    $g_iNavCount = 0
    _ProofCheck("a click that tries to leave returns", _WebView2_ClickElement($aWebView2, "#go-js"), _
            @error, @extended, True, 0)
    _NavSettle($aWebView2, 8)
    _ProofCheck("the https: click canceled, the mark is still there", _ProofSame(_MarkIs($aWebView2, "mark4"), True), _
            0, 0, True, 0)
    _ProofPolicy("an https: click under the scheme rule", "canceled")

    ; The generated page is of the data: scheme, so the rule lets it through without
    ; asking any callback
    _WebView2_NavigateToString($aWebView2, _NavigationPolicy_AllowedHtml())
    _ProofCheck("the scheme rule let the generated page through", _WebView2_WaitForNavigation($aWebView2, 15000), _
            @error, @extended, True, 0)
    _ProofCheck("the fresh page answers", _ProofSame(_DataText($aWebView2), "Allowed by the policy"), _
            0, 0, True, 0)
    _ProofCheck("the list decided, the callback stayed silent", _ProofSame($g_iNavCount, 0), 0, 0, True, 0)
    _ProofPolicy("the generated page under the scheme rule", "let through")
EndFunc   ; ==> _ProofSchemeRule

; #FUNCTION# ====================================================================================================================
; Name ..........: _ProofOriginList
; Description ...: An origin entry matches its origin and nothing else: a data: address
;                   has no origin, another origin does not match
; ===============================================================================================================================
Func _ProofOriginList($aWebView2)
    _ProofSection("a list of origins decides by the origin")

    _ProofCheck("the origin list is accepted", _WebView2_SetNavigationPolicy($aWebView2, _OriginList()), _
            @error, @extended, True, 0)

    ; A data: address carries no origin, so no entry of the list matches it. The call
    ; is armed (the host makes it), so the refusal is provable end to end: the wait
    ; completes as a failure and the mark proves the page was left alone.
    _MarkSet($aWebView2, "mark5")
    $g_iNavCount = 0
    _WebView2_NavigateToString($aWebView2, _NavigationPolicy_AllowedHtml())
    _ProofCheck("the origin list refuses a data: address", _WebView2_WaitForNavigation($aWebView2, 5000), _
            @error, @extended, False, 4, 0)
    _ProofCheck("the refused page never arrived, the mark is still there", _
            _ProofSame(_MarkIs($aWebView2, "mark5"), True), 0, 0, True, 0)
    _ProofPolicy("the generated page under the origin list", "canceled")

    ; An origin that is not on the list
    _ProofCheck("a click at another origin returns", _WebView2_ClickElement($aWebView2, "#go-js"), _
            @error, @extended, True, 0)
    _NavSettle($aWebView2, 6)
    _ProofCheck("an origin that is not on the list is canceled", _
            _ProofSame(_MarkIs($aWebView2, "mark5"), True), 0, 0, True, 0)

    ; The same host under http instead of https is a different origin and does not match
    _ProofCheck("a click at an http origin returns", _WebView2_ClickElement($aWebView2, "#go-scheme"), _
            @error, @extended, True, 0)
    _NavSettle($aWebView2, 6)
    _ProofCheck("an http origin that is not on the list is canceled", _
            _ProofSame(_MarkIs($aWebView2, "mark5"), True), 0, 0, True, 0)
    _ProofCheck("the callback stayed silent under the list", _ProofSame($g_iNavCount, 0), 0, 0, True, 0)
    _ProofPolicy("addresses the origin list does not match", "canceled")
EndFunc   ; ==> _ProofOriginList

; ===============================================================================================================================
; Settle and mark. A page-started navigation is not armed into the wait, so the
; checks pump the event queue with script round trips until the policy has answered,
; and they store a mark in the page first: a window variable that no navigation
; survives, so reading it back afterwards is the proof that the page stayed.
; ===============================================================================================================================
Func _NavSettle($aWebView2, $iRounds)
    Local $i
    For $i = 1 To $iRounds
        _WebView2_ExecuteScript($aWebView2, "void 0")
        Sleep(80)
    Next
EndFunc   ; ==> _NavSettle

; _WebView2_ExecuteScript answers the JSON of the script result: a string in quotes,
; an empty one as "" when no mark is set - a fresh page
Func _MarkSet($aWebView2, $sMark)
    _WebView2_ExecuteScript($aWebView2, "window.__wv2proof='" & $sMark & "'")
EndFunc   ; ==> _MarkSet

Func _MarkIs($aWebView2, $sMark)
    Return _WebView2_ExecuteScript($aWebView2, "window.__wv2proof||''") = '"' & $sMark & '"'
EndFunc   ; ==> _MarkIs

; ===============================================================================================================================
; Small readers: what the current page answers. The value is read once per check so a
; failure line names the check, never the text.
; ===============================================================================================================================
Func _StayText($aWebView2)
    Return _WebView2_GetElementText($aWebView2, "#stay")
EndFunc   ; ==> _StayText

Func _DataText($aWebView2)
    Return _WebView2_GetElementText($aWebView2, "#d1")
EndFunc   ; ==> _DataText

Func _DataRule()
    Local $a[1] = ["data"]
    Return $a
EndFunc   ; ==> _DataRule

Func _OriginList()
    Local $a[1] = ["https://example.org"]
    Return $a
EndFunc   ; ==> _OriginList

; ===============================================================================================================================
; The rows of the picture: what each policy decided, in the order the checks set them.
; The decision itself is what the checks above proved; the rows only summarize it.
; ===============================================================================================================================
Func _ProofPolicy($sLabel, $sValue)
    If $g_iPolicyRows >= UBound($g_aPolicyLabel) Then Return
    $g_aPolicyLabel[$g_iPolicyRows] = $sLabel
    $g_aPolicyValue[$g_iPolicyRows] = $sValue
    $g_iPolicyRows += 1
EndFunc   ; ==> _ProofPolicy

; policyRows() of the page takes pairs of label and value
Func _ProofShowPolicies($aWebView2)
    Local $sRows = "", $i
    For $i = 0 To $g_iPolicyRows - 1
        If $i > 0 Then $sRows &= ","
        $sRows &= "[" & _WebView2_JsonQuote($g_aPolicyLabel[$i]) & "," & _WebView2_JsonQuote($g_aPolicyValue[$i]) & "]"
    Next
    _WebView2_ExecuteScript($aWebView2, "policyRows([" & $sRows & "])")
EndFunc   ; ==> _ProofShowPolicies

; ===============================================================================================================================
; The callback the checks register. It records every navigation and lets a data:
; address through, everything else is canceled. Recording into globals keeps the
; callback trivial - it never calls WebView2, so no check has a page to close behind it.
; ===============================================================================================================================
Func _NavForProof($sUri, $bUserInitiated, $bIsRedirected)
    If $g_iNavCount < UBound($g_aNavUri) Then
        $g_aNavUri[$g_iNavCount] = $sUri
        $g_aNavUser[$g_iNavCount] = $bUserInitiated
        $g_aNavRedir[$g_iNavCount] = $bIsRedirected
    EndIf
    $g_iNavCount += 1
    Return StringLeft($sUri, 5) = "data:"
EndFunc   ; ==> _NavForProof

; ===============================================================================================================================
; End of NavigationPolicy_Proof.au3
; ===============================================================================================================================
