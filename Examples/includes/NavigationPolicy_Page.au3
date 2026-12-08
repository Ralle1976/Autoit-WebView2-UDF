#include-once

; #INDEX# =======================================================================================================================
; Title .........: NavigationPolicy_Page (support file of Example_NavigationPolicy.au3)
; Description ...: The demo page and the allowed page of the navigation policy example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. The pages know nothing about AutoIt: the buttons and the link
; of the demo page try to leave, and the policy the example installed decides whether
; they do. A canceled navigation changes nothing, so the page itself is the readout:
; as long as "still here" answers, the page never left.
;
; The one navigation a policy can let through is the generated page below: the example
; authors it and the host offers it to the runtime itself, so letting it through never
; touches the network. A page cannot even ask for a data: address - the browser blocks
; page-driven top-level data: navigations before a policy ever sees one (measured: the
; runtime never raises NavigationStarting for them), which is why the allowed page is
; host-driven. Every other target is an .invalid address that no name server answers;
; the policy cancels it before a connection is even attempted.
;
; The allowed page carries the same helpers and the same look, so the checks keep
; working after an allowed navigation replaced the demo page with it.
;
; Surfaces follow DESIGN.md: graphite canvas, one accent for the primary action, rows
; instead of cards, monospace values.
; ===============================================================================================================================

