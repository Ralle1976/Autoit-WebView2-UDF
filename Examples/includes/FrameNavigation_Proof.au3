#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"
#include "FrameNavigation_Page.au3"
#include "FrameNavigation_Memory.au3"

; #INDEX# =======================================================================================================================
; Title .........: FrameNavigation_Proof (support file of Example_FrameNavigation.au3)
; Description ...: The checks behind the /proof switch of the frame navigation example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_FrameNavigation.au3 loads the demo page and hands the
; first control, the window, the name of the function that takes a report line and the
; name of the function that ends the run to _FrameNavigation_RunProof.
;
; Three controls, because a policy can stand at three points of the life of a frame:
;   the first   - its policy stood before the page: every frame has an event of its own
;   the second  - the policy came after the page: the frame has none, the wide event decides
;   the third   - a mixed document: a frame from before the policy call and one created after
; The console lines of the UDF are counted in $__g_iWV2FR_Lines, so every check counts
; from the moment its own step begins.
;
; The name of a frame is page content: a report line says "equal" or "different" and
; never the name itself.
; ===============================================================================================================================

; What the callbacks of the checks saw
Global $g_iSeenCount = 0          ; the calls of the callback a step counts
Global $g_sSeenUri = ""
Global $g_sSeenName = "<not asked>"
Global $g_iLinesFirst = 0         ; console lines the first control got
; How the console line of a frame without an event of its own begins (the UDF writes it)
Global Const $g_sUNSEEN = "A frame was canceled"

; #FUNCTION# ====================================================================================================================
; Name ..........: _FrameNavigation_RunProof
; Description ...: Runs the checks of /proof on the first control and two more of its own
; Syntax ........: _FrameNavigation_RunProof($aWebView2, $hParent, $sSink, $sAbort)
; Parameters ....: $aWebView2 - the control whose page is loaded, with the policy installed
;                  $hParent    - the window the second and the third control are created in
;                  $sSink      - name of the function that takes one report line
;                  $sAbort     - name of the function that ends the run
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _FrameNavigation_RunProof($aWebView2, $hParent, $sSink, $sAbort)
    $g_sProofSink = $sSink
    $g_sFrameAbort = $sAbort
    $g_iProofFailed = 0
    $g_iProofPassed = 0

    _ProofFirstControl($aWebView2)
    _ProofLateCall($hParent)
    _ProofMixed($hParent)

    ; Frames created and removed: the reference the UDF takes at the creation goes back
    ; at once, so the memory of the script does not grow with them
    _WebView2_SetFrameNavigationPolicy($aWebView2, "_FrameDecides")
    Local $sBlocks, $iGrowth = _MemoryFrames($aWebView2, 4, 5, $sBlocks)
    _ProofInfo("memory after 200 frames created and removed, five blocks of private memory: " & $sBlocks & " KB")
    _ProofFact("200 frames created and removed do not grow the memory over the noise", $iGrowth < $g_iNOISE_KB, _
            "private memory grew by " & _MemorySigned($iGrowth) & " KB, noise up to " & $g_iNOISE_KB & " KB")

    _ProofFact("the wide event comes before the event of the frame", _
            $__g_iWV2FR_WideFirst > 0 And $__g_iWV2FR_WideFirst = $__g_iWV2FR_Asked, _
            $__g_iWV2FR_WideFirst & " of " & $__g_iWV2FR_Asked & " frame navigations found the mark of the wide event")

    ; The page shows what was measured, so the picture carries the numbers. The two
    ; checks of the capture follow in the script; they cannot be in it.
    Local $sReadout = "allowed: frame-loaded | denied: no message | other scheme: canceled | " & _
            "top-level policy: " & $__g_vWV2NAV_Policy & " | checks passed: " & $g_iProofPassed & ", failed: " & $g_iProofFailed
    _WebView2_ExecuteScript($aWebView2, "document.getElementById('readout').textContent = " & _WebView2_JsonQuote($sReadout))
    Return $g_iProofFailed
EndFunc   ; ==> _FrameNavigation_RunProof

