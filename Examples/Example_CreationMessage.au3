#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"
#include "includes\CreationMessage_Forger.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Forged Creation Message (non-interactive)
; AutoIt Version : 3.3.16.1+
; Description ...: A second process posts the two window messages of a creation to this
;                  script, with a pointer and a result code of its own, while creations
;                  run. The creations have to end with the result of the runtime.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_CreationMessage.au3 [output-directory] [/nohelper] [/variant N]
;
; The script starts itself a second time (/forger, includes\CreationMessage_Forger.au3).
; That process calls no function of the UDF: it looks for the message-only window of
; the UDF and posts to it until it is told to stop - the message of the environment
; and the message of the controller, each with a pointer of its own (0x1234) and with
; a result code of its own (0x80004005). /variant N posts one of the four kinds only.
;
; This script puts a counting procedure in front of the procedure of the UDF, so
; that it knows what arrived there and what the UDF kept right after handling it,
; and runs a refused and a real creation under that fire.
;
; Writes report.txt and forger-report.txt into the output directory (default:
; %TEMP%\wv2-creation-message). Exit code 0 only when every check passed.
; /nohelper keeps the UDF from loading WebView2Helper.dll: the handlers of AutoIt
; then keep the answer, and no window of the UDF exists in an application. This
; script makes one anyway, to show that a message changes nothing there either.

If $CmdLine[0] >= 6 And $CmdLine[1] = "/forger" Then
    _CreationMessage_Forger(Number($CmdLine[2]), $CmdLine[3], $CmdLine[4], $CmdLine[5], $CmdLine[6], _
            $CmdLine[0] >= 8 ? Number($CmdLine[8]) : 0)
    Exit
EndIf

Global $g_sOutDir = @TempDir & "\wv2-creation-message"
Global $g_iVariant = 0
For $i = 1 To $CmdLine[0]
    If $CmdLine[$i] = "/nohelper" Then
        $WV2_USE_HELPER_DLL = False
    ElseIf $CmdLine[$i] = "/variant" Then
        $i += 1
        $g_iVariant = Number($CmdLine[$i])
    Else
        $g_sOutDir = $CmdLine[$i]
    EndIf
Next
Global $g_iFailed = 0
Global $g_iChecks = 0
Global $g_bMeasuring = False     ; a creation runs: count what arrives
Global $g_iForged = 0            ; forged messages that arrived meanwhile
Global $g_pUdfProc = 0           ; the procedure of the UDF, behind the counting one
Global $g_iKept = 0              ; times a number of the forger was in the UDF after a message

; A crash of the UDF is a result of this proof: the process ends without the
; dialog of Windows, and the report keeps what was measured before
DllCall("kernel32.dll", "uint", "SetErrorMode", "uint", 0x8003)

DirCreate($g_sOutDir)
Global $g_hReport = FileOpen($g_sOutDir & "\report.txt", 2)
If $g_hReport = -1 Then
    ConsoleWrite("[creation-message] cannot write report.txt into " & $g_sOutDir & @CRLF)
    Exit 2
EndIf
; A user data folder of this run; the ones of runs that crashed are put away
_RemoveOldFolders()
Global $g_sDataFolder = $g_sOutDir & "\WebView2-" & @AutoItPID

_Report("WebView2 UDF forged creation message - " & @YEAR & "-" & @MON & "-" & @MDAY & " " & @HOUR & ":" & @MIN & ":" & @SEC)
If Not $WV2_USE_HELPER_DLL Then _Report("INFO helper DLL off (/nohelper)")
If $g_iVariant Then _Report("INFO variant " & $g_iVariant & " only")

; --- The window of the UDF, counted ------------------------------------------------
; The helper DLL reports a finished creation on a message-only window of the UDF.
; It is made here before the forger starts, and a procedure of this script is put
; in front of the procedure of the UDF.
Local $hNotify = _WV2CB_NotifyWindow()
_Check("the window of the UDF is there", $hNotify <> 0, "")
Local $hCountProc = DllCallbackRegister("_CountProc", "lresult", "hwnd;uint;wparam;lparam")
If $hNotify <> 0 Then $g_pUdfProc = _SetWindowProc($hNotify, DllCallbackGetPtr($hCountProc))
_Check("the counting procedure sits in front of the procedure of the UDF", $g_pUdfProc <> 0, "")
If $hNotify = 0 Or $g_pUdfProc = 0 Then
    _Report("RESULT: the proof cannot count what arrives on the window of the UDF")
    Exit 2
EndIf

; --- The second process -----------------------------------------------------------
Local $sReady = $g_sOutDir & "\forger-ready.txt"
Local $sFound = $g_sOutDir & "\forger-found.txt"
Local $sLog = $g_sOutDir & "\forger-report.txt"
Local $sStop = $g_sOutDir & "\forger-stop.txt"
FileDelete($sReady)
FileDelete($sFound)
FileDelete($sLog)
FileDelete($sStop)

