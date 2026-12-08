#include-once

; #INDEX# =======================================================================================================================
; Title .........: NewWindow_Page (support file of Example_NewWindow.au3)
; Description ...: The demo page of the new window example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The page knows nothing about AutoIt: its buttons call the
; browser's own window.open() and write what comes back into the readout column. A
; blocked request shows as null, a window the runtime opened shows as [object Window]
; or the address of the new window. The left column asks, the right column shows the
; answer, the way a measurement bench separates input from readout. The three lines
; under the buttons are text, not code the page runs: the one line each policy takes
; in AutoIt. The checks of the example put what each policy made the page read between
; the two.
;
; Surfaces follow DESIGN.md: graphite canvas, one accent for the primary action, rows
; instead of cards, monospace values.
; ===============================================================================================================================

Func _NewWindow_Html()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>New windows</title>'
    $sHtml &= '<style>'
    $sHtml &= '*{box-sizing:border-box}'
    $sHtml &= 'body{margin:0;height:100vh;display:flex;font-family:"Segoe UI",Arial,sans-serif;'
    $sHtml &= 'font-size:14px;line-height:1.5;background:#16202e;color:#e8eaf0}'
    $sHtml &= '.left{flex:0 0 60%;padding:24px 28px;border-right:1px solid #2f4258}'
    $sHtml &= '.right{flex:1;padding:24px 28px;background:#1e2c40}'
    $sHtml &= 'h2{margin:0 0 6px;font-size:15px;font-weight:600;letter-spacing:-0.01em}'
    $sHtml &= 'p.hint{margin:0 0 20px;font-size:12px;color:#93a3ba}'
    $sHtml &= 'button{display:block;width:100%;margin:0 0 10px;padding:9px 14px;border-radius:4px;'
    $sHtml &= 'border:1px solid #2f4258;background:transparent;color:#e8eaf0;font:inherit;text-align:left;cursor:pointer;'
    $sHtml &= 'transition:background-color 150ms,border-color 150ms}'
    $sHtml &= 'button:hover{border-color:#93a3ba}'
    $sHtml &= 'button.primary{background:#7fd88f;border-color:#7fd88f;color:#16202e;font-weight:600}'
    $sHtml &= 'button.primary:hover{background:#8fe19d}'
    $sHtml &= '.row{display:flex;justify-content:space-between;gap:16px;padding:8px 0;border-bottom:1px solid #2f4258}'
    $sHtml &= '.label{color:#93a3ba}'
    $sHtml &= '.value{font-family:Consolas,"Courier New",monospace;font-variant-numeric:tabular-nums;text-align:right}'
    $sHtml &= '.calls{margin-top:28px}'
    $sHtml &= '.call{padding:8px 0;border-bottom:1px solid #2f4258}'
    $sHtml &= '.call span{display:block}'
    $sHtml &= '.call code{font-family:Consolas,"Courier New",monospace;font-size:12px;white-space:nowrap}'
    $sHtml &= '#policies-head{margin-top:16px;font-size:12px;color:#93a3ba;padding-bottom:4px}'
    $sHtml &= '#policies .prow{display:flex;justify-content:space-between;gap:12px;padding:3px 0;'
    $sHtml &= 'border-bottom:1px solid #2f4258;font-size:12px}'
    $sHtml &= '#policies .pvalue{font-family:Consolas,"Courier New",monospace;white-space:nowrap}'
    $sHtml &= '#result{margin-top:16px;color:#4ade80;font-family:Consolas,"Courier New",monospace;font-size:13px;'
    $sHtml &= 'line-height:1.5}'
    $sHtml &= '#result span{display:block}'
    $sHtml &= '#result .detail{color:#93a3ba;font-size:12px}'
    $sHtml &= '@media (prefers-reduced-motion:reduce){button{transition:none}}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<div class="left">'
    $sHtml &= '<h2>Workbench: new windows</h2>'
    $sHtml &= '<p class="hint">The page asks for a new window, AutoIt decides. No human click.</p>'
    $sHtml &= '<button id="open" class="primary">Ask for a new window - example.org/new-window-demo</button>'
    $sHtml &= '<button id="late">Ask for a new window after a short delay</button>'
    $sHtml &= '<button id="scheme">Ask for a non-web address - about:blank</button>'
    $sHtml &= '<div class="calls">'
    $sHtml &= '<div class="call"><span class="label">Block every new window</span><code>_WebView2_SetNewWindowPolicy($g_aWebView2)</code></div>'
    $sHtml &= '<div class="call"><span class="label">Let the runtime decide</span><code>_WebView2_SetNewWindowPolicy($g_aWebView2, "allow")</code></div>'
    $sHtml &= '<div class="call"><span class="label">A function decides per request</span><code>_WebView2_SetNewWindowPolicy($g_aWebView2, "_OnNewWindow")</code></div>'
    $sHtml &= '</div>'
    $sHtml &= '</div>'
    $sHtml &= '<div class="right">'
    $sHtml &= '<h2>Readout</h2>'
    $sHtml &= '<p class="hint">What the page received from window.open().</p>'
    $sHtml &= '<div class="row"><span class="label">window.open() returned</span><span id="open-out" class="value">not asked</span></div>'
    $sHtml &= '<div class="row"><span class="label">window.open() after a delay returned</span><span id="late-out" class="value">not asked</span></div>'
    $sHtml &= '<div id="policies-head">What each policy made the page read</div><div id="policies"></div>'
    $sHtml &= '<div id="result">ready</div>'
    $sHtml &= '</div>'
    $sHtml &= '<script>'
    $sHtml &= 'function setText(id,t){document.getElementById(id).textContent=t;}'
    $sHtml &= 'function policyRows(rows){var box=document.getElementById("policies");'
    $sHtml &= 'for(var i=0;i<rows.length;i++){var d=document.createElement("div");d.className="prow";'
    $sHtml &= 'var a=document.createElement("span");a.textContent=rows[i][0];'
    $sHtml &= 'var b=document.createElement("span");b.className="pvalue";b.textContent=rows[i][1];'
    $sHtml &= 'd.appendChild(a);d.appendChild(b);box.appendChild(d);}}'
    $sHtml &= 'function openNow(){setText("open-out",String(window.open("https://example.org/new-window-demo")));}'
    $sHtml &= 'function openScheme(){setText("open-out",String(window.open("about:blank")));}'
    $sHtml &= 'function startTimedWindow(){setTimeout(function(){'
    $sHtml &= 'setText("late-out",String(window.open("https://example.org/new-window-demo")));},300);}'
    ; Two lines on purpose: the result, then what it was measured with
    $sHtml &= 'function markNewWindows(p,f,d){var r=document.getElementById("result");r.innerHTML="";'
    $sHtml &= 'var s=document.createElement("span");s.textContent="Proof before this picture: "+p+" passed, "+f+" failed";r.appendChild(s);'
    $sHtml &= 'var b=document.createElement("span");b.className="detail";b.textContent=d;r.appendChild(b);'
    $sHtml &= 'r.style.color=f?"#fca5a5":"#4ade80";}'
    $sHtml &= 'document.getElementById("open").addEventListener("click",openNow);'
    $sHtml &= 'document.getElementById("late").addEventListener("click",startTimedWindow);'
    $sHtml &= 'document.getElementById("scheme").addEventListener("click",openScheme);'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc   ; ==> _NewWindow_Html

; ===============================================================================================================================
; End of NewWindow_Page.au3
; ===============================================================================================================================
