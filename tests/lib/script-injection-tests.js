/**
 * Offline tests for the script injection feature (Include/WebView2_Script.au3).
 *
 * The injected value poller is the piece that lets an AutoIt application read values
 * from a page it does not own - the script is injected into every document and posts
 * the values back over the WebMessage bridge.
 *
 * These tests extract the JavaScript the UDF actually injects, run it against a fake
 * page and check what it posts. Nothing here touches the network or a browser.
 *
 * Usage: node tests/lib/script-injection-tests.js
 */
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const ROOT = path.resolve(__dirname, '..', '..');
const SCRIPT_AU3 = path.join(ROOT, 'Include', 'WebView2_Script.au3');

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

/**
 * Rebuilds the injected script from the AutoIt source, the same way the UDF does:
 * the literal parts of _WV2SCRIPT_BuildPollerTemplate() are concatenated and the
 * __PATHS__ / __INTERVAL__ placeholders are filled in.
 */
function extractPollerSource() {
    const src = fs.readFileSync(SCRIPT_AU3, 'utf8');
    const start = src.indexOf('Func _WV2SCRIPT_BuildPollerTemplate()');
    assert(start >= 0, 'Func _WV2SCRIPT_BuildPollerTemplate not found');
    const end = src.indexOf('\nEndFunc', start);
    assert(end > start, 'EndFunc for _WV2SCRIPT_BuildPollerTemplate not found');

    let js = '';
    for (const rawLine of src.slice(start, end).split(/\r?\n/)) {
        const match = /^\s*\$sJs\s*&=\s*'(.*)'\s*$/.exec(rawLine);
        if (!match) continue;
        // Autoit escapes a single quote inside a single-quoted string by doubling it
        js += match[1].replace(/''/g, "'");
    }
    assert(js.length > 500, `poller source looks truncated (${js.length} chars)`);
    return js;
}

/** The path pattern the UDF validates against, taken from the AutoIt source. */
function extractPathPattern() {
    const src = fs.readFileSync(SCRIPT_AU3, 'utf8');
    const match = /Global Const \$WV2SCRIPT_PATH_PATTERN\s*=\s*'([^']*)'/.exec(src);
    assert(match, 'path pattern not found in WebView2_Script.au3');
    return match[1];
}

/** Builds the script the way _WebView2_InjectValuePoller does. */
function buildPoller(paths, intervalMs) {
    const source = extractPollerSource();
    const json = '[' + paths.map(p => JSON.stringify(p)).join(',') + ']';
    let js = source.replace('__PATHS__', json).replace('__INTERVAL__', String(intervalMs));
    assert(!js.includes('__PATHS__'), '__PATHS__ placeholder was not replaced');
    assert(!js.includes('__INTERVAL__'), '__INTERVAL__ placeholder was not replaced');
    return js;
}

/** A fake page that records what the poller posts. */
function runPoller(paths, options = {}) {
    const posted = [];
    const intervals = [];

    // The page properties the poller reads live directly on the window object
    const fakeWindow = Object.assign({}, options.page || {});
    fakeWindow.window = fakeWindow;
    // A child frame has a different window.top than itself
    fakeWindow.top = options.isFrame ? { name: 'parent' } : fakeWindow;
    fakeWindow.chrome = options.noBridge ? undefined : {
        webview: {
            postMessage(msg) { posted.push(msg); }
        }
    };
    fakeWindow.setInterval = function (fn, ms) {
        intervals.push({ fn, ms });
        return intervals.length;
    };

    const sandbox = {
        window: fakeWindow,
        setInterval: fakeWindow.setInterval,
        JSON,
        Number,
        String,
        isFinite,
        Math,
        Object,
        Array,
        RegExp
    };
    vm.createContext(sandbox);
    vm.runInContext(buildPoller(paths, options.intervalMs || 100), sandbox, {
        filename: 'WebView2 value poller'
    });

    return { posted, intervals, sandbox };
}

function testTemplateIsValidJavaScript() {
    const source = extractPollerSource();
    // Parse the template with the placeholders still in place by replacing them
    // with syntactically valid stand-ins.
    const js = source.replace('__PATHS__', '[]').replace('__INTERVAL__', '100');
    new vm.Script(js, { filename: 'WebView2 value poller (template)' });
}

function testPostsValues() {
    const { posted } = runPoller(['speed', 'dist'], {
        page: { speed: 42, dist: 120 }
    });
    assert(posted.length === 1, `expected exactly one post, got ${posted.length}`);
    const payload = JSON.parse(posted[0]);
    assert(payload.speed === 42, `speed must be 42, got ${payload.speed}`);
    assert(payload.dist === 120, `dist must be 120, got ${payload.dist}`);
    assert(Object.keys(payload).length === 2, `payload must carry both keys, got ${posted[0]}`);
}

function testNestedAndIndexedPaths() {
    const { posted } = runPoller(['telemetry.speed', 'items.0.name'], {
        page: { telemetry: { speed: 7 }, items: [{ name: 'first' }] }
    });
    const payload = JSON.parse(posted[0]);
    assert(payload['telemetry.speed'] === 7, `nested path failed: ${posted[0]}`);
    assert(payload['items.0.name'] === 'first', `indexed path failed: ${posted[0]}`);
}

function testMissingValueBecomesNull() {
    const { posted } = runPoller(['speed', 'missing.deep.path'], {
        page: { speed: 1 }
    });
    const payload = JSON.parse(posted[0]);
    assert(payload.speed === 1, 'existing value must survive');
    assert(payload.missing === undefined || payload['missing.deep.path'] === null,
        `missing path must be null, got ${posted[0]}`);
}