Local $sForgerArgs = '/forger ' & @AutoItPID & ' "' & $sReady & '" "' & $sFound & '" "' & $sLog & '" "' & $sStop & '"'
If $g_iVariant Then $sForgerArgs &= " /variant " & $g_iVariant
Local $iForgerPid = Run('"' & @AutoItExe & '" "' & @ScriptFullPath & '" ' & $sForgerArgs, $g_sOutDir, @SW_HIDE)
Local $hForger = TimerInit()
While Not FileExists($sFound) And TimerDiff($hForger) < 15000
    Sleep(10)
WEnd
_Check("a second process posts to the window of the UDF", FileExists($sFound), _
        "after " & Round(TimerDiff($hForger)) & " ms, its pid " & $iForgerPid)

; --- A creation the runtime refuses, under fire -----------------------------------
; The runtime takes the environment and refuses the controller: _WebView2_Create
; has to answer error 4 with the HRESULT of the runtime, whatever gets posted
Local $iTick0 = _CreationMessage_Tick()
Local $iBefore = $g_iForged
Local $hRefused = TimerInit()
$g_bMeasuring = True
Local $aRefused = _WebView2_Create(_NoWindow(), 0, 0, 100, 100)
Local $iRefusedError = @error
Local $iRefusedExtended = @extended
$g_bMeasuring = False
Local $iRefusedForged = $g_iForged - $iBefore
_Check("forged messages reach the window during the refused creation", $iRefusedForged > 0, $iRefusedForged)
_Check("a refused creation answers its own result", IsNumber($aRefused) And $aRefused = 0 And $iRefusedError = 4 _
        And $iRefusedExtended < 0 And StringRight(Hex($iRefusedExtended), 8) <> "80004005", _
        "error " & $iRefusedError & ", 0x" & StringRight(Hex($iRefusedExtended), 8) & ", after " & Round(TimerDiff($hRefused)) & " ms")

; --- A real creation, under fire --------------------------------------------------
Global $g_hMainGUI = GUICreate("WebView2 UDF Forged Creation Message", 480, 320)
$iBefore = $g_iForged
Local $hCreated = TimerInit()
$g_bMeasuring = True
Local $aWV2 = _WebView2_Create($g_hMainGUI, 0, 0, 480, 320, $g_sDataFolder)
Local $iCreatedError = @error
Local $iCreatedExtended = @extended
$g_bMeasuring = False
Local $iCreatedMs = Round(TimerDiff($hCreated))
Local $iTickEnd = _CreationMessage_Tick()
Local $iCreatedForged = $g_iForged - $iBefore
Local $bCreated = IsArray($aWV2) And $iCreatedError = 0
_Check("forged messages reach the window during the creation", $iCreatedForged > 0, $iCreatedForged)
_Check("the creation ends with its own result", $bCreated, _
        "error " & $iCreatedError & ", 0x" & StringRight(Hex($iCreatedExtended), 8) & ", after " & $iCreatedMs & " ms")
_Check("the UDF keeps no pointer and no result code of the forger", _
        $__g_pWV2_PendingEnvironment <> $FORGED_POINTER And $__g_pWV2_PendingController <> $FORGED_POINTER _
        And StringRight(Hex($__g_iWV2_EnvironmentResult), 8) <> "80004005" _
        And StringRight(Hex($__g_iWV2_ControllerResult), 8) <> "80004005", _
        "environment " & $__g_pWV2_PendingEnvironment & ", controller " & $__g_pWV2_PendingController)
_Check("the procedure of the UDF kept nothing of a forged message", $g_iKept = 0, _
        $g_iKept & " time(s) after " & ($iRefusedForged + $iCreatedForged) & " forged messages")

If $bCreated Then
    ; The forger goes on posting: the instance has to work under that fire
    _WebView2_NavigateToString($aWV2, "<html><body><p>forged</p></body></html>")
    _WebView2_WaitForNavigation($aWV2, 15000)
    Local $sSum = _WebView2_ExecuteScript($aWV2, "2+3")
    _Check("the instance works while the forger goes on", $sSum = "5", "2+3 -> " & $sSum)
    _WebView2_Close($aWV2)
Else
    _Check("the instance works while the forger goes on", False, "no instance")
EndIf

; --- The forger is told to stop ---------------------------------------------------
FileWrite($sStop, "stop")
Local $bForgerGone = $iForgerPid = 0 Or ProcessWaitClose($iForgerPid, 10000) = 1
If $iForgerPid <> 0 And Not $bForgerGone Then ProcessClose($iForgerPid)
Local $aLog = StringSplit(FileRead($sLog), "|")       ; posts|first tick|last tick
Local $iPosts = Number($aLog[1])
Local $iFirstTick = Number($aLog[2])
Local $iLastTick = Number($aLog[3])
_Report("INFO forger: " & $iPosts & " posts, from tick " & $iFirstTick & " to " & $iLastTick & _
        "; the creations ran from tick " & $iTick0 & " to " & $iTickEnd)
