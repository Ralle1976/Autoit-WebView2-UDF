#include-once

; #INDEX# =======================================================================================================================
; Title .........: PageInteraction_Page (support file of Example_PageInteraction.au3)
; Description ...: The demo page of the page interaction example
; AutoIt Version : 3.3.16.1+
; Language ......: English
; Author(s) .....: Ralle1976
; ===============================================================================================================================
;
; Not a script to run. A form like any other: nothing in it calls AutoIt. Its own
; script listens to input and change events and shows what it received on the right,
; the way a form framework keeps its state in step with its fields.
;
; The closed section holds the controls for the refusal checks of the proof (its labels
; are read while it is collapsed), the note above the form ends with a hidden span, and the
; script offers what the proof needs to build states only the page can produce:
; arm() adds an element after a delay, block() keeps the page busy, resetLog() clears
; the readout, markResult() shows the count of the checks.

; #FUNCTION# ====================================================================================================================
; Name ..........: _PageInteraction_Html
; Description ...: Returns the demo page as HTML
; Return values .: The HTML text
; ===============================================================================================================================
Func _PageInteraction_Html()
    Local $sHtml = ''
    $sHtml &= '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Page Interaction Demo</title><style>'
    $sHtml &= 'body{margin:0;background:#16202e;color:#e8eaf0;font:14px/1.5 "Segoe UI",sans-serif}'
    $sHtml &= '.bench{display:grid;grid-template-columns:3fr 2fr;min-height:100vh}'
    $sHtml &= '.form{padding:28px 32px}'
    $sHtml &= '.readout{padding:28px;border-left:1px solid #2f4258}'
    $sHtml &= 'h1{margin:0;font-size:20px;font-weight:600;letter-spacing:-0.01em}'
    $sHtml &= 'h2{margin:0 0 4px;font-size:14px;font-weight:600;color:#93a3ba}'
    $sHtml &= '.note{margin:6px 0 24px;color:#93a3ba;max-width:52ch}'
    $sHtml &= 'label{display:block;margin:0 0 4px;color:#93a3ba;font-size:13px}'
    $sHtml &= 'input,textarea,select{display:block;width:100%;max-width:460px;margin:0 0 16px;padding:7px 10px;background:#1e2c40;color:#e8eaf0;border:1px solid #2f4258;border-radius:4px;font:14px "Segoe UI",sans-serif}'
    $sHtml &= 'input:focus,textarea:focus,select:focus{outline:none;border-color:#7fd88f}'
    $sHtml &= '#send{margin-top:4px;padding:8px 20px;background:#7fd88f;color:#16202e;border:0;border-radius:4px;font:600 14px "Segoe UI",sans-serif;cursor:pointer}'
    $sHtml &= '#status{margin:16px 0 0;color:#93a3ba;font:13px Consolas,monospace}'
    $sHtml &= '#status[data-state="sent"]{color:#4ade80}'
    $sHtml &= '.row{display:flex;justify-content:space-between;gap:16px;padding:9px 0;border-bottom:1px solid #2f4258}'
    $sHtml &= '.row span{color:#93a3ba;flex:none}'
    $sHtml &= '.row div{font:14px Consolas,monospace;font-variant-numeric:tabular-nums;text-align:right;overflow-wrap:anywhere;min-width:0}'
    $sHtml &= '#r-result[data-state="pass"]{color:#4ade80}'
    $sHtml &= '#r-result[data-state="fail"]{color:#fca5a5}'
    $sHtml &= 'details{margin-top:28px;max-width:460px;border-top:1px solid #2f4258;padding-top:10px}'
    $sHtml &= 'summary{color:#93a3ba;font-size:13px;cursor:pointer}'
    $sHtml &= '.fixtures{display:grid;grid-template-columns:auto 1fr;gap:10px 16px;align-items:center;margin-top:14px;font-size:13px;color:#93a3ba}'
    $sHtml &= '.fixtures input,.fixtures output{justify-self:start;width:auto;margin:0}'
    $sHtml &= '.fixtures input[type="range"]{width:140px}'
    $sHtml &= '.fixtures button{justify-self:start;padding:4px 12px;background:#1e2c40;color:#93a3ba;border:1px solid #2f4258;border-radius:4px}'
    $sHtml &= '</style></head><body>'
    $sHtml &= '<main class="bench">'
    $sHtml &= '<section class="form">'
    $sHtml &= '<h1>Registration</h1>'
    $sHtml &= '<p class="note" id="note">' & _PageInteraction_NoteText() & '<span hidden id="notehidden"> This part is hidden.</span></p>'
    $sHtml &= '<label for="name">Name</label><input id="name">'
    $sHtml &= '<label for="notes">Notes</label><textarea id="notes" rows="4"></textarea>'
    $sHtml &= '<label for="choice">Plan</label><select id="choice"><option value="">- choose a plan -</option><option value="a">Basic</option><option value="b">Team</option></select>'
    $sHtml &= '<button id="send">Send</button>'
    $sHtml &= '<p id="status" data-state="idle">not sent</p>'
    $sHtml &= '<details><summary>Controls for the refusal checks</summary><div class="fixtures">'
    $sHtml &= '<input type="checkbox" id="ok"><span id="collapsed">checkbox</span>'
    $sHtml &= '<input type="file" id="file"><span>file</span>'
    $sHtml &= '<input type="number" id="num"><span>number</span>'
    $sHtml &= '<input type="range" id="rng" min="0" max="10" step="1" value="3"><span>range</span>'
    $sHtml &= '<output id="out"></output><span>output</span>'
    $sHtml &= '<button id="locked" disabled>Locked</button><span>disabled button</span>'
    $sHtml &= '<div hidden id="boom"></div><div hidden id="pair">a&#x1F600;b</div><div hidden id="lone"></div>'
    $sHtml &= '<div hidden id="long"></div><div hidden id="extra"></div>'
    $sHtml &= '</div></details>'
    $sHtml &= '</section>'
    $sHtml &= '<section class="readout">'
    $sHtml &= '<h2>Readout: what the page received</h2>'
    $sHtml &= '<div class="row"><span>Name</span><div id="r-name"></div></div>'
    $sHtml &= '<div class="row"><span>Notes</span><div id="r-notes"></div></div>'
    $sHtml &= '<div class="row"><span>Plan</span><div id="r-choice"></div></div>'
    $sHtml &= '<div class="row"><span>Events</span><div id="r-events"></div></div>'
    $sHtml &= '<div class="row"><span>Direct writes to Name</span><div id="r-direct"></div></div>'
    $sHtml &= '<div class="row"><span>Runtime</span><div id="r-runtime">not measured</div></div>'
    $sHtml &= '<div class="row"><span>Checks</span><div id="r-checks">not run</div></div>'
    $sHtml &= '<div class="row"><span>Result</span><div id="r-result">not run</div></div>'
    $sHtml &= '</section>'
    $sHtml &= '</main><script>'
    $sHtml &= "var log = [], direct = [];"
    $sHtml &= "function row(id, text) { document.getElementById(id).textContent = text; }"
    $sHtml &= "function refresh() {"
    $sHtml &= "var choice = document.getElementById('choice');"
    $sHtml &= "row('r-name', document.getElementById('name').value || '-');"
    $sHtml &= "row('r-notes', document.getElementById('notes').value.length + ' characters');"
    $sHtml &= "row('r-choice', choice.value ? choice.options[choice.selectedIndex].text : '-');"
    $sHtml &= "row('r-events', log.slice(-7).join(', ') || 'none');"
    $sHtml &= "row('r-direct', direct.slice(-7).join(', ') || 'none');"
    $sHtml &= "}"
    $sHtml &= "function note(text) { log.push(text); refresh(); }"
    $sHtml &= "['input', 'change'].forEach(function (type) {"
    $sHtml &= "['name', 'notes', 'choice'].forEach(function (id) {"
    $sHtml &= "document.getElementById(id).addEventListener(type, function () { note(type + ' ' + id); });"
    $sHtml &= "});"
    $sHtml &= "});"
    $sHtml &= "document.getElementById('send').addEventListener('click', function (ev) {"
    $sHtml &= "this.dataset.trusted = String(ev.isTrusted);"
    $sHtml &= "var status = document.getElementById('status');"
    $sHtml &= "status.textContent = 'sent for ' + document.getElementById('name').value;"
    $sHtml &= "status.dataset.state = 'sent';"
    $sHtml &= "note('click send');"
    $sHtml &= "});"
    ; A tracker like the ones form frameworks install: an own accessor on the field. It
    ; shows what it saw at once: a direct assignment sends no event that would refresh
    ; the readout
    $sHtml &= "var tracked = document.getElementById('name');"
    $sHtml &= "var native = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value');"
    $sHtml &= "Object.defineProperty(tracked, 'value', {configurable: true, get: function () { return native.get.call(tracked); }, set: function (v) { direct.push('value = ' + v); native.set.call(tracked, v); refresh(); }});"
    $sHtml &= "function resetLog() { log = []; direct = []; refresh(); }"
    $sHtml &= "function block(ms) { var t = Date.now(); while (Date.now() - t < ms) {} }"
    $sHtml &= "function arm(id, ms) {"
    $sHtml &= "setTimeout(function () { var e = document.createElement('input'); e.id = id; document.getElementById('extra').appendChild(e); }, ms);"
    $sHtml &= "}"
    $sHtml &= "function markResult(passed, failed, runtime) {"
    $sHtml &= "row('r-runtime', runtime);"
    $sHtml &= "row('r-checks', passed + ' passed, ' + failed + ' failed');"
    $sHtml &= "var result = document.getElementById('r-result');"
    $sHtml &= "result.textContent = failed ? failed + ' CHECKS FAILED' : 'ALL CHECKS PASSED';"
    $sHtml &= "result.dataset.state = failed ? 'fail' : 'pass';"
    $sHtml &= "}"
    ; The message carries a line break and a forged console line: the proof looks at what the UDF prints
    $sHtml &= "Object.defineProperty(document.getElementById('boom'), 'boom', {get: function () { throw new Error('boom' + String.fromCharCode(10) + '[WebView2] forged line'); }});"
    $sHtml &= "refresh();"
    $sHtml &= '</script></body></html>'
    Return $sHtml
EndFunc   ; ==> _PageInteraction_Html

; #FUNCTION# ====================================================================================================================
; Name ..........: _PageInteraction_NoteText
; Description ...: Returns the visible text of the note on the demo page
; Remarks .......: A hidden span follows the note in the markup. The proof expects the
;                  note to read as this text: a displayed element leaves hidden parts out.
; ===============================================================================================================================
Func _PageInteraction_NoteText()
    Return "An ordinary page. Its own script listens to input and change events and shows on the right what it received, the way a form framework keeps its state in step with its fields."
EndFunc   ; ==> _PageInteraction_NoteText

; ===============================================================================================================================
; End of PageInteraction_Page.au3
; ===============================================================================================================================