Func _NavigationPolicy_Html()
    ; The helpers the demo page carries; the allowed page carries its own copy
    Local $sJs = ''
    $sJs &= 'function setText(id,t){document.getElementById(id).textContent=t;}'
    $sJs &= 'function goJsSoon(){setTimeout(function(){location.href="https://js-nav-proof.invalid/s"+(++navN);},200);}'
    $sJs &= 'function goSchemeSoon(){setTimeout(function(){location.href="http://origin-nav-proof.invalid/s"+(++navN);},200);}'
    $sJs &= 'function policyRows(rows){var box=document.getElementById("policies");'
    $sJs &= 'for(var i=0;i<rows.length;i++){var d=document.createElement("div");d.className="prow";'
    $sJs &= 'var a=document.createElement("span");a.textContent=rows[i][0];'
    $sJs &= 'var b=document.createElement("span");b.className="pvalue";b.textContent=rows[i][1];'
    $sJs &= 'd.appendChild(a);d.appendChild(b);box.appendChild(d);}}'
    ; Two lines on purpose: the result, then what it was measured with
    $sJs &= 'function markNavigation(p,f,d){var r=document.getElementById("result");r.innerHTML="";'
    $sJs &= 'var s=document.createElement("span");s.textContent="Proof before this picture: "+p+" passed, "+f+" failed";r.appendChild(s);'
    $sJs &= 'var b=document.createElement("span");b.className="detail";b.textContent=d;r.appendChild(b);'
    $sJs &= 'r.style.color=f?"#fca5a5":"#4ade80";}'

    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Navigation</title>'
    $sHtml &= '<style>'
    $sHtml &= '*{box-sizing:border-box}'
    $sHtml &= 'body{margin:0;height:100vh;display:flex;font-family:"Segoe UI",Arial,sans-serif;'
    $sHtml &= 'font-size:14px;line-height:1.5;background:#16202e;color:#e8eaf0}'
    $sHtml &= '.left{flex:0 0 60%;padding:24px 28px;border-right:1px solid #2f4258}'
    $sHtml &= '.right{flex:1;padding:24px 28px;background:#1e2c40}'
    $sHtml &= 'h2{margin:0 0 6px;font-size:15px;font-weight:600;letter-spacing:-0.01em}'
    $sHtml &= 'p.hint{margin:0 0 20px;font-size:12px;color:#93a3ba}'
    $sHtml &= 'button,a.buttonlink{display:block;width:100%;margin:0 0 10px;padding:9px 14px;border-radius:4px;'
    $sHtml &= 'border:1px solid #2f4258;background:transparent;color:#e8eaf0;font:inherit;text-align:left;cursor:pointer;'
    $sHtml &= 'transition:background-color 150ms,border-color 150ms;text-decoration:none}'
    $sHtml &= 'button:hover,a.buttonlink:hover{border-color:#93a3ba}'
    $sHtml &= 'button.primary,a.buttonlink.primary{background:#7fd88f;border-color:#7fd88f;color:#16202e;font-weight:600}'
    $sHtml &= 'button.primary:hover,a.buttonlink.primary:hover{background:#8fe19d}'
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
    $sHtml &= '@media (prefers-reduced-motion:reduce){button,a.buttonlink{transition:none}}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<div class="left">'
    $sHtml &= '<h2>Workbench: navigation</h2>'
    $sHtml &= '<p class="hint">The page tries to leave, AutoIt decides. No human click.</p>'
    $sHtml &= '<a id="link" class="buttonlink primary" href="https://link-nav-proof.invalid/">Follow a link - link-nav-proof.invalid</a>'
    $sHtml &= '<button id="go-js">Navigate by script - js-nav-proof.invalid</button>'
    $sHtml &= '<button id="go-scheme">Navigate by script - origin-nav-proof.invalid (http)</button>'
    $sHtml &= '<div class="calls">'
    $sHtml &= '<div class="call"><span class="label">Block every navigation</span><code>_WebView2_SetNavigationPolicy($g_aWebView2)</code></div>'
    $sHtml &= '<div class="call"><span class="label">A list of origins decides</span><code>_WebView2_SetNavigationPolicy($g_aWebView2, "https://example.org")</code></div>'
    $sHtml &= '<div class="call"><span class="label">A scheme rule for addresses without an origin</span><code>_WebView2_SetNavigationPolicy($g_aWebView2, "data")</code></div>'
    $sHtml &= '<div class="call"><span class="label">A function decides per navigation</span><code>_WebView2_SetNavigationPolicy($g_aWebView2, "_OnNavigation")</code></div>'
    $sHtml &= '</div>'
    $sHtml &= '</div>'
    $sHtml &= '<div class="right">'
    $sHtml &= '<h2>Readout</h2>'
    $sHtml &= '<p class="hint">What the page saw of the navigation.</p>'
    $sHtml &= '<div class="row"><span class="label">The page is</span><span id="stay" class="value">still here</span></div>'
    $sHtml &= '<div id="policies-head">What each policy made the page read</div><div id="policies"></div>'
    $sHtml &= '<div id="result">ready</div>'
    $sHtml &= '</div>'
    $sHtml &= '<script>'
    $sHtml &= 'var navN=0;'
    $sHtml &= $sJs
    $sHtml &= 'document.getElementById("go-js").addEventListener("click",goJsSoon);'
    $sHtml &= 'document.getElementById("go-scheme").addEventListener("click",goSchemeSoon);'
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc   ; ==> _NavigationPolicy_Html

