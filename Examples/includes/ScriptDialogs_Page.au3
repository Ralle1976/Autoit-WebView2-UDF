#include-once

; #INDEX# =======================================================================================================================
; Title .........: ScriptDialogs_Page (support file of Example_ScriptDialogs.au3)
; Description ...: The demo page of the script dialog example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The page knows nothing about AutoIt: it calls the browser's own
; confirm(), prompt() and alert() and writes what comes back into its readout column.
; The left column asks, the right column shows the answer, the way a measurement bench
; separates input from readout.
;
; Surfaces follow DESIGN.md: graphite canvas, one accent for the primary action, rows
; instead of cards, monospace values.
; ===============================================================================================================================

Func _ScriptDialogs_Html()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Script dialogs</title>'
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
    $sHtml &= '#result{margin-top:20px;color:#4ade80;font-family:Consolas,monospace;font-size:13px}'
    $sHtml &= '@media (prefers-reduced-motion:reduce){button{transition:none}}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<div class="left">'
    $sHtml &= '<h2>Workbench: script dialogs</h2>'
    $sHtml &= '<p class="hint">The page asks, AutoIt answers. No human click.</p>'
    $sHtml &= '<button id="order" class="primary">Ask confirm() - "Place order?"</button>'
    $sHtml &= '<button id="name">Ask prompt() - "Your name?"</button>'
    $sHtml &= '<button id="alert">Ask alert() - "Saved"</button>'
    $sHtml &= '<button id="hostile">Ask confirm() with quotes, backslash and line feed</button>'
    $sHtml &= '</div>'
    $sHtml &= '<div class="right">'
    $sHtml &= '<h2>Readout</h2>'
    $sHtml &= '<p class="hint">What the page received from confirm(), prompt() and alert().</p>'
    $sHtml &= '<div class="row"><span class="label">confirm() returned</span><span id="confirm-out" class="value">not asked</span></div>'
    $sHtml &= '<div class="row"><span class="label">prompt() returned</span><span id="prompt-out" class="value">not asked</span></div>'
    $sHtml &= '<div class="row"><span class="label">alert() completed</span><span id="alert-out" class="value">not asked</span></div>'
    $sHtml &= '<div class="row"><span class="label">confirm() after a hostile message</span><span id="hostile-out" class="value">not asked</span></div>'
    $sHtml &= '<div class="row"><span class="label">confirm() during a wait</span><span id="timed-out" class="value">not asked</span></div>'
    $sHtml &= '<div id="result">ready</div>'
    $sHtml &= '</div>'
    $sHtml &= '<script>'
    $sHtml &= 'function setText(id,t){document.getElementById(id).textContent=t;}'
    $sHtml &= 'function askConfirm(){var r=confirm("Place order?");setText("confirm-out",String(r));}'
    $sHtml &= 'function askPrompt(){var r=prompt("Your name?","Ada");setText("prompt-out",r===null?"null":r);}'
    $sHtml &= 'function askAlert(){alert("Saved");setText("alert-out","after alert");}'
    $sHtml &= 'function askHostile(t){var r=confirm(t);setText("hostile-out",String(r));}'
    $sHtml &= 'function startTimedDialog(){setTimeout(function(){var r=confirm("Timed check?");'
    $sHtml &= 'setText("timed-out",String(r));},300);}'
    $sHtml &= 'function markDialogs(p,f,v){setText("result","Proof: "+p+" passed, "+f+" failed - WebView2 "+v);}'
    $sHtml &= 'document.getElementById("order").addEventListener("click",askConfirm);'
    $sHtml &= 'document.getElementById("name").addEventListener("click",askPrompt);'
    $sHtml &= 'document.getElementById("alert").addEventListener("click",askAlert);'
    $sHtml &= 'document.getElementById("hostile").addEventListener("click",function(){'
    $sHtml &= 'askHostile("a\"b\\c"+"\n"+"z");});'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc   ; ==> _ScriptDialogs_Html

; ===============================================================================================================================
; End of ScriptDialogs_Page.au3
; ===============================================================================================================================
