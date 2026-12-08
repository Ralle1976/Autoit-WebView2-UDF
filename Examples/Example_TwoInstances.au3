#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"
#include "includes\TwoInstances_Live.au3"
#include "includes\TwoInstances_Proof.au3"
#include "includes\TwoInstances_Picture.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Two Instances Example
; AutoIt Version: 3.3.16.1+
; Description ...: Two WebView2 controls in one window and one process. The page on
;                  the left acts, the readout on the right shows what the host received
;                  from both. Every instance has its own callbacks; this example gives
;                  both the same three functions, the pages tag their messages and
;                  every event is counted once.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_TwoInstances.au3
;   AutoIt3_x64.exe Example_TwoInstances.au3 /proof [output-directory]
;   AutoIt3_x64.exe Example_TwoInstances.au3 /nohelper [/proof [output-directory]]
;
; Without /proof "Run one round" goes through six steps, and the buttons of the left
; page work too: every event becomes one row on the readout (the path is in
; includes\TwoInstances_Live.au3). With /proof the checks in includes\TwoInstances_Proof.au3
; run: report.txt and twoinstances.png go to the output directory
; (%TEMP%\wv2-two-instances unless given) and the exit code is the number of failed
; checks, 1 when more than 255, 2 when the example could not start or write its
; report. /nohelper keeps the UDF from loading WebView2Helper.dll: every handler is
; then an AutoIt callback.
;
; Callbacks, the completion of a navigation and the message queue belong to the
; instance: two instances can navigate at the same time, each can call a function of
; its own (the checks show it in includes\TwoInstances_OwnCallbacks.au3), and a poll
; returns the messages of the instance it is given. Both instances get the same
; three functions here all the same, because one function for one kind of event is
; what a script usually wants; the pages tag their messages, and the navigation
; callback reads the instance from the step that navigated. What belongs to the
; process is the dialog policy of _WebView2_SetScriptDialogCallback(): the last
; policy set wins for every instance.
; ===============================================================================================================================

Global $g_bProof = False
Global $g_sOutDir = @TempDir & "\wv2-two-instances"
Global $iArg
For $iArg = 1 To $CmdLine[0]
    Switch $CmdLine[$iArg]
        Case "/proof"
            $g_bProof = True
            ; The directory follows the switch, unless the next argument is a switch too
            If $iArg < $CmdLine[0] And StringLeft($CmdLine[$iArg + 1], 1) <> "/" Then $g_sOutDir = $CmdLine[$iArg + 1]
        Case "/nohelper"
            $WV2_USE_HELPER_DLL = False
    EndSwitch
Next
Global $g_iFailed = 0
Global $g_hMainGUI = 0
Global $sStuck = ""
Global $g_idRail[4]
Global $g_iRailColor[4] = [0x93A3BA, 0x93A3BA, 0x93A3BA, 0x93A3BA]

