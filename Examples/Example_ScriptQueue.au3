#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"
#include "includes\ScriptQueue_Proof.au3"
#include "includes\ScriptQueue_Soak.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Script Queue Example
; AutoIt Version: 3.3.16.1+
; Description ...: Every ExecuteScript call gets its own completion handler and its own
;                  request. A script that runs out of time answers late into its own
;                  request and can never become the result of the next call. A waiting
;                  call from inside a callback is refused at once.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_ScriptQueue.au3
;   Example_ScriptQueue.au3 /proof [output-directory]
;   Example_ScriptQueue.au3 /soak
;
; Without /proof a button starts a script that runs longer than its timeout and shows
; what the next call answers. With /proof the checks in includes\ScriptQueue_Proof.au3
; run the same case and measure it: report.txt and scriptqueue.png go to the output
; directory (%TEMP%\wv2-scriptqueue unless given) and the exit code is the number of
; failed checks, 1 when more than 255. With /soak the blocks of
; includes\ScriptQueue_Soak.au3 place 12 000 asynchronous calls, and the report says
; what a call cost in the first and in the last block and by how much the working set
; of the script grew.
; ===============================================================================================================================

Global $g_bProof = False
Global $g_bSoak = ($CmdLine[0] >= 1 And $CmdLine[1] = "/soak")
Global $g_sOutDir = @TempDir & "\wv2-scriptqueue"
If $CmdLine[0] >= 1 And $CmdLine[1] = "/proof" Then
    $g_bProof = True
    If $CmdLine[0] >= 2 Then $g_sOutDir = $CmdLine[2]
EndIf
Global $g_iFailed = 0
Global $g_hMainGUI = 0
Global $g_aWebView2 = 0
Global $g_idRail[4]
Global $g_iRailColor[4] = [0x93A3BA, 0x93A3BA, 0x93A3BA, 0x93A3BA]

DirCreate($g_sOutDir)
Global $g_hReport = FileOpen($g_sOutDir & "\report.txt", 2)
_Report("WebView2 script queue - " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
If Not _WebView2_IsRuntimeInstalled() Then _Abort("the WebView2 Runtime is not installed")
If Not _WebView2_GetLoaderDll() Then _Abort("WebView2Loader.dll was not found - run bin\extract_dll.bat")

; --- The window: a status rail with four lines, then the page -------------------
$g_hMainGUI = GUICreate("WebView2 Script Queue Example - Ralle1976", 1040, 700)
GUISetBkColor(0x16202E)
Global $i
For $i = 0 To 3
    $g_idRail[$i] = GUICtrlCreateLabel("", 14, 8 + 20 * $i, 700, 18)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")
    GUICtrlSetColor(-1, 0x93A3BA)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
Next
Global $g_idLate = GUICtrlCreateButton("Run a slow script", 820, 12, 200, 28)
If $g_bProof Or $g_bSoak Then GUICtrlSetState($g_idLate, $GUI_HIDE)
GUISetState(@SW_SHOW, $g_hMainGUI)

; --- The page ---------------------------------------------------------------
$g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 90, 1040, 610)
If @error Then _Abort("the WebView2 control was not created (error " & @error & ")")

_WebView2_NavigateToString($g_aWebView2, _QueuePage())
If @error Or Not _WebView2_WaitForNavigation($g_aWebView2, 15000) Then _Abort("the demo page did not load")
_Rail("Page loaded. Every script call has a request of its own.", 0xE8EAF0)

; --- The steps ----------------------------------------------------------------
If $g_bProof Then
    $g_iFailed += _ScriptQueue_RunProof($g_aWebView2, $g_hMainGUI, "_Report", "_Rail", "_Abort")
    _Capture()
    _Result()
ElseIf $g_bSoak Then
    $g_iFailed += _ScriptQueue_RunSoak($g_aWebView2, "_Report", "_Rail")
    _Result()
Else
    Global $idMsg
    While 1
        $idMsg = GUIGetMsg()
        Switch $idMsg
            Case $GUI_EVENT_CLOSE
                ExitLoop
            Case $g_idLate
                _ShowLateAnswer()
        EndSwitch
        Sleep(20)
    WEnd
EndIf
_Quit()

; ===============================================================================================================================
; The interactive path
; ===============================================================================================================================
Func _ShowLateAnswer()
    _WebView2_ExecuteScript($g_aWebView2, _SlowScript("LATE", 1500), 200)
    _Rail("The slow script gave up after 200 ms and keeps running.", 0xFCA5A5)
    Local $sOwn = _WebView2_ExecuteScript($g_aWebView2, "'OWN'", 10000)
    _Rail("The next call answered: " & $sOwn, 0x4ADE80)
EndFunc   ; ==> _ShowLateAnswer

; ===============================================================================================================================
; The page and the report kit
; ===============================================================================================================================
Func _QueuePage()
    Return '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Script queue</title>' & _
            '<style>body{font-family:Consolas,monospace;background:#16202e;color:#e8eaf0;margin:24px;line-height:1.5}' & _
            'h3{font-family:"Segoe UI",sans-serif;font-weight:600}</style></head><body>' & _
            '<h3>Script queue</h3>' & _
            '<p id="status">Every ExecuteScript call has a completion handler and a request of its own.</p>' & _
            '<p>A script that runs longer than its timeout answers late - into its own request, which is dropped.</p>' & _
            '<p>A waiting call from inside a callback is refused: no answer can arrive there.</p>' & _
            '<p id="readout" style="color:#93a3ba">waiting for the checks</p>' & _
            '</body></html>'
EndFunc   ; ==> _QueuePage

Func _Capture()
    Sleep(300)
    Local $sPngPath = $g_sOutDir & "\scriptqueue.png"
    _WebView2_CapturePreview($g_aWebView2, $sPngPath, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    Local $bWritten = (@error = 0) And (FileGetSize($sPngPath) > 0)
    _Check("scriptqueue.png written", $bWritten, FileGetSize($sPngPath) & " bytes")
    _Check("PNG magic bytes", _FileMagic($sPngPath) = "89504E47", _FileMagic($sPngPath))
EndFunc   ; ==> _Capture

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

Func _Check($sName, $bOk, $sDetail = "")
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
    If Not $g_bProof Then MsgBox(0x10, "WebView2 Script Queue Example", $sWhy)
    If $g_hMainGUI <> 0 Then GUIDelete($g_hMainGUI)
    If $g_hReport <> -1 Then FileClose($g_hReport)
    Exit 2
EndFunc   ; ==> _Abort

Func _Quit()
    If IsArray($g_aWebView2) Then _WebView2_Close($g_aWebView2)
    GUIDelete($g_hMainGUI)
    If $g_hReport <> -1 Then FileClose($g_hReport)
    ; An exit code on Windows is cut to 8 bits: 256 failed checks would read as none
    If $g_iFailed > 255 Then Exit 1
    Exit $g_iFailed
EndFunc   ; ==> _Quit

; ===============================================================================================================================
; End of Example_ScriptQueue.au3
; ===============================================================================================================================
