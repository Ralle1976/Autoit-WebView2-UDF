#include-once
#include "..\..\Include\WebView2_Native.au3"

; #INDEX# =======================================================================================================================
; Title .........: FrameNavigation_Page (support file of Example_FrameNavigation.au3)
; Description ...: The pages of the frame navigation example, and how a frame is asked to navigate
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. A page shows frames and one button: the host sets the frame and
; the address, the click starts the navigation, and a frame that loaded posts one
; message, which the page passes on to the host.
;
; The frames load data: pages only - no network is used. A navigation the policy
; cancels never leaves the machine.
; ===============================================================================================================================

; The name of the first frame of the demo page, the way the page below declares it:
; quotes, an ampersand and a character outside ASCII
Global Const $g_sFrameName = 'frame "one" & two ' & ChrW(0x263A)

; The page a frame shows when the policy lets it load
Func _FrameNavigation_FrameData()
    Return "data:text/html,<body style='background:%231e2c40;color:%23e8eaf0;font-family:Consolas,monospace;margin:12px'>frame loaded</body><script>parent.postMessage('frame-loaded','*')</script>"
EndFunc   ; ==> _FrameNavigation_FrameData

; The demo page: four frames - one with a name of every kind of character, one without
; a name, two with the same
Func _FrameNavigation_Html()
    Return _FrameNavigation_Shell("Frame policy", "#f1", _
            '<h3>Frame navigation policy</h3>' & _
            '<p id="status">The frames below are asked before they navigate.</p>' & _
            '<p id="readout" style="color:#93a3ba">waiting for the checks</p>' & _
            '<div><iframe id="f1" name=''frame "one" &amp; two &#x263A;'' src="about:blank"></iframe>' & _
            '<iframe id="f2" src="about:blank"></iframe></div>' & _
            '<div><iframe id="f3" name="twin" src="about:blank"></iframe>' & _
            '<iframe id="f4" name="twin" src="about:blank"></iframe></div>')
EndFunc   ; ==> _FrameNavigation_Html

; One frame, for a control that is loaded before the policy is called
Func _FrameNavigation_LateHtml()
    Return _FrameNavigation_Shell("Frame from before the policy", "#old", _
            '<h3>The page was loaded before the policy was called</h3>' & _
            '<p id="bed"><iframe id="old" name="late-frame" src="about:blank"></iframe></p>')
EndFunc   ; ==> _FrameNavigation_LateHtml

; A page with the look of the example, its button below what $sBody shows
Func _FrameNavigation_Shell($sTitle, $sFrame, $sBody)
    Return '<!DOCTYPE html><html><head><meta charset="utf-8"><title>' & $sTitle & '</title>' & _
            '<style>body{font-family:Consolas,monospace;background:#16202e;color:#e8eaf0;margin:24px;line-height:1.5}' & _
            'h3{font-family:"Segoe UI",sans-serif;font-weight:600}' & _
            'iframe{width:470px;height:96px;margin:0 12px 8px 0;border:1px solid #2f4258;background:#1e2c40;vertical-align:top}' & _
            'button{font-family:inherit;padding:6px 12px;margin-right:8px;background:#7fd88f;color:#16202e;' & _
            'border:1px solid #2f4258;border-radius:4px}</style></head><body>' & $sBody & _
            '<button id="go" onclick="document.querySelector(window.__frame).src = window.__next">Ask the frame to navigate</button>' & _
            '<script>window.__next = "";window.__frame = "' & $sFrame & '";' & _
            'window.addEventListener("message", function(e){ window.chrome.webview.postMessage(e.data); });' & _
            '</script></body></html>'
EndFunc   ; ==> _FrameNavigation_Shell

; The page sets the frame and the address, then the click starts the navigation
Func _FrameNavigation_Ask($aWebView2, $sUri, $sFrameId)
    _WebView2_ExecuteScript($aWebView2, "window.__frame = " & _WebView2_JsonQuote($sFrameId) & _
            ";window.__next = " & _WebView2_JsonQuote($sUri) & ";")
    _WebView2_ClickElement($aWebView2, "#go")
EndFunc   ; ==> _FrameNavigation_Ask

; What a frame posted, "" when nothing came in time
Func _FrameNavigation_Answer($aWebView2, $iTimeout)
    Local $hTimer = TimerInit()
    While TimerDiff($hTimer) < $iTimeout
        Local $sMessage = _WebView2_PollWebMessage($aWebView2)
        If Not @error Then Return $sMessage
        Sleep(20)
    WEnd
    Return ""
EndFunc   ; ==> _FrameNavigation_Answer

Func _FrameNavigation_Drain($aWebView2)
    Local $i
    For $i = 1 To 64
        _WebView2_PollWebMessage($aWebView2)
        If @error Then ExitLoop
    Next
EndFunc   ; ==> _FrameNavigation_Drain

; ===============================================================================================================================
; End of FrameNavigation_Page.au3
; ===============================================================================================================================
