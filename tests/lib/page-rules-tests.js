/**
 * Offline checks of the rules that keep page text out of the script code.
 *
 * These read the AutoIt sources of the page interaction feature. The behaviour of the
 * scripts is covered by page-interaction-tests.js; these checks watch the seams that a
 * browser run cannot show: how selector and value enter the script, how the result is
 * told apart from a late answer, and how an error reaches the caller.
 *
 * Usage: node tests/lib/page-rules-tests.js
 */
'use strict';

const {
    readInclude, SOURCE, templateNames, template
} = require('./page-script-harness');

const DOM_SOURCE = readInclude('WebView2_Dom.au3');
const EXECUTE_SOURCE = readInclude('WebView2_Execute.au3');
const FEATURE_FILES = [['WebView2_Dom.au3', DOM_SOURCE], ['WebView2_DomScripts.au3', SOURCE]];
const WITH_ARGUMENT = ['_WV2DOM_JsAttribute', '_WV2DOM_JsProperty', '_WV2DOM_JsSetValue'];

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

function count(haystack, needle) {
    return haystack.split(needle).length - 1;
}

function funcBody(source, name) {
    const start = source.indexOf(`Func ${name}(`);
    assert(start >= 0, `Func ${name} not found`);
    return source.slice(start, source.indexOf('\nEndFunc', start));
}

function testPlaceholderCounts() {
    for (const name of templateNames()) {
        assert(count(template(name), '__SELECTOR__') === 1, `${name} must contain __SELECTOR__ exactly once`);
        const expected = WITH_ARGUMENT.includes(name) ? 1 : 0;
        assert(count(template(name), '__ARG__') === expected, `${name} must contain __ARG__ ${expected} time(s)`);
    }
}

function testTextReturnsGoThroughW() {
    const allowed = /^return (?:true|false|\d|\{[se]:w\(x\)\}|w\([^;]*\));$/;
    for (const name of templateNames()) {
        // Everything after the element lookup, without the bodies of inner functions:
        // before the lookup lies only the definition of w()
        const lookup = 'try{e=document.querySelector(';
        const script = template(name);
        const actions = script.slice(script.indexOf(lookup)).replace(/function\(\w\)\{[^{}]*\}/g, '');
        const statements = actions.match(/return [^;]*;/g) || [];
        assert(statements.length > 0, `${name} returns nothing`);
        for (const statement of statements) {
            assert(allowed.test(statement), `${name}: text leaves the page without w(): ${statement}`);
        }
    }
}

function testFillSplitsInsteadOfReplacing() {
    const body = funcBody(SOURCE, '_WV2DOM_Fill');
    assert(/StringSplit\(\$sTemplate, "__SELECTOR__", \$STR_ENTIRESPLIT\)/.test(body), '_WV2DOM_Fill must split the template');
    assert(!body.includes('StringReplace('), '_WV2DOM_Fill must not replace: a value that is itself __SELECTOR__ would be rewritten');
    assert(body.includes('_WebView2_JsonQuote($sSelector)') && body.includes('_WebView2_JsonQuote($sArg)'),
        'selector and argument must travel as JSON string literals');
}

function testDynamicTextIsQuoted() {
    const concatenated = /&\s*\$s(?:Selector|Arg)\b|\b\$s(?:Selector|Arg)\s*&/;
    for (const [file, source] of FEATURE_FILES) {
        assert(!concatenated.test(source), `${file}: a selector or an argument is concatenated into a script`);
    }
}

function testAnswerIsLabelledAndChecked() {
    const runner = funcBody(DOM_SOURCE, '_WV2DOM_Run');
    const wait = funcBody(EXECUTE_SOURCE, '_WV2EXE_ExecuteScriptMatching');
    assert(/Local \$sPrefix = '\["' & \$sToken & '",'/.test(runner), '_WV2DOM_Run must build the label');
    assert(/\(function\(\)\{return \[' & _WebView2_JsonQuote\(\$sToken\) & ',' & \$sJs & '\];\}\)\(\)/.test(runner),
        '_WV2DOM_Run must put the label in front of the result');
    assert(runner.includes('_WV2EXE_ExecuteScriptMatching($pWebView2, $sJs, $sPrefix, $iTimeout)'), 'the wait must know the label');
    // The queue of WebView2_ScriptQueue.au3 keeps the late answer of another script away
    // from this wait; the label is the second line of defence and refuses what it does not carry
    assert(/StringLeft\(\$sResult, StringLen\(\$sPrefix\)\) <> \$sPrefix Then Return SetError\(5/.test(wait),
        'only an answer with the label may count');
}

/**
 * A Return that calls an internal function hands its value on, but not its @error:
 * AutoIt resets the macros. Every function that reports through @error must therefore
 * be called on its own line and returned through SetError.
 */
function testNoReturnHandsAnErrorAway() {
    for (const [file, source] of FEATURE_FILES) {
        source.split(/\r?\n/).forEach((line, idx) => {
            if (!/^\s*Return\b/.test(line)) return;
            for (const [, name] of line.matchAll(/(_WV2[A-Za-z0-9_]+)\(/g)) {
                assert(name.startsWith('_WV2DOM_Js'), `${file}:${idx + 1}: Return calls ${name}( - its @error would not reach the caller`);
            }
        });
    }
}

function main() {
    check('every template asks for __SELECTOR__ once; only three take __ARG__', testPlaceholderCounts);
    check('every text return of the templates goes through w()', testTextReturnsGoThroughW);
    check('_WV2DOM_Fill splits instead of replacing and quotes what it puts in', testFillSplitsInsteadOfReplacing);
    check('no selector or argument is concatenated into a script', testDynamicTextIsQuoted);
    check('the answer is labelled, and only a labelled answer counts', testAnswerIsLabelledAndChecked);
    check('no Return line calls an internal function that reports through @error', testNoReturnHandsAnErrorAway);

    console.log(`[page-rules] ${passes} passed, ${failures} failed`);
    if (failures > 0) process.exitCode = 1;
}

if (require.main === module) main();
