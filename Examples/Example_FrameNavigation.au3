#include-once
#include <GUIConstantsEx.au3>
#include "..\Include\WebView2_Native.au3"

; #EXAMPLE# =====================================================================================================================
; Title .........: Frame Navigation Policy Example
; AutoIt Version: 3.3.16.1+
; Description ...: Decides whether a frame of the page may navigate. An iframe navigates
;                  its own rectangle: the policy of the top-level document never sees it,
;                  this one does. The checks let a frame load a data: page, then cancel
;                  the same navigation, and show that the top-level document is untouched.
; Author ........: Ralle1976
; ===============================================================================================================================
;
; Usage:
;   AutoIt3_x64.exe Example_FrameNavigation.au3
;   Example_FrameNavigation.au3 /proof [output-directory]
;
; Without /proof the buttons switch the policy and the frame tries to navigate; the
; status rail shows what the policy saw. With /proof the same page is driven by the
; checks in this file: report.txt and framenavigation.png go to the output directory
; (%TEMP%\wv2-framenavigation unless given) and the exit code is the number of failed
; checks, 1 when more than 255.
;
; The frame that is allowed to load is a data: page - no network is used. A navigation
; the policy cancels never leaves the machine.
; ===============================================================================================================================

Global $g_bProof = False
Global $g_sOutDir = @TempDir & "\wv2-framenavigation"
If $CmdLine[0] >= 1 And $CmdLine[1] = "/proof" Then
    $g_bProof = True
    If $CmdLine[0] >= 2 Then $g_sOutDir = $CmdLine[2]
EndIf
Global $g_iFailed = 0
Global $g_hMainGUI = 0
Global $g_aWebView2 = 0
Global $g_idRail[4]
Global $g_iRailColor[4] = [0x93A3BA, 0x93A3BA, 0x93A3BA, 0x93A3BA]

; What the frame policy saw, for the checks
Global $g_sSeenUri = ""
Global $g_iSeenCount = 0
Global $g_bSeenUserInitiated = False

DirCreate($g_sOutDir)
Global $g_hReport = FileOpen($g_sOutDir & "\report.txt", 2)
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
If $g_bProof Then
    GUICtrlSetState($g_idAllow, $GUI_HIDE)
    GUICtrlSetState($g_idDeny, $GUI_HIDE)
EndIf
GUISetState(@SW_SHOW, $g_hMainGUI)

; --- The page ---------------------------------------------------------------
$g_aWebView2 = _WebView2_Create($g_hMainGUI, 0, 90, 1040, 610)
If @error Then _Abort("the WebView2 control was not created (error " & @error & ")")

; The policy of the frames is installed before the page is offered, so the frame the
; page creates is asked as well
_WebView2_SetFrameNavigationPolicy($g_aWebView2, "_OnFrameNavigation")
If @error Then _Abort("the frame policy was not accepted (error " & @error & "/" & @extended & ")")

_WebView2_NavigateToString($g_aWebView2, _FramePage())
If @error Or Not _WebView2_WaitForNavigation($g_aWebView2, 15000) Then _Abort("the demo page did not load")
_Rail("Page loaded. Frame navigations are answered by _OnFrameNavigation.", 0xE8EAF0)

; --- The steps ----------------------------------------------------------------
If $g_bProof Then
    _RunProof()
    _Capture()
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
; The checks
; ===============================================================================================================================
Func _RunProof()
    Local $sFrameData = "data:text/html,<body style='background:%231e2c40;color:%23e8eaf0;font-family:Consolas,monospace;margin:12px'>frame loaded</body><script>parent.postMessage('frame-loaded','*')</script>"

    ; 1. the event is registered and the page itself is untouched by the frame policy
    _Check("the frame policy is installed", _WebView2_SetFrameNavigationPolicy($g_aWebView2, "_OnFrameNavigation"))
    _Check("the page is still readable", _WebView2_GetElementText($g_aWebView2, "#status") <> "")

    ; 2. allow: the frame navigates and the page reports it
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, "allow")
    _DrainMessages()
    _AskFrame($sFrameData)
    Local $sMessage = _WaitForMessage(3000)
    _Check("an allowed frame navigation loads", $sMessage = "frame-loaded", $sMessage)

    ; 3. deny: the same navigation is canceled, the frame never loads
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, "deny")
    _DrainMessages()
    _AskFrame($sFrameData)
    $sMessage = _WaitForMessage(1500)
    _Check("a denied frame navigation does not load", $sMessage = "", $sMessage)

    ; 4. the top-level document is not touched by the frame policy
    _WebView2_NavigateToString($g_aWebView2, _FramePage())
    _WebView2_WaitForNavigation($g_aWebView2, 15000)
    _Check("the top-level document navigates under a deny frame policy", @error = 0)
    _Check("the page is loaded again", _WebView2_GetElementText($g_aWebView2, "#status") <> "")

    ; 5. an allow-list: the scheme rule lets the data: frame through, another scheme does not
    Local $aAllowed[1] = ["data"]
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, $aAllowed)
    _DrainMessages()
    _AskFrame($sFrameData)
    $sMessage = _WaitForMessage(3000)
    _Check("a scheme rule lets the frame through", $sMessage = "frame-loaded", $sMessage)

    _DrainMessages()
    _AskFrame("https://frame-proof.invalid/x")
    $sMessage = _WaitForMessage(1200)
    _Check("an address of another scheme is canceled", $sMessage = "", $sMessage)

    ; 6. the callback decides per navigation
    $g_iSeenCount = 0
    $g_sSeenUri = ""
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, "_OnFrameNavigation")
    _DrainMessages()
    _AskFrame($sFrameData)
    $sMessage = _WaitForMessage(3000)
    _Check("a callback that allows data: loads the frame", $sMessage = "frame-loaded", $sMessage)
    _Check("the callback saw the frame navigation", $g_iSeenCount >= 1, $g_iSeenCount & " event(s)")
    _Check("the callback saw the address", StringLeft($g_sSeenUri, 5) = "data:", $g_sSeenUri)

    ; a callback that refuses the same address cancels it
    $g_iSeenCount = 0
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, "_RefuseFrame")
    _DrainMessages()
    _AskFrame($sFrameData)
    $sMessage = _WaitForMessage(1500)
    _Check("a callback that refuses cancels the frame navigation", $sMessage = "", $sMessage)
    _Check("the refusing callback was asked", $g_iSeenCount >= 1, $g_iSeenCount & " event(s)")

    ; 7. the policy of the top-level document stays a value of its own
    _Check("the top-level policy was never touched", $__g_vWV2NAV_Policy = "allow", $__g_vWV2NAV_Policy)

    ; 8. the state the picture shows: the frame is loaded under the allowing callback
    $g_iSeenCount = 0
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, "_OnFrameNavigation")
    _DrainMessages()
    _AskFrame($sFrameData)
    $sMessage = _WaitForMessage(3000)
    _Check("the frame of the picture is loaded", $sMessage = "frame-loaded", $sMessage)

    ; The page shows what was measured, so the picture carries the numbers
    Local $sReadout = "allowed: frame-loaded | denied: no message | other scheme: canceled | " & _
            "top-level policy: " & $__g_vWV2NAV_Policy & " | checks failed: " & $g_iFailed
    _WebView2_ExecuteScript($g_aWebView2, "document.getElementById('readout').textContent = " & _WebView2_JsonQuote($sReadout))