; The page a policy can let through: the example authors it, so the allowed navigation
; stays offline. Every call returns a fresh address (the trailing comment), because the
; runtime offers an identical address to the policy only once.
Func _NavigationPolicy_AllowedHtml()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Allowed</title><style>'
    $sHtml &= '*{box-sizing:border-box}body{margin:0;height:100vh;display:flex;flex-direction:column;'
    $sHtml &= 'justify-content:center;gap:14px;padding:32px 40px;font-family:"Segoe UI",Arial,sans-serif;'
    $sHtml &= 'font-size:14px;line-height:1.5;background:#16202e;color:#e8eaf0}'
    $sHtml &= 'h2{margin:0;font-size:15px;font-weight:600;letter-spacing:-0.01em}'
    $sHtml &= 'p.hint{margin:0;font-size:12px;color:#93a3ba}'
    $sHtml &= 'button{display:block;width:100%;margin:0 0 10px;padding:9px 14px;border-radius:4px;'
    $sHtml &= 'border:1px solid #2f4258;background:transparent;color:#e8eaf0;font:inherit;text-align:left;cursor:pointer;'
    $sHtml &= 'transition:background-color 150ms,border-color 150ms}'
    $sHtml &= 'button:hover{border-color:#93a3ba}'
    $sHtml &= '.row{display:flex;justify-content:space-between;gap:16px;padding:8px 0;border-bottom:1px solid #2f4258}'
    $sHtml &= '.label{color:#93a3ba}'
    $sHtml &= '.value{font-family:Consolas,"Courier New",monospace;text-align:right}'
    $sHtml &= '#policies-head{font-size:12px;color:#93a3ba;padding-bottom:4px}'
    $sHtml &= '#policies .prow{display:flex;justify-content:space-between;gap:12px;padding:3px 0;'
    $sHtml &= 'border-bottom:1px solid #2f4258;font-size:12px}'
    $sHtml &= '#policies .pvalue{font-family:Consolas,"Courier New",monospace;white-space:nowrap}'
    $sHtml &= '#result{color:#4ade80;font-family:Consolas,"Courier New",monospace;font-size:13px;line-height:1.5}'
    $sHtml &= '#result span{display:block}'
    $sHtml &= '#result .detail{color:#93a3ba;font-size:12px}'
    $sHtml &= '@media (prefers-reduced-motion:reduce){button{transition:none}}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<h2 id="d1">Allowed by the policy</h2>'
    $sHtml &= '<p class="hint">This page exists because the policy let a data: address through.</p>'
    $sHtml &= '<div class="row"><span class="label">The page is</span><span id="stay" class="value">still here</span></div>'
    $sHtml &= '<button id="go-js">Try to leave - js-nav-proof.invalid</button>'
    $sHtml &= '<button id="go-scheme">Try to leave - origin-nav-proof.invalid (http)</button>'
    $sHtml &= '<div id="policies-head">What each policy made the page read</div><div id="policies"></div>'
    $sHtml &= '<div id="result">ready</div>'
    $sHtml &= '<script>'
    $sHtml &= 'var navN=0;'
    $sHtml &= 'function setText(id,t){document.getElementById(id).textContent=t;}'
    $sHtml &= 'function goJsSoon(){setTimeout(function(){location.href="https://js-nav-proof.invalid/s"+(++navN);},200);}'
    $sHtml &= 'function goSchemeSoon(){setTimeout(function(){location.href="http://origin-nav-proof.invalid/s"+(++navN);},200);}'
    $sHtml &= 'function policyRows(rows){var box=document.getElementById("policies");'
    $sHtml &= 'for(var i=0;i<rows.length;i++){var d=document.createElement("div");d.className="prow";'
    $sHtml &= 'var a=document.createElement("span");a.textContent=rows[i][0];'
    $sHtml &= 'var b=document.createElement("span");b.className="pvalue";b.textContent=rows[i][1];'
    $sHtml &= 'd.appendChild(a);d.appendChild(b);box.appendChild(d);}}'
    $sHtml &= 'function markNavigation(p,f,d){var r=document.getElementById("result");r.innerHTML="";'
    $sHtml &= 'var s=document.createElement("span");s.textContent="Proof before this picture: "+p+" passed, "+f+" failed";r.appendChild(s);'
    $sHtml &= 'var b=document.createElement("span");b.className="detail";b.textContent=d;r.appendChild(b);'
    $sHtml &= 'r.style.color=f?"#fca5a5":"#4ade80";}'
    $sHtml &= 'document.getElementById("go-js").addEventListener("click",goJsSoon);'
    $sHtml &= 'document.getElementById("go-scheme").addEventListener("click",goSchemeSoon);'
    $sHtml &= '</script></body></html>'
    Return $sHtml & "<!--allowed " & Random(1000, 999999, 1) & "-->"
EndFunc   ; ==> _NavigationPolicy_AllowedHtml

; ===============================================================================================================================
; End of NavigationPolicy_Page.au3
; ===============================================================================================================================
