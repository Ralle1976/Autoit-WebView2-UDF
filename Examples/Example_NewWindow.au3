#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"
#include "includes\NewWindow_Page.au3"
#include "includes\NewWindow_Proof.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: New Window Example
; AutoIt Version: 3.3.16.1+
; Description ...: Decides what happens when a page asks for a new window - window.open()
;                  or a link with target="_blank". The page asks, AutoIt decides; the
;                  readout column shows what the page received. One line installs the policy.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_NewWindow.au3
;   AutoIt3_x64.exe Example_NewWindow.au3 /proof [output-directory]
;
; Without /proof the page buttons ask for new windows and the installed callback
; answers: every request is blocked and its address is shown on the status rail; the
; browser policy is not installed here, so nothing outside this window opens. With
; /proof the same page is driven by the checks in includes\NewWindow_Proof.au3:
; report.txt and newwindow.png go to the output directory (%TEMP%\wv2-new-window
; unless given) and the exit code is the number of failed checks, 1 when more than 255.
; ===============================================================================================================================

Global $g_bProof = False
Global $g_sOutDir = @TempDir & "\wv2-new-window"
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
_Report("WebView2 new windows - " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
If Not _WebView2_IsRuntimeInstalled() Then _Abort("the WebView2 Runtime is not installed")
If Not _WebView2_GetLoaderDll() Then _Abort("WebView2Loader.dll was not found - run bin\extract_dll.bat")

; --- The window: a status rail with four lines, then the page -------------------
$g_hMainGUI = GUICreate("WebView2 New Window Example - Ralle1976", 1040, 700)
GUISetBkColor(0x16202E)
Global $i
For $i = 0 To 3
    $g_idRail[$i] = GUICtrlCreateLabel("", 14, 8 + 20 * $i, 680, 18)
    GUICtrlSetFont(-1, 9, 400, 0, "Consolas")
    GUICtrlSetColor(-1, 0x93A3BA)
    GUICtrlSetBkColor(-1, $GUI_BKCOLOR_TRANSPARENT)
Next
Global $g_idAsk = GUICtrlCreateButton("Ask the page", 820, 12, 200, 28)
Global $g_idChecks = GUICtrlCreateButton("Run the checks", 820, 48, 200, 28)
If $g_bProof Then
    GUICtrlSetState($g_idAsk, $GUI_HIDE)
    GUICtrlSetState($g_idChecks, $GUI_HIDE)
EndIf
GUISetState(@SW_SHOW, $g_hMainGUI)

; --- The page ---------------------------------------------------------------
$g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 90, 1040, 610)
If @error Then _Abort("the WebView2 control was not created (error " & @error & ")")

; --- One line installs the policy that answers every window request -----------
; Unlike the dialog policy this can be set on a document that already navigated;
; before the first navigation is still the clean place for an example.
_WebView2_SetNewWindowPolicy($g_aWebView2, "_OnNewWindow")
If @error Then _Abort("the new window policy was not accepted (error " & @error & "/" & @extended & ")")

_WebView2_NavigateToString($g_aWebView2, _NewWindow_Html())
If @error Or Not _WebView2_WaitForNavigation($g_aWebView2, 15000) Then _Abort("the demo page did not load")
_Rail("Page loaded. Window requests are answered by _OnNewWindow.", 0xE8EAF0)

; --- The steps ----------------------------------------------------------------
If $g_bProof Then
    $g_iFailed += _NewWindow_RunProof($g_aWebView2, "_ProofReport")
    _Capture()
    _Result()
Else
    Global $idMsg
    While 1
        $idMsg = GUIGetMsg()
        Switch $idMsg
            Case $GUI_EVENT_CLOSE
                ExitLoop
            Case $g_idAsk
                _AskThePage()
            Case $g_idChecks
                $g_iFailed = 0
                $g_iFailed += _NewWindow_RunProof($g_aWebView2, "_ProofReport")
                _Result()
        EndSwitch
        Sleep(20)
    WEnd
EndIf
_Quit()

; ===============================================================================================================================
; The interactive path: click the page buttons and read what the page received
; ===============================================================================================================================
Func _AskThePage()
    _Rail("1  window.open() - example.org/new-window-demo")
    _WebView2_ClickElement($g_aWebView2, "#open")
    _Rail("2  window.open() after a short delay")
    _WebView2_ClickElement($g_aWebView2, "#late")
    _Rail("3  window.open() - about:blank")
    _WebView2_ClickElement($g_aWebView2, "#scheme")
    _Rail("Readout: window.open=" & _WebView2_GetElementText($g_aWebView2, "#open-out") & _
            "  delayed=" & _WebView2_GetElementText($g_aWebView2, "#late-out"), 0xE8EAF0)
EndFunc   ; ==> _AskThePage

; The callback the example installs. It runs while the page waits: record a line and decide.
Func _OnNewWindow($sUri, $bUserInitiated)
    _Rail("New window: " & $sUri & " (user click: " & ($bUserInitiated ? "yes" : "no") & ")", 0xE8EAF0)
    Return False
EndFunc   ; ==> _OnNewWindow

Func _Capture()
    ; The picture shows the page as the checks leave it
    Sleep(300)
    Local $sPngPath = $g_sOutDir & "\newwindow.png"
    _WebView2_CapturePreview($g_aWebView2, $sPngPath, $COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG)
    Local $bWritten = (@error = 0) And (FileGetSize($sPngPath) > 0)
    _Check("newwindow.png written", $bWritten, FileGetSize($sPngPath) & " bytes")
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
    If Not $g_bProof Then MsgBox(0x10, "WebView2 New Window Example", $sWhy)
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
; End of Example_NewWindow.au3
; ===============================================================================================================================
