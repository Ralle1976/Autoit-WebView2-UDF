#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"
#include "FrameNavigation_Page.au3"

; #INDEX# =======================================================================================================================
; Title .........: FrameNavigation_Memory (support file of Example_FrameNavigation.au3)
; Description ...: Frames and controls by the hundred: the memory check of the proof and the /soak switch
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_FrameNavigation.au3 hands the control, the window, the
; name of the function that takes a report line and the name of the function that ends
; the run to _FrameNavigation_RunSoak; the proof calls _MemoryFrames for its own check.
;
; The UDF holds a reference to a frame only while it gives the frame an event of its
; own, and gives it back at once: a frame that is removed leaves nothing behind. These
; checks look for what stays anyway.
;
; The memory of the host moves on its own, and the total of one run is no measure: a
; control that is created and closed again leaves the process about 5 KB bigger on x86
; and 9 KB on x64, with the policy and without, and now and then the allocator takes or
; returns a block of 100 KB to 1 MB - one run of fifty cycles ends 200 KB higher or
; lower than the next. A leak is different: it is in every block, in every stretch of
; cycles alike. So both checks take the value in the middle and leave the blocks of the
; allocator out: the frames over five blocks, the cycles over the five stretches of a
; run and then over three runs. Measured with a frame reference that is never released:
; 0.9 KB per frame on x64 and 0.6 KB on x86.
; ===============================================================================================================================

; The growth of the private memory of the script in KB that counts as noise
Global Const $g_iNOISE_KB = 100

; The function of the example that ends the run when a control fails
Global $g_sFrameAbort = "_Abort"

; #FUNCTION# ====================================================================================================================
; Name ..........: _FrameNavigation_RunSoak
; Description ...: The checks behind the /soak switch
; Syntax ........: _FrameNavigation_RunSoak($aWebView2, $hParent, $sSink, $sAbort)
; Parameters ....: $aWebView2 - the control whose page creates the frames
;                  $hParent    - the window a cycle creates its controls in
;                  $sSink      - name of the function that takes one report line
;                  $sAbort     - name of the function that ends the run
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _FrameNavigation_RunSoak($aWebView2, $hParent, $sSink, $sAbort)
    $g_sProofSink = $sSink
    $g_sFrameAbort = $sAbort
    $g_iProofFailed = 0
    $g_iProofPassed = 0

    _WebView2_SetFrameNavigationPolicy($aWebView2, "_MemoryAllows")
    Local $sBlocks, $iGrowth = _MemoryFrames($aWebView2, 6, 5, $sBlocks)
    _ProofInfo("memory after 300 frames created and removed, five blocks of private memory: " & $sBlocks & " KB")
    _ProofFact("300 frames created and removed do not grow the memory over the noise", $iGrowth < $g_iNOISE_KB, _
            "private memory grew by " & _MemorySigned($iGrowth) & " KB, noise up to " & $g_iNOISE_KB & " KB")

    ; Without the policy and with it, in turns: a drift over the time of the soak hits
    ; both alike
    Local $aWithout[3], $aWith[3], $sWithout = "", $sWith = "", $iRun
    For $iRun = 1 To 3
        $aWithout[$iRun - 1] = _MemoryCycles($hParent, False, "", $sWithout)
        $aWith[$iRun - 1] = _MemoryCycles($hParent, True, "_MemoryAllows", $sWith)
    Next
    Local $iWithout = _MemoryMiddle($aWithout), $iWith = _MemoryMiddle($aWith)
    _ProofInfo("50 cycles of creating and closing a control, three runs without the policy and three with it, " & _
            "every run with its five stretches of ten cycles - without: " & $sWithout & " KB; with: " & $sWith & " KB")
    _ProofFact("50 cycles of creating and closing a control: the growth with the policy is at most 100 KB above the one without", _
            $iWith - $iWithout <= $g_iNOISE_KB, "without: " & _MemorySigned($iWithout) & " KB, with: " & _MemorySigned($iWith) & " KB")
    Return $g_iProofFailed
EndFunc   ; ==> _FrameNavigation_RunSoak