; ===============================================================================================================================
; The checks of the first control: the policy stands before its first navigation
; ===============================================================================================================================
Func _ProofFirstControl($aWebView2)
    Local $sFrameData = _FrameNavigation_FrameData()

    ; 1. the event is registered and the page itself is untouched by the frame policy
    _ProofFact("the frame policy is installed", _WebView2_SetFrameNavigationPolicy($aWebView2, "_FrameDecides"))
    _ProofFact("the page is still readable", _WebView2_GetElementText($aWebView2, "#status") <> "")

    ; 2. allow: the frame navigates and the page reports it
    _WebView2_SetFrameNavigationPolicy($aWebView2, "allow")
    Local $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 3000)
    _ProofFact("an allowed frame navigation loads", $sMessage = "frame-loaded", $sMessage)

    ; 3. deny: the same navigation is canceled, the frame never loads
    _WebView2_SetFrameNavigationPolicy($aWebView2, "deny")
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 1500)
    _ProofFact("a denied frame navigation does not load", $sMessage = "", $sMessage)

    ; 4. the top-level document is not touched by the frame policy
    _WebView2_NavigateToString($aWebView2, _FrameNavigation_Html())
    _WebView2_WaitForNavigation($aWebView2, 15000)
    _ProofFact("the top-level document navigates under a deny frame policy", @error = 0)
    _ProofFact("the page is loaded again", _WebView2_GetElementText($aWebView2, "#status") <> "")

    ; 5. an allow-list: the scheme rule lets the data: frame through, another scheme does not
    Local $aAllowed[1] = ["data"]
    _WebView2_SetFrameNavigationPolicy($aWebView2, $aAllowed)
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 3000)
    _ProofFact("a scheme rule lets the frame through", $sMessage = "frame-loaded", $sMessage)
    $sMessage = _ProofAsk($aWebView2, "https://frame-proof.invalid/x", "#f1", 1200)
    _ProofFact("an address of another scheme is canceled", $sMessage = "", $sMessage)

    ; 6. the callback decides per navigation
    $g_iSeenCount = 0
    $g_sSeenUri = ""
    _WebView2_SetFrameNavigationPolicy($aWebView2, "_FrameDecides")
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 3000)
    _ProofFact("a callback that allows data: loads the frame", $sMessage = "frame-loaded", $sMessage)
    _ProofFact("the callback saw the frame navigation", $g_iSeenCount >= 1, $g_iSeenCount & " event(s)")
    _ProofFact("the callback saw the address", StringLeft($g_sSeenUri, 5) = "data:", _
            "data: " & _ProofYes(StringLeft($g_sSeenUri, 5) = "data:") & ", " & StringLen($g_sSeenUri) & " characters")

    ; A callback that refuses the same address cancels it - one with three parameters
    $g_iSeenCount = 0
    _WebView2_SetFrameNavigationPolicy($aWebView2, "_RefuseFrame")
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 1500)
    _ProofFact("a callback that refuses cancels the frame navigation", $sMessage = "", $sMessage)
    _ProofFact("the refusing callback was asked", $g_iSeenCount >= 1, $g_iSeenCount & " event(s)")

    ; 7. the policy of the top-level document stays a value of its own
    _ProofFact("the top-level policy was never touched", $__g_vWV2NAV_Policy = "allow", $__g_vWV2NAV_Policy)

    ; 8. the state the picture shows: the frame is loaded under the allowing callback
    $g_iSeenCount = 0
    _WebView2_SetFrameNavigationPolicy($aWebView2, "_FrameDecides")
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 3000)
    _ProofFact("the frame of the picture is loaded", $sMessage = "frame-loaded", $sMessage)

    ; 9. the name of the frame goes to the callback, which decides by it
    _WebView2_SetFrameNavigationPolicy($aWebView2, "_AllowNamed")
    $g_sSeenName = "<not asked>"
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f1", 3000)
    _ProofFact("the named frame is allowed by the callback decision and the callback gets its name character for character", _
            $sMessage = "frame-loaded" And $g_sSeenName == $g_sFrameName, _
            "loaded: " & _ProofYes($sMessage = "frame-loaded") & ", name: " & ($g_sSeenName == $g_sFrameName ? "equal" : "different"))
    $sMessage = _ProofAsk($aWebView2, $sFrameData, "#f2", 1500)
    _ProofFact("the nameless frame is canceled", $sMessage = "" And $g_sSeenName == "", _
            "message: " & ($sMessage = "" ? "none" : "one") & ", name seen: " & ($g_sSeenName == "" ? "empty" : "not empty"))

    ; 10. the name is no identity: two frames of the same name both load
    _WebView2_SetFrameNavigationPolicy($aWebView2, "_AllowTwin")
    Local $iLoaded = _ProofTwins($aWebView2, $sFrameData)
    _ProofFact("two frames of the same name both load", $iLoaded = 2, $iLoaded & " of 2 loaded")

    ; The first control got one line so far: the one for the callback of step 6
    $g_iLinesFirst = $__g_iWV2FR_Lines
EndFunc   ; ==> _ProofFirstControl

