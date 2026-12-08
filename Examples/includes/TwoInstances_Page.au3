#include-once
#include "..\..\Include\WebView2_Native.au3"

; #INDEX# =======================================================================================================================
; Title .........: TwoInstances_Page (support file of Example_TwoInstances.au3)
; Description ...: The two demo pages of the two-instance example and the rows of the readout
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. Example_TwoInstances.au3 loads one page into each instance:
; the workbench on the left acts, the readout on the right shows what the host
; received. The pages know nothing about AutoIt. They tag every message with the
; name of their instance because the example gives both the same message callback,
; which gets the text only: the tag is what tells two messages apart.
;
; Surfaces follow DESIGN.md: graphite canvas, one accent for the primary action, rows
; instead of cards, monospace values.
; ===============================================================================================================================

Func _TwoInstances_WorkbenchHtml()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Two instances: left</title>'
    $sHtml &= '<style>'
    $sHtml &= '*{box-sizing:border-box}'
    $sHtml &= 'body{margin:0;height:100vh;font-family:"Segoe UI",Arial,sans-serif;font-size:14px;line-height:1.5;'
    $sHtml &= 'background:#16202e;color:#e8eaf0}'
    $sHtml &= '.wrap{padding:24px 28px}'
    $sHtml &= 'h2{margin:0 0 6px;font-size:15px;font-weight:600;letter-spacing:-0.01em}'
    $sHtml &= 'p.hint{margin:0 0 20px;font-size:12px;color:#93a3ba}'
    $sHtml &= 'p.space{margin-top:20px}'
    $sHtml &= '.row{display:flex;justify-content:space-between;gap:16px;padding:8px 0;border-bottom:1px solid #2f4258}'
    $sHtml &= '.label{color:#93a3ba}'
    $sHtml &= '.value{font-family:Consolas,"Courier New",monospace;font-variant-numeric:tabular-nums;text-align:right}'
    $sHtml &= 'button{display:block;width:100%;margin:0 0 10px;padding:9px 14px;border-radius:4px;border:1px solid #2f4258;'
    $sHtml &= 'background:transparent;color:#e8eaf0;font:inherit;text-align:left;cursor:pointer;'
    $sHtml &= 'transition:background-color 150ms,border-color 150ms}'
    $sHtml &= 'button:hover{border-color:#93a3ba}'
    $sHtml &= 'button.primary{background:#7fd88f;border-color:#7fd88f;color:#16202e;font-weight:600}'
    $sHtml &= 'button.primary:hover{background:#8fe19d}'
    $sHtml &= '@media (prefers-reduced-motion:reduce){button{transition:none}}'
    $sHtml &= '</style></head><body><div class="wrap">'
    $sHtml &= '<h2>Workbench: left instance</h2>'
    $sHtml &= '<p class="hint">Two browsers in one process. This one acts; the readout on the right shows what the host received.</p>'
    $sHtml &= '<div class="row"><span class="label">Instance</span><span class="value">left</span></div>'
    $sHtml &= '<div class="row"><span class="label">Messages posted by this page</span><span id="posted" class="value">0</span></div>'
    $sHtml &= '<div class="row"><span class="label">Dialogs asked by this page</span><span id="asked" class="value">0</span></div>'
    $sHtml &= '<div class="row"><span class="label">Script after alert()</span><span id="after" class="value">not asked</span></div>'
    $sHtml &= '<p class="hint space">Page buttons: click one, then read the right instance.</p>'
    $sHtml &= '<button id="post" class="primary">Post a message to the host - "left#n"</button>'
    $sHtml &= '<button id="alert">Ask alert() - "Left instance asks"</button>'
    $sHtml &= '</div>'
    $sHtml &= '<script>'
    $sHtml &= 'var posted=0,asked=0;'
    $sHtml &= 'function setText(id,t){document.getElementById(id).textContent=t;}'
    $sHtml &= 'function post(){posted+=1;setText("posted",String(posted));'
    $sHtml &= 'window.chrome.webview.postMessage("left#"+posted);}'
    $sHtml &= 'function ask(){asked+=1;setText("asked",String(asked));alert("Left instance asks");'
    $sHtml &= 'setText("after","after alert");}'
    $sHtml &= 'document.getElementById("post").addEventListener("click",post);'
    $sHtml &= 'document.getElementById("alert").addEventListener("click",ask);'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc   ; ==> _TwoInstances_WorkbenchHtml

