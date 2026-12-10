#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"
#include "includes\FrameNavigation_Page.au3"
#include "includes\FrameNavigation_Memory.au3"
#include "includes\FrameNavigation_Proof.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Frame Navigation Policy Example
; AutoIt Version: 3.3.16.1+
; Description ...: Decides whether a frame of the page may navigate. An iframe navigates
;                  its own rectangle: the policy of the top-level document never sees it,
;                  this one does. The checks let frames load data: pages, cancel the same
;                  navigation, show that the top-level document is untouched - and what
;                  the name of a frame is worth to the callback, what a policy called
;                  after the load still decides, and that frames leave no memory behind.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_FrameNavigation.au3
;   Example_FrameNavigation.au3 /proof [output-directory]
;   Example_FrameNavigation.au3 /soak
;
; Without /proof the buttons switch the policy and the frame tries to navigate; the
; status rail shows what the policy saw. With /proof the page of the first control is
; driven by the checks (includes\FrameNavigation_Proof.au3), then two more controls get
; their policy after their page had loaded: report.txt and framenavigation.png go to the
; output directory (%TEMP%\wv2-framenavigation unless given) and the exit code is the
; number of failed checks, 1 when more than 255. With /soak frames are created and
; removed and controls are created and closed (includes\FrameNavigation_Memory.au3);
; the report says by how much the memory grew.
;
; The frames that are allowed to load are data: pages - no network is used. A
; navigation the policy cancels never leaves the machine.
; ===============================================================================================================================

Global $g_bProof = False
Global $g_bSoak = ($CmdLine[0] >= 1 And $CmdLine[1] = "/soak")
Global $g_sOutDir = @TempDir & "\wv2-framenavigation"
If $CmdLine[0] >= 1 And $CmdLine[1] = "/proof" Then
    $g_bProof = True
    If $CmdLine[0] >= 2 Then $g_sOutDir = $CmdLine[2]
EndIf
Global $g_iFailed = 0
Global $g_hMainGUI = 0
Global $g_hReport = -1
Global $g_aWebView2 = 0
Global $g_idRail[4]
Global $g_iRailColor[4] = [0x93A3BA, 0x93A3BA, 0x93A3BA, 0x93A3BA]

DirCreate($g_sOutDir)
$g_hReport = FileOpen($g_sOutDir & "\report.txt", 2)
_Report("WebView2 frame navigation policy - " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
If Not _WebView2_IsRuntimeInstalled() Then _Abort("the WebView2 Runtime is not installed")
If Not _WebView2_GetLoaderDll() Then _Abort("WebView2Loader.dll was not found - run bin\extract_dll.bat")

; --- The window: a status rail with four lines, then the page -------------------
$g_hMainGUI = GUICreate("WebView2 Frame Navigation Policy Example - Ralle1976", 1040, 700)
GUISetBkColor(0x16202E)
Global $i
For $i = 0 To 3
    $g_idRail[$i] = GUICtrlCreateLabel("", 14, 8 + 20 * $i, 700, 18)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")
    GUICtrlSetColor(-1, 0x93A3BA)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
Next
Global $g_idAllow = GUICtrlCreateButton("Allow the frame", 820, 12, 200, 28)
Global $g_idDeny = GUICtrlCreateButton("Deny the frame", 820, 48, 200, 28)
If $g_bProof Or $g_bSoak Then
    GUICtrlSetState($g_idAllow, $GUI_HIDE)
    GUICtrlSetState($g_idDeny, $GUI_HIDE)
EndIf
GUISetState(@SW_SHOW, $g_hMainGUI)

; --- The page ---------------------------------------------------------------
$g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 90, 1040, 610)
If @error Then _Abort("the WebView2 control was not created (error " & @error & ")")

; The policy of the frames is installed before the page is offered, so every frame the
; page creates is asked as well
_WebView2_SetFrameNavigationPolicy($g_aWebView2, "_OnFrameNavigation")
If @error Then _Abort("the frame policy was not accepted (error " & @error & "/" & @extended & ")")

_WebView2_NavigateToString($g_aWebView2, _FrameNavigation_Html())
If @error Or Not _WebView2_WaitForNavigation($g_aWebView2, 15000) Then _Abort("the demo page did not load")
_Rail("Page loaded. Frame navigations are answered by _OnFrameNavigation.", 0xE8EAF0)

; --- The steps ----------------------------------------------------------------
If $g_bProof Then
    $g_iFailed += _FrameNavigation_RunProof($g_aWebView2, $g_hMainGUI, "_ProofReport", "_Abort")
    _Capture()
    _Result()
ElseIf $g_bSoak Then
    $g_iFailed += _FrameNavigation_RunSoak($g_aWebView2, $g_hMainGUI, "_ProofReport", "_Abort")
    _Result()
Else
    Global $idMsg
    While 1
        $idMsg = GUIGetMsg()
        Switch $idMsg
            Case $GUI_EVENT_CLOSE
                ExitLoop
            Case $g_idAllow
                _SetPolicyAndAsk("allow")
            Case $g_idDeny
                _SetPolicyAndAsk("deny")
        EndSwitch
        Sleep(20)
    WEnd
EndIf
_Quit()

; ===============================================================================================================================
; The interactive path
; ===============================================================================================================================
Func _SetPolicyAndAsk($sPolicy)
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, $sPolicy)
    _FrameNavigation_Drain($g_aWebView2)
    _FrameNavigation_Ask($g_aWebView2, _FrameNavigation_FrameData(), "#f1")
    Local $sMessage = _FrameNavigation_Answer($g_aWebView2, 2000)
    If $sMessage = "frame-loaded" Then
        _Rail("Policy " & $sPolicy & ": the frame loaded.", 0x4ADE80)
    Else
        _Rail("Policy " & $sPolicy & ": the frame did not load.", 0xFCA5A5)
    EndIf
EndFunc   ; ==> _SetPolicyAndAsk

; The callback of the example: it lets data: pages load and shows on the rail what came
Func _OnFrameNavigation($sUri, $bUserInitiated, $bIsRedirected, $sFrameName)
    _Rail("Frame: " & StringLeft($sUri, 60) & " (user click: " & ($bUserInitiated ? "yes" : "no") & ")", 0xE8EAF0)
    Return StringLeft($sUri, 5) = "data:"
EndFunc   ; ==> _OnFrameNavigation

; ===============================================================================================================================
; The report: every line goes to the console and to report.txt, the steps to the rail
; ===============================================================================================================================
Func _ProofReport($sLine)
    _Report($sLine)
    If StringLeft($sLine, 4) <> "PASS" Then _Rail($sLine, (StringLeft($sLine, 4) = "FAIL" ? 0xFCA5A5 : 0x93A3BA))
EndFunc   ; ==> _ProofReport

Func _Capture()
    Sleep(300)
    Local $sPngPath = $g_sOutDir & "\framenavigation.png"
    _WebView2_CapturePreview($g_aWebView2, $sPngPath, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    Local $bWritten = (@error = 0) And (FileGetSize($sPngPath) > 0)
    _Check("framenavigation.png written", $bWritten, FileGetSize($sPngPath) & " bytes")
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
    _Rail($sResult, ($g_iFailed = 0 ? 0x4ADE80 : 0xFCA5A5))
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
    If Not $g_bProof And Not $g_bSoak Then MsgBox(0x10, "WebView2 Frame Navigation Policy Example", $sWhy)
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
; End of Example_FrameNavigation.au3
; ===============================================================================================================================
