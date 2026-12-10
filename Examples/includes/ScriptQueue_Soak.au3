#include-once
#include "..\..\Include\WebView2_Native.au3"
#include "PageInteraction_ProofKit.au3"
#include "ScriptQueue_Proof.au3"

; #INDEX# =======================================================================================================================
; Title .........: ScriptQueue_Soak (support file of Example_ScriptQueue.au3)
; Description ...: The soak behind the /soak switch of the script queue example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_ScriptQueue.au3 loads the demo page and hands the
; control, the name of the function that takes a report line and the name of the
; function that writes the rail to _ScriptQueue_RunSoak. The counter of the open
; requests and the rail come from ScriptQueue_Proof.au3.
; ===============================================================================================================================

Global $g_iSoakCalls = 0

; #FUNCTION# ====================================================================================================================
; Name ..........: _ScriptQueue_RunSoak
; Description ...: Places 12 000 asynchronous calls in blocks and measures time and memory
; Syntax ........: _ScriptQueue_RunSoak($aWebView2, $sSink, $sRail)
; Return values .: The number of failed checks
; ===============================================================================================================================
Func _ScriptQueue_RunSoak($aWebView2, $sSink, $sRail)
    $g_sProofSink = $sSink
    $g_sQueueRail = $sRail
    $g_iProofFailed = 0
    $g_iProofPassed = 0

    Local Const $iBlocks = 24, $iCalls = 500
    Local $aBlockMs[$iBlocks], $sBlocks = ""
    Local $iMemoryBefore = _WorkingSet()
    Local $hTimer, $hWatch, $iBlock, $i
    For $iBlock = 0 To $iBlocks - 1
        $hTimer = TimerInit()
        For $i = 1 To $iCalls
            _WebView2_ExecuteScriptAsync($aWebView2, $i & " + 1", "_OnSoakAnswer")
        Next
        ; Sleep pumps the messages until the last answer of the block has arrived
        $hWatch = TimerInit()
        While _Open() > 0 And TimerDiff($hWatch) < 30000
            Sleep(10)
        WEnd
        $aBlockMs[$iBlock] = TimerDiff($hTimer)
        $sBlocks &= StringFormat("%.2f ", $aBlockMs[$iBlock] / $iCalls)
        _QueueRail("Block " & ($iBlock + 1) & " of " & $iBlocks & ": " & StringFormat("%.2f", $aBlockMs[$iBlock] / $iCalls) & " ms per call")
    Next
    Local $iMemoryAfter = _WorkingSet()

    _ProofFact("the soak placed 12 000 asynchronous calls in 24 blocks and every callback ran once", _
            $g_iSoakCalls = $iBlocks * $iCalls And _Open() = 0, $g_iSoakCalls & " callbacks, " & _Open() & " open")
    _ProofFact("the time per call in the last block is at most twice the time in the first", _
            $aBlockMs[$iBlocks - 1] <= 2 * $aBlockMs[0], _
            "first " & StringFormat("%.2f", $aBlockMs[0] / $iCalls) & " ms, last " & StringFormat("%.2f", $aBlockMs[$iBlocks - 1] / $iCalls) & " ms")
    _ProofInfo("ms per call, block by block: " & $sBlocks)
    _ProofInfo("working set of the script: " & $iMemoryBefore & " KB before the first block, " & $iMemoryAfter & _
            " KB after the last one - grew by " & ($iMemoryAfter - $iMemoryBefore) & " KB")
    Return $g_iProofFailed
EndFunc   ; ==> _ScriptQueue_RunSoak

; The working set of the script in KB. ProcessGetStats reports bytes (measured on the
; runtime, x64 and x86).
Func _WorkingSet()
    Local $aStats = ProcessGetStats()
    Return Int($aStats[0] / 1024)
EndFunc   ; ==> _WorkingSet

Func _OnSoakAnswer($sResult, $bSuccess)
    $g_iSoakCalls += 1
EndFunc   ; ==> _OnSoakAnswer

; ===============================================================================================================================
; End of ScriptQueue_Soak.au3
; ===============================================================================================================================