; The policy of the soak: every frame may load
Func _MemoryAllows($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    Return True
EndFunc   ; ==> _MemoryAllows

; #FUNCTION# ====================================================================================================================
; Name ..........: _MemoryFrames
; Description ...: Creates and removes frames in blocks and returns the growth of the block in the middle
; Syntax ........: _MemoryFrames($aWebView2, $iRounds, $iBlocks, ByRef $sBlocks)
; Parameters ....: $iRounds  - rounds per block, ten frames per round
;                  $iBlocks  - the blocks, an odd number
;                  $sBlocks - receives the growths, signed and separated by commas
; Return values .: The growth of the private memory in KB over all blocks, read from
;                  the block in the middle
; Remarks .......: The policy of the control has to be a callback, so that every frame
;                  is asked: the rounds wait for the questions of the policy.
; ===============================================================================================================================
Func _MemoryFrames($aWebView2, $iRounds, $iBlocks, ByRef $sBlocks)
    Local $aGrowth[$iBlocks], $iBlock
    For $iBlock = 1 To $iBlocks
        Local $iBefore = _MemoryPrivate()
        _MemoryRound($aWebView2, $iRounds)
        $aGrowth[$iBlock - 1] = _MemoryPrivate() - $iBefore
        $sBlocks &= ($iBlock > 1 ? ", " : "") & _MemorySigned($aGrowth[$iBlock - 1])
    Next
    Return _MemoryMiddle($aGrowth) * $iBlocks
EndFunc   ; ==> _MemoryFrames

; Ten frames per round are created and removed. The script waits until the policy was
; asked for every one of them, so no navigation of a removed frame is left in flight.
Func _MemoryRound($aWebView2, $iRounds)
    Local $iAsked, $hWatch, $i
    For $i = 1 To $iRounds
        $iAsked = $__g_iWV2FR_Asked
        _WebView2_ExecuteScript($aWebView2, "for (var i = 0; i < 10; i++) {var f = document.createElement('iframe'); " & _
                "f.className = 'churn'; f.src = 'about:blank'; document.body.appendChild(f);}")
        $hWatch = TimerInit()
        While $__g_iWV2FR_Asked < $iAsked + 10 And TimerDiff($hWatch) < 5000
            Sleep(20)
        WEnd
        _WebView2_ExecuteScript($aWebView2, "document.querySelectorAll('.churn').forEach(function(f) {f.remove();});")
        Sleep(150)
    Next
EndFunc   ; ==> _MemoryRound

; One run: fifty times a control is created, a page with a frame is loaded and the
; control is closed, with the policy set before the page ($sCallback) or without any.
; The memory is read after every ten cycles; the growth of the run is the stretch in
; the middle, counted five times. The run is appended to $sRuns with its five stretches.
Func _MemoryCycles($hParent, $bPolicy, $sCallback, ByRef $sRuns)
    Local $iStart = _MemoryPrivate(), $aStretch[5], $i, $aControl
    For $i = 1 To 50
        $aControl = _WebView2_Create($hParent, 0, 90, 1040, 610)
        If @error Then Call($g_sFrameAbort, "a control of the soak was not created (cycle " & $i & ", error " & @error & ")")
        If $bPolicy Then
            If Not _WebView2_SetFrameNavigationPolicy($aControl, $sCallback) Then
                Call($g_sFrameAbort, "the frame policy was not accepted in the soak (cycle " & $i & ")")
            EndIf
        EndIf
        _WebView2_NavigateToString($aControl, _FrameNavigation_LateHtml())
        If @error Or Not _WebView2_WaitForNavigation($aControl, 15000) Then
            Call($g_sFrameAbort, "the page of a control of the soak did not load (cycle " & $i & ")")
        EndIf
        _WebView2_Close($aControl)
        If Mod($i, 10) = 0 Then
            Local $iNow = _MemoryPrivate()
            $aStretch[Int($i / 10) - 1] = $iNow - $iStart
            $iStart = $iNow
        EndIf
    Next
    Local $iGrowth = _MemoryMiddle($aStretch) * 5
    $sRuns &= ($sRuns = "" ? "" : " | ") & _MemorySigned($iGrowth) & " (" & $aStretch[0] & ", " & $aStretch[1] & ", " & _
            $aStretch[2] & ", " & $aStretch[3] & ", " & $aStretch[4] & ")"
    Return $iGrowth
EndFunc   ; ==> _MemoryCycles

; The number in the middle, as if they were sorted
Func _MemoryMiddle($aNumbers)
    Local $aSorted = $aNumbers, $i, $j, $iNumber
    For $i = 1 To UBound($aSorted) - 1
        $iNumber = $aSorted[$i]
        $j = $i - 1
        While $j >= 0 And $aSorted[$j] > $iNumber
            $aSorted[$j + 1] = $aSorted[$j]
            $j -= 1
        WEnd
        $aSorted[$j + 1] = $iNumber
    Next
    Return $aSorted[Int(UBound($aSorted) / 2)]
EndFunc   ; ==> _MemoryMiddle

Func _MemorySigned($iKb)
    Return ($iKb >= 0 ? "+" : "") & $iKb
EndFunc   ; ==> _MemorySigned

; The private memory of the script in KB: what it has committed. It is quieter than the
; working set, which moves with every page Windows happens to swap in or out.
Func _MemoryPrivate()
    Local $tCounters = DllStructCreate("dword cb;dword PageFaultCount;uint_ptr PeakWorkingSetSize;uint_ptr WorkingSetSize;" & _
            "uint_ptr QuotaPeakPagedPoolUsage;uint_ptr QuotaPagedPoolUsage;uint_ptr QuotaPeakNonPagedPoolUsage;" & _
            "uint_ptr QuotaNonPagedPoolUsage;uint_ptr PagefileUsage;uint_ptr PeakPagefileUsage;uint_ptr PrivateUsage")
    DllStructSetData($tCounters, "cb", DllStructGetSize($tCounters))
    Local $aProcess = DllCall("kernel32.dll", "handle", "GetCurrentProcess")
    Local $aResult = DllCall("psapi.dll", "bool", "GetProcessMemoryInfo", "handle", $aProcess[0], _
            "struct*", $tCounters, "dword", DllStructGetSize($tCounters))
    If @error Or Not $aResult[0] Then Call($g_sFrameAbort, "the memory of the script cannot be read (error " & @error & ")")
    Return Int(DllStructGetData($tCounters, "PrivateUsage") / 1024)
EndFunc   ; ==> _MemoryPrivate

; ===============================================================================================================================
; End of FrameNavigation_Memory.au3
; ===============================================================================================================================
