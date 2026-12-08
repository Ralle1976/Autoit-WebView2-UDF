/**
 * Offline tests for the JavaScript side of the WebView2 bridge.
 *
 * - parses every shipped .js file (syntax gate, no network)
 * - runs SQLiteManager/ui/scripts.js against a minimal DOM shim and throws
 *   hostile database metadata at it (regression tests for the stored-XSS fixes)
 * - enforces static rules for script-string escaping in the AutoIt sources
 *
 * Usage: node tests/lib/js-bridge-tests.js
 */
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.resolve(__dirname, '..', '..');

// ---------------------------------------------------------------------------
// Minimal DOM shim (only what scripts.js touches)
// ---------------------------------------------------------------------------

class FakeClassList {
    constructor() { this.set = new Set(); }
    add(c) { this.set.add(c); }
    remove(c) { this.set.delete(c); }
    toggle(c) { if (this.set.has(c)) this.set.delete(c); else this.set.add(c); }
    contains(c) { return this.set.has(c); }
}

class FakeElement {
    constructor(tag) {
        this.tagName = String(tag).toUpperCase();
        this.className = '';
        this.id = '';
        this.children = [];
        this.dataset = {};
        this.style = { setProperty() {}, display: '' };
        this.classList = new FakeClassList();
        this.value = '';
        this.selectionStart = 0;
        this.selectionEnd = 0;
        this.scrollTop = 0;
        this.scrollLeft = 0;
        this.onclick = null;
        this._text = '';
        this._html = '';
        this.htmlWrites = [];
        this.attributes = new Map();
    }

    appendChild(child) { this.children.push(child); return child; }
    append(child) { if (typeof child === 'string') this._text += child; else this.children.push(child); }
    setAttribute(name, value) { this.attributes.set(name, String(value)); }
    getAttribute(name) { return this.attributes.has(name) ? this.attributes.get(name) : null; }
    querySelector() { return null; }
    querySelectorAll() { return []; }
    addEventListener() {}
    closest() { return null; }

    set innerHTML(v) { this._html = String(v); this.htmlWrites.push(this._html); this.children = []; }
    get innerHTML() { return this._html; }

    set textContent(v) { this._text = String(v); this.children = []; }
    get textContent() {
        return this._text + this.children.map(c => c.textContent).join('');
    }

    *walk() {
        yield this;
        for (const child of this.children) yield* child.walk();
    }
}

function createDom() {
    const byId = new Map();
    const bySelector = new Map();
    const document = {
        body: new FakeElement('body'),
        documentElement: new FakeElement('html'),
        createElement: tag => new FakeElement(tag),
        createTextNode: text => {
            const node = new FakeElement('#text');
            node.textContent = text;
            return node;
        },
        getElementById(id) {
            if (!byId.has(id)) {
                const el = new FakeElement('div');
                el.id = id;
                byId.set(id, el);
            }
            return byId.get(id);
        },
        querySelector(selector) {
            if (selector === '.load-more-container' || selector === '.result-stats' || selector === '.erd-diagram') {
                return null; // optional nodes - scripts.js guards these
            }
            if (!bySelector.has(selector)) bySelector.set(selector, new FakeElement('div'));
            return bySelector.get(selector);
        },
        querySelectorAll() { return []; },
        addEventListener() {}
    };
    return { document, byId, window: { document } };
}

function loadScriptsJs() {
    const dom = createDom();
    const sandbox = {
        document: dom.document,
        window: dom.window,
        console: { log() {}, warn() {}, error() {} },
        setTimeout: () => 0,
        clearTimeout: () => {},
        Date,
        JSON,
        Math,
        String,
        Number,
        RegExp
    };
    dom.window.document = dom.document;
    const code = fs.readFileSync(path.join(ROOT, 'SQLiteManager', 'ui', 'scripts.js'), 'utf8');
    vm.createContext(sandbox);
    vm.runInContext(code, sandbox, { filename: 'SQLiteManager/ui/scripts.js' });
    return { sandbox, dom };
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

let failures = 0;
let passes = 0;

function check(name, fn) {
    try {
        fn();
        passes++;
        console.log(`PASS  ${name}`);
    } catch (err) {
        failures++;
        console.error(`FAIL  ${name}: ${err.message}`);
    }
}

function assert(condition, message) {
    if (!condition) throw new Error(message || 'assertion failed');
}

function htmlOf(el) {
    return [...el.walk()].map(e => e._html).join('\n');
}

function walkFiles(dir, ext, acc = []) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
        if (entry.name === '.git' || entry.name === 'node_modules') continue;
        const full = path.join(dir, entry.name);
        if (entry.isDirectory()) walkFiles(full, ext, acc);
        else if (entry.name.toLowerCase().endsWith(ext)) acc.push(full);
    }
    return acc;
}