; ===============================================================================================================================
; The checks of a control that got its policy after its page had loaded: its frame has
; no event of its own, the wide event decides it
; ===============================================================================================================================
Func _ProofLateCall($hParent)
    Local $sFrameData = _FrameNavigation_FrameData()
    Local $aLate = _ProofSecond($hParent)

    _WebView2_SetFrameNavigationPolicy($aLate, "deny")
    If @error Then Call($g_sFrameAbort, "the frame policy was not accepted by the second control (error " & @error & "/" & @extended & ")")
    Local $sMessage = _ProofAsk($aLate, $sFrameData, "#old", 1500)
    _ProofFact("a ""deny"" policy called after the load cancels the next navigation of an existing frame", $sMessage = "", $sMessage)

    ; A callback cannot see such a frame: the wide event cancels it and says so once
    $g_iSeenCount = 0
    Local $iLines = $__g_iWV2FR_Lines
    _WebView2_SetFrameNavigationPolicy($aLate, "_FrameDecides")
    $sMessage = _ProofAsk($aLate, $sFrameData, "#old", 1500)
    _ProofInfo("console line of the second control: " & $__g_sWV2FR_LastLine)
    _ProofFact("a callback policy called after the load cancels the existing frame and exactly one console line without page content says so", _
            $sMessage = "" And $g_iSeenCount = 0 And $__g_iWV2FR_Lines = $iLines + 1 And _ProofUnseenLine(), _
            "canceled: " & _ProofYes($sMessage = "") & ", callback asked: " & $g_iSeenCount & _
            ", lines: " & ($__g_iWV2FR_Lines - $iLines) & ", without page content: " & _ProofYes(_ProofUnseenLine()))

    ; A reload creates the frame after the call: the callback decides, and no line comes
    $g_iSeenCount = 0
    $g_sSeenName = "<not asked>"
    $iLines = $__g_iWV2FR_Lines
    _WebView2_NavigateToString($aLate, _FrameNavigation_LateHtml())
    _WebView2_WaitForNavigation($aLate, 15000)
    $sMessage = _ProofAsk($aLate, $sFrameData, "#old", 3000)
    _ProofFact("after a reload the callback decides with the name and no second line comes", _
            $sMessage = "frame-loaded" And $g_sSeenName == "late-frame" And $__g_iWV2FR_Lines = $iLines, _
            "loaded: " & _ProofYes($sMessage = "frame-loaded") & ", name: " & ($g_sSeenName == "late-frame" ? "seen" : "not seen") & _
            ", lines: " & ($__g_iWV2FR_Lines - $iLines))
    _WebView2_Close($aLate)
EndFunc   ; ==> _ProofLateCall

; ===============================================================================================================================
; The checks of a mixed document: a frame from before the policy call and one created
; after it
; ===============================================================================================================================
Func _ProofMixed($hParent)
    Local $sFrameData = _FrameNavigation_FrameData()
    Local $aMixed = _ProofSecond($hParent)

    _WebView2_SetFrameNavigationPolicy($aMixed, "_FrameDecides")
    If @error Then Call($g_sFrameAbort, "the frame policy was not accepted by the third control (error " & @error & "/" & @extended & ")")
    _WebView2_ExecuteScript($aMixed, "document.getElementById('bed').insertAdjacentHTML('beforeend', " & _
            _WebView2_JsonQuote('<iframe id="new" name="new-frame" src="about:blank"></iframe>') & ");")
    Local $sThere = _WebView2_ExecuteScript($aMixed, "!!document.getElementById('new')")

    Local $iLines = $__g_iWV2FR_Lines
    Local $sNew = _ProofAsk($aMixed, $sFrameData, "#new", 3000)
    Local $sOld = _ProofAsk($aMixed, $sFrameData, "#old", 1500)
    Local $bHeld = ($__g_iWV2FR_Lines = $iLines)
    Local $sAgain = _ProofAsk($aMixed, $sFrameData, "#new", 3000)
    Local $bSaid = ($__g_iWV2FR_Lines = $iLines + 1) And _ProofUnseenLine()
    _ProofInfo("console line of the third control: " & $__g_sWV2FR_LastLine)
    _ProofFact("the mixed document: the new frame loads by the decision of the callback, the old one is canceled, the line comes with the next wide event", _
            $sThere = "true" And $sNew = "frame-loaded" And $sOld = "" And $bHeld And $sAgain = "frame-loaded" And $bSaid, _
            "new frame there: " & _ProofYes($sThere = "true") & ", new loaded: " & _ProofYes($sNew = "frame-loaded") & _
            ", old canceled: " & _ProofYes($sOld = "") & ", line held: " & _ProofYes($bHeld) & ", line then: " & _ProofYes($bSaid))

    ; A callback with three parameters runs and decides; its line comes once per instance
    $g_iSeenCount = 0
    $iLines = $__g_iWV2FR_Lines
    _WebView2_SetFrameNavigationPolicy($aMixed, "_RefuseFrame")
    $sNew = _ProofAsk($aMixed, $sFrameData, "#new", 1500)
    $sAgain = _ProofAsk($aMixed, $sFrameData, "#new", 1500)
    _ProofInfo("console line of the third control: " & $__g_sWV2FR_LastLine)
    _ProofFact("a callback with three parameters runs and decides; one console line per instance", _
            $sNew = "" And $sAgain = "" And $g_iSeenCount >= 2 And $__g_iWV2FR_Lines = $iLines + 1 And $g_iLinesFirst = 1, _
            "asked: " & $g_iSeenCount & ", canceled: " & _ProofYes($sNew = "" And $sAgain = "") & _
            ", lines: first control " & $g_iLinesFirst & ", third control " & ($__g_iWV2FR_Lines - $iLines) & " after two navigations")
    _WebView2_Close($aMixed)