DirCreate($g_sOutDir)
Global $g_hReport = FileOpen($g_sOutDir & "\report.txt", 2)
_Report("WebView2 two instances - " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
; The proof is the report: without it a run would pass and leave nothing to read
If $g_bProof And $g_hReport = -1 Then _Abort("report.txt cannot be written into " & $g_sOutDir)
If Not _WebView2_IsRuntimeInstalled() Then _Abort("the WebView2 Runtime is not installed")
If Not _WebView2_GetLoaderDll() Then _Abort("WebView2Loader.dll was not found - run bin\extract_dll.bat")

; --- The window: a status rail with four lines, then the two instances -----------
$g_hMainGUI = GUICreate("WebView2 Two Instances Example - Ralle1976", 1040, 700)
GUISetBkColor(0x16202E)
Global $i
For $i = 0 To 3
    $g_idRail[$i] = GUICtrlCreateLabel("", 14, 8 + 20 * $i, 680, 18)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")
    GUICtrlSetColor(-1, 0x93A3BA)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
Next
Global $g_idRound = GUICtrlCreateButton("Run one round", 820, 12, 200, 28)
Global $g_idChecks = GUICtrlCreateButton("Run the checks", 820, 48, 200, 28)
If $g_bProof Then
    GUICtrlSetState($g_idRound, $GUI_HIDE)
    GUICtrlSetState($g_idChecks, $GUI_HIDE)
EndIf
GUISetState(@SW_SHOW, $g_hMainGUI)

; --- Two instances side by side, a hairline between them -----------------------
$g_aLeft = _WebView2_Create($g_hMainGUI, 0, 90, 620, 610)
If @error Then _Abort("the left WebView2 control was not created (error " & @error & ")")
GUICtrlCreateLabel("", 620, 90, 1, 610)
GUICtrlSetBkColor(-1, 0x2F4258)
$g_aRight = _WebView2_Create($g_hMainGUI, 621, 90, 419, 610)
If @error Then _Abort("the right WebView2 control was not created (error " & @error & ")")
If $WV2_USE_HELPER_DLL Then
    _Report("INFO helper DLL " & ($__g_hWV2_HelperDll <> 0 ? "loaded" : "not found: the UDF runs in fallback mode"))
Else
    _Report("INFO helper DLL off (/nohelper)")
    If $g_bProof Then _Check("the helper DLL stays unloaded with /nohelper", $__g_hWV2_HelperDll = 0, "")
EndIf

; --- The same three functions on both instances, each set on the instance it serves
; The dialog policy comes before the first navigation: the runtime reads the setting
; when it creates a document.
_Install($g_aLeft)
If @error Then _Abort("the callbacks were not accepted for the left instance (error " & @error & "/" & @extended & ")")
_Install($g_aRight)
If @error Then _Abort("the callbacks were not accepted for the right instance (error " & @error & "/" & @extended & ")")

; --- The pages: the readout first, so it shows the first navigation of the workbench
_Rail("Loading both pages.", 0xE8EAF0)
If _TwoInstances_Go("right") <> "" Then _Abort("the right page did not load")
If _TwoInstances_Go("left") <> "" Then _Abort("the left page did not load")
_TwoInstances_Flush()
_TwoInstances_ShowNote($g_aRight, "two instances in one process", "WebView2 " & _WebView2_GetVersion($g_aRight))
_Rail("Both pages loaded. Every event is counted once.", 0xE8EAF0)

; --- The steps ----------------------------------------------------------------
If $g_bProof Then
    ; The picture is part of the proof: the result line comes after its two checks,
    ; so it counts every failure the exit code counts
    _RunChecks()
    _Capture()
    _Result()
Else
    Global $idMsg
    While 1
        $idMsg = GUIGetMsg()
        Switch $idMsg
            Case $GUI_EVENT_CLOSE
                ExitLoop
            Case $g_idRound
                $sStuck = _TwoInstances_Round("_Rail")
                If $sStuck <> "" Then _Abort("the " & $sStuck & " page did not load")
            Case $g_idChecks
                _RunChecks()
                _Result()
        EndSwitch
        _TwoInstances_Flush()
        Sleep(20)
    WEnd
EndIf
_Quit()

; ===============================================================================================================================
; Wiring: the callbacks of the two instances, the checks and the picture
; ===============================================================================================================================

Func _Install($aWebView2)
    _WebView2_SetNavigationCallback($aWebView2, "_OnNavigation")
    If @error Then Return SetError(1, @error, False)
    _WebView2_SetMessageCallback($aWebView2, "_OnMessage")
    If @error Then Return SetError(2, @error, False)
    _WebView2_SetScriptDialogCallback($aWebView2, "_OnDialog")
    If @error Then Return SetError(3, @error, False)
    Return True
EndFunc   ; ==> _Install

Func _RunChecks()
    ; The picture of the checks replaces the live rows; the checks count for themselves
    $g_iRows = 0
    $g_iFailed = _TwoInstances_RunProof($g_aLeft, $g_aRight, "_ProofReport", $g_hMainGUI)
    $g_iPending = 0
    _TwoInstances_ShowRows($g_aRight, 0, True)
    _TwoInstances_ShowResult($g_aRight, $g_iProofPassed, $g_iProofFailed)
EndFunc   ; ==> _RunChecks

Func _Capture()
    ; The picture shows both pages as the checks leave them
    Sleep(300)
    Local $sPngPath = $g_sOutDir & "\twoinstances.png"
    _TwoInstances_Picture($g_aLeft, $g_aRight, $g_sOutDir)
    Local $iError = @error
    _Check("twoinstances.png written", ($iError = 0) And (FileGetSize($sPngPath) > 0), _
            "error " & $iError & ", " & FileGetSize($sPngPath) & " bytes")
    _Check("PNG magic bytes", _FileMagic($sPngPath) = "89504E47", _FileMagic($sPngPath))
EndFunc   ; ==> _Capture

; ===============================================================================================================================
; Report, rail and exit
; ===============================================================================================================================

Func _Result()
    Local $sResult
    If $g_iFailed = 0 Then
        $sResult = "RESULT: ALL CHECKS PASSED"
    Else
        $sResult = "RESULT: " & $g_iFailed & " CHECK(S) FAILED"
    EndIf
    _Report($sResult)
    If $g_iFailed = 0 Then
        _Rail($sResult, 0x4ADE80)
    Else
        _Rail($sResult, 0xFCA5A5)
    EndIf
EndFunc   ; ==> _Result

; Every report line of the checks passes through here
Func _ProofReport($sLine)
    _Report($sLine)
    ; PASS lines would scroll the rail too fast to read: groups, measurements and failures stay
    If StringLeft($sLine, 4) = "PASS" Then Return
    If StringLeft($sLine, 4) = "FAIL" Then
        _Rail($sLine, 0xFCA5A5)
    Else
        _Rail($sLine, 0xE8EAF0)
    EndIf
EndFunc   ; ==> _ProofReport

Func _Check($sName, $bOk, $sDetail)
    If $bOk Then
        _Report("PASS " & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
    Else
        $g_iFailed += 1
        _Report("FAIL " & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
    EndIf
EndFunc   ; ==> _Check

Func _Report($sLine)
    ConsoleWrite($sLine & @CRLF)
    If $g_hReport <> -1 Then FileWriteLine($g_hReport, $sLine)
EndFunc   ; ==> _Report

; The newest step is always the bottom line of the rail
Func _Rail($sLine, $iColor = 0x93A3BA)
    Local $i
    For $i = 0 To 2
        GUICtrlSetData($g_idRail[$i], GUICtrlRead($g_idRail[$i + 1]))
        GUICtrlSetColor($g_idRail[$i], $g_iRailColor[$i + 1])
        $g_iRailColor[$i] = $g_iRailColor[$i + 1]
    Next
    GUICtrlSetData($g_idRail[3], $sLine)
    GUICtrlSetColor($g_idRail[3], $iColor)
    $g_iRailColor[3] = $iColor
EndFunc   ; ==> _Rail

Func _FileMagic($sPath)
    Local $hFile = FileOpen($sPath, 16)
    If $hFile = -1 Then Return ""
    Local $bHead = FileRead($hFile, 4)
    FileClose($hFile)
    Return Hex($bHead)
EndFunc   ; ==> _FileMagic

Func _Abort($sWhy)
    _Report("FAIL start - " & $sWhy)
    _Report("RESULT: START FAILED")
    If Not $g_bProof Then MsgBox(0x10, "WebView2 Two Instances Example", $sWhy)
    If $g_hMainGUI <> 0 Then GUIDelete($g_hMainGUI)
    If $g_hReport <> -1 Then FileClose($g_hReport)
    Exit 2
EndFunc   ; ==> _Abort

Func _Quit()
    If IsArray($g_aLeft) Then _WebView2_Close($g_aLeft)
    If IsArray($g_aRight) Then _WebView2_Close($g_aRight)
    GUIDelete($g_hMainGUI)
    If $g_hReport <> -1 Then FileClose($g_hReport)
    ; An exit code on Windows is cut to 8 bits: 256 failed checks would read as none
    If $g_iFailed > 255 Then Exit 1
    Exit $g_iFailed
EndFunc   ; ==> _Quit

; ===============================================================================================================================
; End of Example_TwoInstances.au3
; ===============================================================================================================================
