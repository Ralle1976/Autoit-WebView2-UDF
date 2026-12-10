#include-once

; #INDEX# =======================================================================================================================
; Title .........: CreationMessage_Forger (support file of Example_CreationMessage.au3)
; Description ...: The second process of the forged creation message example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_CreationMessage.au3 starts itself with /forger and
; hands the arguments to _CreationMessage_Forger.
;
; The process does what a second process of the same user can do without the UDF:
; it knows the class of the message-only window of the UDF, the two message numbers,
; and where in a message a pointer and a result code go. It calls no function of
; the UDF. It posts its four kinds of message to that window until the stop file is
; there, the process that started it is gone, or 30 seconds are over; then it
; writes what it did into its report: posts, first tick, last tick.
;
;   1  the message of the environment with a pointer
;   2  the message of the controller with a pointer
;   3  the message of the controller with a result code
;   4  the message of the environment with a result code
; ===============================================================================================================================

Global Const $FORGED_POINTER = 0x1234       ; what the forger puts where a pointer goes
Global Const $FORGED_RESULT = 0x80004005    ; what it puts where a result code goes

; #FUNCTION# ====================================================================================================================
; Name ..........: _CreationMessage_Forger
; Description ...: Posts forged creation messages to the message-only windows of a process until it is told to stop
; ===============================================================================================================================
Func _CreationMessage_Forger($iVictimPid, $sReadyFile, $sFoundFile, $sLogFile, $sStopFile, $iVariant)
    Local $aForged[4][3] = [ _
            [0x8000 + 100, 0, $FORGED_POINTER], _
            [0x8000 + 101, 0, $FORGED_POINTER], _
            [0x8000 + 101, $FORGED_RESULT, 0], _
            [0x8000 + 100, $FORGED_RESULT, 0]]
    Local $sWindows = "", $iPosted = 0, $iFirstTick = 0, $iLastTick = 0, $hTimer = TimerInit()
    Local $hVictimCheck = TimerInit()

    FileWrite($sReadyFile, "polling")
    While Not FileExists($sStopFile) And TimerDiff($hTimer) < 30000
        ; ProcessExists costs milliseconds: it is asked four times a second
        If TimerDiff($hVictimCheck) >= 250 Then
            $hVictimCheck = TimerInit()
            If Not ProcessExists($iVictimPid) Then ExitLoop
        EndIf
        If $sWindows = "" Then
            $sWindows = _CreationMessage_WindowsOf($iVictimPid)
            If $sWindows = "" Then Sleep(10)       ; the window of the UDF is not there yet
        EndIf
        If $sWindows <> "" Then
            Local $aWindow = StringSplit(StringTrimRight($sWindows, 1), ";")
            For $w = 1 To $aWindow[0]
                For $i = 0 To UBound($aForged) - 1
                    If $iVariant = 0 Or $iVariant = $i + 1 Then
                        DllCall("user32.dll", "bool", "PostMessageW", "hwnd", HWnd($aWindow[$w]), "uint", $aForged[$i][0], _
                                "ptr", Ptr($aForged[$i][1]), "ptr", Ptr($aForged[$i][2]))
                        $iPosted += 1
                    EndIf
                Next
            Next
            If $iFirstTick = 0 Then
                $iFirstTick = _CreationMessage_Tick()
                FileWrite($sFoundFile, "found")
            EndIf
            $iLastTick = _CreationMessage_Tick()
        EndIf
        ; About a millisecond between the rounds, so that one post is in the queue of
        ; the other process before the runtime answers. Sleep(1) lasted 10 ms here
        ; (measured): too long for that.
        Local $hPause = TimerInit()
        While TimerDiff($hPause) < 1
        WEnd
    WEnd
    FileWrite($sLogFile, $iPosted & "|" & $iFirstTick & "|" & $iLastTick)
EndFunc   ; ==> _CreationMessage_Forger

; #FUNCTION# ====================================================================================================================
; Name ..........: _CreationMessage_WindowsOf
; Description ...: The message-only windows of the class the UDF uses that belong to a process, as a list with a trailing semicolon
; ===============================================================================================================================
Func _CreationMessage_WindowsOf($iPid)
    Local $hAfter = 0, $sList = ""
    While True
        Local $aWindow = DllCall("user32.dll", "hwnd", "FindWindowExW", "hwnd", Ptr(-3), "hwnd", $hAfter, "wstr", "STATIC", "wstr", "")
        If @error Or $aWindow[0] = 0 Then ExitLoop
        $hAfter = $aWindow[0]
        Local $aPid = DllCall("user32.dll", "dword", "GetWindowThreadProcessId", "hwnd", $hAfter, "dword*", 0)
        If $aPid[2] = $iPid Then $sList &= $hAfter & ";"
    WEnd
    Return $sList
EndFunc   ; ==> _CreationMessage_WindowsOf

; #FUNCTION# ====================================================================================================================
; Name ..........: _CreationMessage_Tick
; Description ...: Milliseconds since Windows started; both processes note their times with it
; ===============================================================================================================================
Func _CreationMessage_Tick()
    Return DllCall("kernel32.dll", "dword", "GetTickCount")[0]
EndFunc   ; ==> _CreationMessage_Tick