EndFunc   ; ==> _ProofMixed

; ===============================================================================================================================
; The helpers of the checks
; ===============================================================================================================================
; Asks a frame to navigate and tells what the page posted: "" when nothing came in time
Func _ProofAsk($aWebView2, $sUri, $sFrameId, $iTimeout)
    _FrameNavigation_Drain($aWebView2)
    _FrameNavigation_Ask($aWebView2, $sUri, $sFrameId)
    Return _FrameNavigation_Answer($aWebView2, $iTimeout)
EndFunc   ; ==> _ProofAsk

; Asks both frames of the same name and counts the ones that loaded
Func _ProofTwins($aWebView2, $sUri)
    _FrameNavigation_Drain($aWebView2)
    _FrameNavigation_Ask($aWebView2, $sUri, "#f3")
    _FrameNavigation_Ask($aWebView2, $sUri, "#f4")
    Local $hTimer = TimerInit(), $iLoaded = 0
    While $iLoaded < 2 And TimerDiff($hTimer) < 3000
        Local $sMessage = _WebView2_PollWebMessage($aWebView2)
        If Not @error And $sMessage = "frame-loaded" Then $iLoaded += 1
        Sleep(20)
    WEnd
    Return $iLoaded
EndFunc   ; ==> _ProofTwins

; True when the last line the UDF wrote is the one of the frame it could not see, and
; that line names neither the address nor the name of a frame
Func _ProofUnseenLine()
    Local $sLine = $__g_sWV2FR_LastLine
    Return StringLeft($sLine, StringLen($g_sUNSEEN)) = $g_sUNSEEN And StringInStr($sLine, "data:") = 0 And StringInStr($sLine, "-frame") = 0
EndFunc   ; ==> _ProofUnseenLine

Func _ProofYes($b)
    Return $b ? "yes" : "no"
EndFunc   ; ==> _ProofYes

; A control of its own, loaded before any policy is set. It lies over the first one,
; which keeps working underneath - the picture is taken from the page, not from the screen.
Func _ProofSecond($hParent)
    Local $aWebView2 = _WebView2_Create($hParent, 0, 90, 1040, 610)
    If @error Then Call($g_sFrameAbort, "a second WebView2 control was not created (error " & @error & ")")
    _WebView2_NavigateToString($aWebView2, _FrameNavigation_LateHtml())
    If @error Or Not _WebView2_WaitForNavigation($aWebView2, 15000) Then Call($g_sFrameAbort, "the page of the second control did not load")
    Return $aWebView2
EndFunc   ; ==> _ProofSecond

; ===============================================================================================================================
; The callbacks of the checks. They run while the frame waits: record and decide.
; ===============================================================================================================================
Func _FrameDecides($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    $g_sSeenUri = $sUri
    $g_sSeenName = $sFrameName
    $g_iSeenCount += 1
    Return StringLeft($sUri, 5) = "data:"
EndFunc   ; ==> _FrameDecides

; Lets one frame load: the one that carries the name of the page, character for character
Func _AllowNamed($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    $g_sSeenName = $sFrameName
    Return $sFrameName == $g_sFrameName
EndFunc   ; ==> _AllowNamed

Func _AllowTwin($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    Return $sFrameName == "twin"
EndFunc   ; ==> _AllowTwin

; A callback from before the fourth parameter existed: it refuses every frame navigation
Func _RefuseFrame($sUri, $bUserInitiated, $bIsRedirected)
    $g_iSeenCount += 1
    Return False
EndFunc   ; ==> _RefuseFrame

; ===============================================================================================================================
; End of FrameNavigation_Proof.au3
; ===============================================================================================================================