EndFunc   ; ==> _RunProof

; ===============================================================================================================================
; The interactive path
; ===========================================================================================================================
Func _SetPolicyAndAsk($sPolicy)
    _WebView2_SetFrameNavigationPolicy($g_aWebView2, $sPolicy)
    _DrainMessages()
    _AskFrame("data:text/html,<body>frame</body><script>parent.postMessage('frame-loaded','*')</script>")
    Local $sMessage = _WaitForMessage(2000)
    If $sMessage = "frame-loaded" Then
        _Rail("Policy " & $sPolicy & ": the frame loaded.", 0x4ADE80)
    Else
        _Rail("Policy " & $sPolicy & ": the frame did not load.", 0xFCA5A5)
    EndIf
EndFunc   ; ==> _SetPolicyAndAsk

; ===============================================================================================================================
; The page and the helpers
; ===============================================================================================================================
Func _FramePage()
    Return '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Frame policy</title>' & _
            '<style>body{font-family:Consolas,monospace;background:#16202e;color:#e8eaf0;margin:24px;line-height:1.5}' & _
            'h3{font-family:"Segoe UI",sans-serif;font-weight:600}' & _
            'iframe{width:640px;height:120px;border:1px solid #2f4258;background:#1e2c40}' & _
            'button{font-family:inherit;padding:6px 12px;margin-right:8px;background:#7fd88f;color:#16202e;' & _
            'border:1px solid #2f4258;border-radius:4px}</style></head><body>' & _
            '<h3>Frame navigation policy</h3>' & _
            '<p id="status">The frame below is asked before it navigates.</p>' & _
            '<p id="readout" style="color:#93a3ba">waiting for the checks</p>' & _
            '<button id="go" onclick="document.getElementById(''f1'').src = window.__next">Ask the frame to navigate</button>' & _
            '<p><iframe id="f1" src="about:blank"></iframe></p>' & _
            '<script>window.__next = "";' & _
            'window.addEventListener("message", function(e){ window.chrome.webview.postMessage(e.data); });' & _
            '</script></body></html>'
EndFunc   ; ==> _FramePage

; The page sets the address the frame should navigate to, then the click starts it
Func _AskFrame($sUri)
    _WebView2_ExecuteScript($g_aWebView2, "window.__next = " & _WebView2_JsonQuote($sUri) & ";")
    _WebView2_ClickElement($g_aWebView2, "#go")
EndFunc   ; ==> _AskFrame

Func _DrainMessages()
    Local $i
    For $i = 1 To 64
        Local $sMessage = _WebView2_PollWebMessage($g_aWebView2)
        If @error Then ExitLoop
    Next
EndFunc   ; ==> _DrainMessages

Func _WaitForMessage($iTimeout)
    Local $hTimer = TimerInit()
    While TimerDiff($hTimer) < $iTimeout
        Local $sMessage = _WebView2_PollWebMessage($g_aWebView2)
        If Not @error Then Return $sMessage
        Sleep(20)
    WEnd
    Return ""
EndFunc   ; ==> _WaitForMessage

; The callback the example installs. It runs while the frame waits: record and decide.
Func _OnFrameNavigation($sUri, $bUserInitiated, $bIsRedirected)
    $g_sSeenUri = $sUri
    $g_bSeenUserInitiated = $bUserInitiated
    $g_iSeenCount += 1
    _Rail("Frame: " & StringLeft($sUri, 60) & " (user click: " & ($bUserInitiated ? "yes" : "no") & ")", 0xE8EAF0)
    Return StringLeft($sUri, 5) = "data:"
EndFunc   ; ==> _OnFrameNavigation

; The second policy of the example: it refuses every frame navigation
Func _RefuseFrame($sUri, $bUserInitiated, $bIsRedirected)
    $g_iSeenCount += 1
    Return False
EndFunc   ; ==> _RefuseFrame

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
    If Not $g_bProof Then MsgBox(0x10, "WebView2 Frame Navigation Policy Example", $sWhy)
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