_Check("the forger posted throughout, one post every four milliseconds at least", _
        $bForgerGone And $iFirstTick <= $iTick0 And $iLastTick >= $iTickEnd And $iPosts >= ($iTickEnd - $iTick0) / 4, "")
FileDelete($sReady)
FileDelete($sFound)
FileDelete($sStop)
DirRemove($g_sDataFolder, 1)

If $g_iFailed = 0 Then
    _Report("RESULT: ALL CHECKS PASSED (" & $g_iChecks & " checks)")
Else
    _Report("RESULT: " & $g_iFailed & " CHECK(S) FAILED")
EndIf
FileClose($g_hReport)
Exit $g_iFailed

; ===============================================================================================================================
; Helpers of the proof
; ===============================================================================================================================

; #FUNCTION# ====================================================================================================================
; Name ..........: _CountProc
; Description ...: Counts the forged messages that reach the window of the UDF, and hands every message on to its procedure
; Remarks .......: A message of the runtime carries a pointer of the runtime and its
;                  result; the forger's messages are told apart by the two numbers.
; ===============================================================================================================================
Func _CountProc($hWnd, $iMsg, $wParam, $lParam)
    Local $bForged = False
    If $iMsg = 0x8000 + 100 Or $iMsg = 0x8000 + 101 Then
        If $lParam = $FORGED_POINTER Or BitAND($wParam, 0xFFFFFFFF) = $FORGED_RESULT Then
            If $g_bMeasuring Then $g_iForged += 1
            $bForged = True
        EndIf
    EndIf
    Local $aResult = DllCall("user32.dll", "lresult", "CallWindowProcW", "ptr", $g_pUdfProc, "hwnd", $hWnd, _
            "uint", $iMsg, "wparam", $wParam, "lparam", $lParam)
    If @error Then Return 0
    ; A creation waits while this runs: a number of the forger in the globals of
    ; the UDF went there out of the message, the runtime does not know that number
    If $bForged And $g_bMeasuring Then
        If $__g_pWV2_PendingEnvironment = $FORGED_POINTER Or $__g_pWV2_PendingController = $FORGED_POINTER _
                Or $__g_pWV2_PendingWebView2 = $FORGED_POINTER _
                Or BitAND($__g_iWV2_EnvironmentResult, 0xFFFFFFFF) = $FORGED_RESULT _
                Or BitAND($__g_iWV2_ControllerResult, 0xFFFFFFFF) = $FORGED_RESULT Then $g_iKept += 1
    EndIf
    Return $aResult[0]
EndFunc   ; ==> _CountProc

Func _SetWindowProc($hWnd, $pProc)
    ; GWLP_WNDPROC = -4; on x86 SetWindowLongPtrW is a macro and not there to call
    If @AutoItX64 Then
        Local $aResult = DllCall("user32.dll", "ptr", "SetWindowLongPtrW", "hwnd", $hWnd, "int", -4, "ptr", $pProc)
    Else
        Local $aResult = DllCall("user32.dll", "long", "SetWindowLongW", "hwnd", $hWnd, "int", -4, "long", $pProc)
    EndIf
    Return Ptr($aResult[0])
EndFunc   ; ==> _SetWindowProc

; A handle that is no window: the runtime refuses the controller for it
Func _NoWindow()
    Local $aNoWindow[2] = [Ptr(0x1234), Ptr(0x654321)]
    For $i = 0 To UBound($aNoWindow) - 1
        If Not DllCall("user32.dll", "bool", "IsWindow", "ptr", $aNoWindow[$i])[0] Then Return $aNoWindow[$i]
    Next
    Return 0
EndFunc   ; ==> _NoWindow

; The user data folders of earlier runs that did not get to put theirs away
Func _RemoveOldFolders()
    Local $hSearch = FileFindFirstFile($g_sOutDir & "\WebView2-*")
    If $hSearch = -1 Then Return
    While True
        Local $sName = FileFindNextFile($hSearch)
        If @error Then ExitLoop
        DirRemove($g_sOutDir & "\" & $sName, 1)
    WEnd
    FileClose($hSearch)
EndFunc   ; ==> _RemoveOldFolders

Func _Report($sLine)
    ConsoleWrite($sLine & @CRLF)
    FileWriteLine($g_hReport, $sLine)
    FileFlush($g_hReport)
EndFunc   ; ==> _Report

Func _Check($sName, $bOk, $sDetail)
    $g_iChecks += 1
    If Not $bOk Then $g_iFailed += 1
    _Report(($bOk ? "PASS " : "FAIL ") & $sName & ($sDetail <> "" ? " - " & $sDetail : ""))
EndFunc   ; ==> _Check