const HOSTILE_NAME = 'evil<img src=x onerror=alert(1)>"\'';
const HOSTILE_COL = 'col"</span><script>alert(1)</script>';

function hostileSchema() {
    return [{
        n: HOSTILE_NAME,
        t: 'table',
        cols: [{ n: HOSTILE_COL, t: 'TEXT', pk: 1, nn: 1 }],
        fk: [{ from: HOSTILE_COL, to: HOSTILE_NAME + '.id' }],
        idx: [{ n: 'idx_' + HOSTILE_NAME, u: 1 }]
    }];
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

function testSyntax() {
    const files = walkFiles(ROOT, '.js');
    const errors = [];
    for (const file of files) {
        const code = fs.readFileSync(file, 'utf8');
        try {
            new vm.Script(code, { filename: file });
        } catch (err) {
            errors.push(`${path.relative(ROOT, file)}: ${err.message}`);
        }
    }
    assert(errors.length === 0, `syntax errors:\n${errors.join('\n')}`);
    console.log(`      parsed ${files.length} JS files`);
}

function testEscaping() {
    const { sandbox } = loadScriptsJs();
    assert(sandbox.esc('<img src=x>') === '&lt;img src=x&gt;', 'esc() must escape angle brackets');
    assert(sandbox.esc('a&b') === 'a&amp;b', 'esc() must escape ampersand');
    assert(sandbox.escAttr('a"b\'c') === 'a&quot;b&#39;c', 'escAttr() must escape quotes');
    assert(sandbox.esc(null) === '', 'esc(null) must return empty string');
}

function testRenderSchema() {
    const { sandbox, dom } = loadScriptsJs();
    sandbox.setSchema(hostileSchema());

    const container = dom.document.getElementById('schema');
    const html = htmlOf(container);
    assert(!/<img/i.test(html), 'renderSchema must not emit <img> from table names');
    assert(!/onerror/i.test(html), 'renderSchema must not emit event handlers from table names');

    const nodes = [...container.walk()];
    const nameNode = nodes.find(n => n.className === 'table-name');
    assert(nameNode && nameNode.textContent === HOSTILE_NAME, 'table name must be rendered verbatim as text');

    const header = nodes.find(n => n.className === 'table-header');
    assert(header && typeof header.onclick === 'function', 'table header must use a DOM handler, not inline HTML');
    assert(header.dataset.name === HOSTILE_NAME, 'dataset.name must keep the raw name');

    const buttons = nodes.filter(n => n.tagName === 'BUTTON');
    assert(buttons.length === 2, 'two action buttons expected');
    assert(buttons.every(b => typeof b.onclick === 'function'), 'buttons must not rely on inline handlers');
}

function testShowTableInfo() {
    const { sandbox, dom } = loadScriptsJs();
    sandbox.setSchema(hostileSchema());
    sandbox.showTableInfo(HOSTILE_NAME);

    const box = dom.document.getElementById('ipContent');
    const html = htmlOf(box);
    assert(!/<img/i.test(html), 'showTableInfo must not emit <img> from column names');
    assert(!/<script/i.test(html), 'showTableInfo must not emit <script> from column names');

    const nodes = [...box.walk()];
    const texts = nodes.map(n => n.textContent).join('|');
    assert(texts.includes(HOSTILE_COL), 'column name must be rendered as text');
}

function testHighlightSql() {
    const { sandbox, dom } = loadScriptsJs();
    sandbox.setSchema(hostileSchema());

    const sql = dom.document.getElementById('sql');
    sql.value = 'SELECT * FROM ' + HOSTILE_NAME;

    sandbox.highlightSQL();
    const html = dom.document.getElementById('highlight').innerHTML;
    assert(!/<img/i.test(html), 'highlightSQL must escape table names from the database');
    assert(html.includes('&lt;'), 'highlightSQL output must be HTML-escaped');
}

// The table name is interpolated into a RegExp. HOSTILE_NAME has balanced
// parentheses, so the old unescaped pattern still compiled and then never
// matched the HTML-escaped SQL - the assertions above passed against the
// unfixed code. This name breaks the pattern instead, so the real code path
// (escape the name for the RegExp, escape it for the label) is exercised.
function testHighlightSqlRegexMetachars() {
    const { sandbox, dom } = loadScriptsJs();
    const nasty = 'tbl(a';
    sandbox.setSchema([{ n: nasty, t: 'table', cols: [], fk: [], idx: [] }]);

    const sql = dom.document.getElementById('sql');
    sql.value = 'SELECT * FROM ' + nasty;

    let threw = null;
    try {
        sandbox.highlightSQL();
    } catch (err) {
        threw = err;
    }
    assert(
        threw === null,
        'highlightSQL must not throw on regex metacharacters in table names: ' + (threw && threw.message)
    );

    const html = dom.document.getElementById('highlight').innerHTML;
    assert(html.includes('<span class="hl-table">'), 'highlightSQL must highlight the table name');
    assert(html.includes(nasty), 'highlightSQL must render the table name as text');
}

function testAutocomplete() {
    const { sandbox, dom } = loadScriptsJs();
    sandbox.setSchema(hostileSchema());
    sandbox.acItems = [{ t: 'tb', n: HOSTILE_NAME, h: HOSTILE_COL }];
    sandbox.acIndex = 0;
    sandbox.showAC();

    const html = dom.document.getElementById('autocomplete').innerHTML;
    assert(!/<img/i.test(html), 'showAC must escape suggestion text');
    assert(!/<script/i.test(html), 'showAC must not emit markup from suggestion text');
}

function testAutoDetectJoin() {
    const { sandbox, dom } = loadScriptsJs();
    sandbox.setSchema(hostileSchema());
    dom.document.getElementById('wTable1').value = HOSTILE_NAME;
    dom.document.getElementById('wTable2').value = HOSTILE_NAME;

    sandbox.autoDetectJoin();
    const html = dom.document.getElementById('joinHint').innerHTML;
    assert(!/<img/i.test(html), 'join hint must escape table names');
    assert(!/<script/i.test(html), 'join hint must not emit markup from table names');
}

function testMermaid() {
    const { sandbox } = loadScriptsJs();
    sandbox.setSchema(hostileSchema());
    const code = sandbox.generateMermaidERD();
    assert(!/[<>]/.test(code), 'mermaid source must not contain angle brackets');
    assert(!code.includes(HOSTILE_NAME), 'raw table name must not reach mermaid');
    assert(code.includes('evil'), 'sanitized table name should still be recognisable');
}

function testNoUnsafeInlineHandlers() {
    const file = path.join(ROOT, 'SQLiteManager', 'ui', 'scripts.js');
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
    const dynamic = /\+\s*[A-Za-z_$][\w$]*\.(n|t|from|to)\s*\+/;
    const offenders = [];
    lines.forEach((line, idx) => {
        if (!/innerHTML|h \+=|h\+|= '<|="</.test(line)) return;
        if (dynamic.test(line)) offenders.push(`${idx + 1}: ${line.trim()}`);
    });
    assert(offenders.length === 0, `dynamic HTML escaping regression:\n${offenders.join('\n')}`);
}

function testAutoItBridgeRules() {
    const json = fs.readFileSync(path.join(ROOT, 'Include', 'WebView2_Json.au3'), 'utf8');
    for (const [needle, label] of [
        ['Func _WebView2_JsonEscape', 'escaping helper missing'],
        ['Func _WebView2_JsonQuote', 'quoting helper missing'],
        ['Chr(8)', 'backspace escape missing'],
        ['Chr(9)', 'tab escape missing'],
        ['Chr(10)', 'LF escape missing'],
        ['Chr(12)', 'form feed escape missing'],
        ['Chr(13)', 'CR escape missing'],
        ['0x2028', 'U+2028 escape missing'],
        ['0x2029', 'U+2029 escape missing'],
        ['For $i = 0 To 31', 'the remaining control characters, U+0000 included, are not escaped']
    ]) {
        assert(json.includes(needle), label);
    }

    const files = walkFiles(ROOT, '.au3');
    const offenders = [];
    for (const file of files) {
        const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
        lines.forEach((line, idx) => {
            if (line.trim().startsWith(';')) return;
            if (/StringReplace\(\$sJson, "'", "\\\\'"\)/.test(line)) {
                offenders.push(`${path.relative(ROOT, file)}:${idx + 1}`);
            }
        });
    }
    assert(offenders.length === 0, `legacy quote escaping still present:\n${offenders.join('\n')}`);
}

function testWebView2HelperSource() {
    const src = fs.readFileSync(path.join(ROOT, 'src', 'WebView2Helper.c'), 'utf8');
    assert(!/free\(pThis->lpVtbl\)/.test(src), 'static COM vtable must not be freed');
    assert(!/pThis->refCount\+\+/.test(src), 'refcount changes must be interlocked');
}

/**
 * Rebuilds the inline fallback UI script from SQLiteManager.au3.
 * Handles AutoIt string concatenation (mixed quote styles, doubled quotes and
 * the $Q constant) so the result is the script the application really injects.
 */
function extractBuildJs() {
    const src = fs.readFileSync(path.join(ROOT, 'SQLiteManager', 'SQLiteManager.au3'), 'utf8');
    const start = src.indexOf('Func _BuildJS()');
    assert(start >= 0, 'Func _BuildJS not found');
    const end = src.indexOf('\nEndFunc', start);
    assert(end > start, 'EndFunc for _BuildJS not found');

    const body = src.slice(start, end);
    const logicalLines = [];
    let buffer = '';
    for (const rawLine of body.split(/\r?\n/)) {
        const line = rawLine.replace(/\s+$/, '');
        if (line.endsWith('_')) {
            buffer += line.slice(0, -1) + ' ';
            continue;
        }
        logicalLines.push(buffer + line);
        buffer = '';
    }
    if (buffer) logicalLines.push(buffer);

    // Evaluate each line as an AutoIt string-concatenation expression
    let js = '';
    for (const line of logicalLines) {
        let i = 0;
        while (i < line.length) {
            const ch = line[i];
            if (ch === "'" || ch === '"') {
                const quote = ch;
                i++;
                while (i < line.length) {
                    if (line[i] === quote) {
                        if (line[i + 1] === quote) { js += quote; i += 2; continue; }
                        i++;
                        break;
                    }
                    js += line[i++];
                }
                continue;
            }
            if (line.startsWith('$Q', i) && !/[A-Za-z0-9_]/.test(line[i + 2] || '')) {
                js += "'";
                i += 2;
                continue;
            }
            if (ch === ';') break;
            i++;
        }
    }
    return js;
}

function testFallbackJs() {
    const js = extractBuildJs();
    assert(js.length > 5000, 'fallback script looks truncated');
    new vm.Script(js, { filename: 'SQLiteManager/_BuildJS (inline fallback)' });

    // Data-derived property concatenated into an HTML string (e.g. "+t.n+")
    const unsafe = /[^;{}]{40}\+\s*[A-Za-z_$][\w$]*\.(?:n|t|from|to)\s*\+\s*["']/g;
    const hits = [];
    let m;
    while ((m = unsafe.exec(js)) !== null) hits.push(m[0].replace(/\s+/g, ' '));
    assert(hits.length === 0, `fallback UI interpolates names into HTML:\n${hits.join('\n')}`);
}

function main() {
    check('JS syntax of all shipped scripts', testSyntax);
    check('esc/escAttr HTML escaping', testEscaping);
    check('renderSchema survives hostile table names', testRenderSchema);
    check('showTableInfo survives hostile column names', testShowTableInfo);
    check('highlightSQL escapes database names', testHighlightSql);
    check('highlightSQL survives regex metacharacters in table names', testHighlightSqlRegexMetachars);
    check('autocomplete escapes suggestion text', testAutocomplete);
    check('join hint escapes table names', testAutoDetectJoin);
    check('ERD mermaid source is sanitized', testMermaid);
    check('no dynamic inline HTML handlers in scripts.js', testNoUnsafeInlineHandlers);
    check('AutoIt bridge escaping helpers present', testAutoItBridgeRules);
    check('WebView2Helper.c COM ownership rules', testWebView2HelperSource);
    check('inline fallback UI script parses and escapes', testFallbackJs);

    console.log(`[js] ${passes} passed, ${failures} failed`);
    if (failures > 0) process.exitCode = 1;
}

if (require.main === module) main();

module.exports = { loadScriptsJs, createDom };