; The readout has no button: the host writes its rows, and the right instance acts
; when a script calls post() or ask() from outside
Func _TwoInstances_ReadoutHtml()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Two instances: right</title>'
    $sHtml &= '<style>'
    $sHtml &= '*{box-sizing:border-box}'
    $sHtml &= 'body{margin:0;height:100vh;font-family:"Segoe UI",Arial,sans-serif;font-size:14px;line-height:1.5;'
    $sHtml &= 'background:#1e2c40;color:#e8eaf0}'
    $sHtml &= '.wrap{padding:24px 28px}'
    $sHtml &= 'h2{margin:0 0 6px;font-size:15px;font-weight:600;letter-spacing:-0.01em}'
    $sHtml &= 'p.hint{margin:0 0 16px;font-size:12px;color:#93a3ba}'
    $sHtml &= '.row{display:flex;justify-content:space-between;gap:12px;padding:5px 0;border-bottom:1px solid #2f4258}'
    $sHtml &= '.label{color:#93a3ba;white-space:nowrap}'
    $sHtml &= '.value{font-family:Consolas,"Courier New",monospace;font-variant-numeric:tabular-nums;text-align:right;'
    $sHtml &= 'white-space:nowrap}'
    $sHtml &= '#result{margin-top:14px;font-family:Consolas,"Courier New",monospace;font-size:13px;line-height:1.5;'
    $sHtml &= 'color:#93a3ba}'
    $sHtml &= '#result span{display:block}'
    $sHtml &= '#result .detail{color:#93a3ba;font-size:12px}'
    $sHtml &= '</style></head><body><div class="wrap">'
    $sHtml &= '<h2>Readout: right instance</h2>'
    $sHtml &= '<p class="hint">What the host received from both instances.</p>'
    $sHtml &= '<div id="log"><div id="empty" class="row"><span class="label">Received so far</span>'
    $sHtml &= '<span class="value">nothing yet</span></div></div>'
    $sHtml &= '<div id="result"></div>'
    $sHtml &= '</div>'
    $sHtml &= '<script>'
    $sHtml &= 'var posted=0;'
    $sHtml &= 'function post(){posted+=1;window.chrome.webview.postMessage("right#"+posted);}'
    $sHtml &= 'function ask(){alert("Right instance asks");}'
    $sHtml &= 'function logLine(l,v){var log=document.getElementById("log");'
    $sHtml &= 'var empty=document.getElementById("empty");if(empty){log.removeChild(empty);}'
    $sHtml &= 'var d=document.createElement("div");d.className="row";'
    $sHtml &= 'var a=document.createElement("span");a.className="label";a.textContent=l;'
    $sHtml &= 'var b=document.createElement("span");b.className="value";b.textContent=v;'
    $sHtml &= 'd.appendChild(a);d.appendChild(b);log.appendChild(d);'
    $sHtml &= 'while(log.children.length>16){log.removeChild(log.firstChild);}}'
    $sHtml &= 'function resetTwoInstances(){document.getElementById("log").innerHTML="";}'
    ; Two lines on purpose: the result or the note, then what it was measured with
    $sHtml &= 'function noteTwoInstances(t,v){var r=document.getElementById("result");r.style.color="#93a3ba";'
    $sHtml &= 'r.innerHTML="";var a=document.createElement("span");a.textContent=t;r.appendChild(a);'
    $sHtml &= 'var b=document.createElement("span");b.className="detail";b.textContent=v;r.appendChild(b);}'
    $sHtml &= 'function markTwoInstances(p,f,d){var r=document.getElementById("result");r.innerHTML="";'
    $sHtml &= 'var s=document.createElement("span");s.textContent="Proof before this picture: "+p+" passed, "+f+" failed";r.appendChild(s);'
    $sHtml &= 'var b=document.createElement("span");b.className="detail";b.textContent=d;r.appendChild(b);'
    $sHtml &= 'r.style.color=f?"#fca5a5":"#4ade80";}'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc   ; ==> _TwoInstances_ReadoutHtml

; ===============================================================================================================================
; The rows of the readout. The host collects them and hands them to the page when
; it is ready to show them; the page keeps the newest sixteen.
; ===============================================================================================================================

Global $g_iRows = 0
Global $g_aRowLabel[16]
Global $g_aRowValue[16]

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_Row
; Description ...: Collects one row of the readout; the newest sixteen are kept
; Remarks .......: A full collection drops its oldest row, as the page does on the screen.
; ===============================================================================================================================
Func _TwoInstances_Row($sLabel, $sValue)
    If $g_iRows >= UBound($g_aRowLabel) Then
        Local $i
        For $i = 0 To $g_iRows - 2
            $g_aRowLabel[$i] = $g_aRowLabel[$i + 1]
            $g_aRowValue[$i] = $g_aRowValue[$i + 1]
        Next
        $g_iRows -= 1
    EndIf
    $g_aRowLabel[$g_iRows] = $sLabel
    $g_aRowValue[$g_iRows] = $sValue
    $g_iRows += 1
EndFunc   ; ==> _TwoInstances_Row

; #FUNCTION# ====================================================================================================================
; Name ..........: _TwoInstances_ShowRows
; Description ...: Puts the collected rows onto the readout page
; Syntax ........: _TwoInstances_ShowRows($aRight, $iFrom [, $bReset = False])
; Remarks .......: $iFrom is the first row to show; $bReset empties the page first.
; ===============================================================================================================================
Func _TwoInstances_ShowRows($aRight, $iFrom = 0, $bReset = False)
    If $bReset Then _WebView2_ExecuteScript($aRight, "resetTwoInstances()")
    Local $i
    For $i = $iFrom To $g_iRows - 1
        _WebView2_ExecuteScript($aRight, "logLine(" & _WebView2_JsonQuote($g_aRowLabel[$i]) & "," & _
                _WebView2_JsonQuote($g_aRowValue[$i]) & ")")
    Next
EndFunc   ; ==> _TwoInstances_ShowRows

; The line under the rows of the readout: a note, or the result of the checks. Both
; take a second line with what they were measured with.
; ===============================================================================================================================
Func _TwoInstances_ShowNote($aRight, $sText, $sDetail)
    _WebView2_ExecuteScript($aRight, "noteTwoInstances(" & _WebView2_JsonQuote($sText) & "," & _
            _WebView2_JsonQuote($sDetail) & ")")
EndFunc   ; ==> _TwoInstances_ShowNote

Func _TwoInstances_ShowResult($aRight, $iPassed, $iFailed)
    Local $sDetail = "WebView2 " & _WebView2_GetVersion($aRight) & " - " & (@AutoItX64 ? "x64" : "x86") & " - helper DLL " & _
            ($__g_hWV2_HelperDll <> 0 ? "on" : "off")
    _WebView2_ExecuteScript($aRight, "markTwoInstances(" & $iPassed & "," & $iFailed & "," & _
            _WebView2_JsonQuote($sDetail) & ")")
EndFunc   ; ==> _TwoInstances_ShowResult

; ===============================================================================================================================
; End of TwoInstances_Page.au3
; ===============================================================================================================================