function testFrameDoesNotReport() {
    const { posted, intervals } = runPoller(['speed'], { isFrame: true, page: { speed: 5 } });
    assert(posted.length === 0, 'a child frame must not post values');
    assert(intervals.length === 0, 'a child frame must not start the poller');
}

function testPollerRunsOnlyOnce() {
    // Injecting the same script twice into one document must not double the messages
    const posted = [];
    const fake = {
        speed: 3,
        chrome: { webview: { postMessage(msg) { posted.push(msg); } } },
        setInterval() { return 1; }
    };
    fake.window = fake;
    fake.top = fake;

    const sandbox = {
        window: fake,
        setInterval: fake.setInterval,
        JSON, Number, String, isFinite, Math, Object, Array, RegExp
    };
    vm.createContext(sandbox);
    const js = buildPoller(['speed'], 100);
    vm.runInContext(js, sandbox, { filename: 'WebView2 value poller' });
    vm.runInContext(js, sandbox, { filename: 'WebView2 value poller (second injection)' });

    assert(posted.length === 1, `a double injection must post once, got ${posted.length}`);
}

function testIntervalIsHonoured() {
    const { intervals } = runPoller(['speed'], { intervalMs: 250, page: { speed: 1 } });
    assert(intervals.length === 1, `expected one interval, got ${intervals.length}`);
    assert(intervals[0].ms === 250, `interval must be 250 ms, got ${intervals[0].ms}`);
}

function testMissingBridgeDoesNotThrow() {
    const { posted, intervals } = runPoller(['speed'], { noBridge: true, page: { speed: 9 } });
    assert(posted.length === 0, 'without the bridge nothing may be posted');
    assert(intervals.length === 1, 'the poller still starts without the bridge');
}

function testPathPatternRejectsInjection() {
    const pattern = extractPathPattern();
    const re = new RegExp(pattern);
    const accepted = ['speed', 'dist', 'telemetry.speed', '_private', '$dollar', 'items.0.name', 'a.b.c.d'];
    for (const path of accepted) {
        assert(re.test(path), `path must be accepted: ${path}`);
    }
    const rejected = [
        'a"];alert(1)//',          // breaks out of the JSON string
        "a';alert(1)//",           // single quote
        'a\b',                    // backslash
        'a b',                     // space
        'a\nb',                    // newline
        'a<b>',                    // markup
        'a()',                     // call
        '..a',                     // empty segment
        'a.',                      // trailing dot
        ''                         // empty
    ];
    for (const path of rejected) {
        assert(!re.test(path), `path must be rejected: ${path}`);
    }
}

/**
 * AutoIt reports the slot count of an array in UBound(), so the last valid index is
 * UBound()-1. Reading index UBound() is a fatal error: AutoIt shows a modal error
 * dialog that blocks a script forever. Every loop over an array in this repository
 * therefore stops at UBound()-1 - the poller must do the same.
 */
function testArrayLoopStaysWithinBounds() {
    const src = fs.readFileSync(SCRIPT_AU3, 'utf8');
    const loops = [...src.matchAll(/For\s+\$i\s*=\s*0\s+To\s+UBound\(\$aPaths\)\s*(-\s*1)?/g)];
    assert(loops.length > 0, 'the path loop must exist in WebView2_Script.au3');
    for (const loop of loops) {
        assert(loop[1] !== undefined,
            'the path loop must stop at UBound()-1 - reading one past the last element is fatal in AutoIt');
    }
}

function testPublicApiExists() {
    const src = fs.readFileSync(SCRIPT_AU3, 'utf8');
    for (const name of [
        '_WebView2_AddScriptToExecuteOnDocumentCreated',
        '_WebView2_RemoveScriptToExecuteOnDocumentCreated',
        '_WebView2_InjectValuePoller'
    ]) {
        assert(src.includes(`Func ${name}(`), `${name} must exist in WebView2_Script.au3`);
    }
    // The vtable indices must match the WebView2 SDK header (ICoreWebView2)
    assert(/AddScriptToExecuteOnDocumentCreated is at index 27/.test(src),
        'AddScriptToExecuteOnDocumentCreated must use vtable index 27');
    assert(/RemoveScriptToExecuteOnDocumentCreated is at index 28/.test(src),
        'RemoveScriptToExecuteOnDocumentCreated must use vtable index 28');
}

function main() {
    check('injected script parses as JavaScript', testTemplateIsValidJavaScript);
    check('poller posts the watched values', testPostsValues);
    check('poller resolves nested and indexed paths', testNestedAndIndexedPaths);
    check('poller reports a missing value as null', testMissingValueBecomesNull);
    check('child frames do not report', testFrameDoesNotReport);
    check('poller posts only once per document', testPollerRunsOnlyOnce);
    check('poller uses the requested interval', testIntervalIsHonoured);
    check('poller survives a missing web message bridge', testMissingBridgeDoesNotThrow);
    check('path pattern rejects injection attempts', testPathPatternRejectsInjection);
    check('path loop stays within the array bounds', testArrayLoopStaysWithinBounds);
    check('public script API exists with SDK vtable indices', testPublicApiExists);

    console.log(`[script-injection] ${passes} passed, ${failures} failed`);
    if (failures > 0) process.exitCode = 1;
}

if (require.main === module) main();

module.exports = { extractPollerSource, buildPoller };
