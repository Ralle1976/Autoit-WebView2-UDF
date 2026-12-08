/**
 * Offline tests for reading text from a page (Include/WebView2_Dom.au3).
 *
 * _WebView2_GetElementText runs one short script in the page. These tests take that
 * script from the AutoIt source and run it against a fake page (see
 * page-script-harness.js): `text` is what innerText gives, `textContent` the raw text
 * and `displayed` what checkVisibility() answers. Nothing here touches a browser.
 *
 * The rule comes from a measurement in a real WebView2: innerText is empty for every
 * element inside a collapsed section (a closed details element), while a merely hidden
 * element gives its textContent. A displayed element keeps its displayed text, which
 * leaves hidden children out.
 *
 * Usage: node tests/lib/page-text-tests.js
 */
'use strict';

const { PageNode, Page, run } = require('./page-script-harness');

const LONE = 'a\uD800b';
const WELL_FORMED = 'a\uFFFDb';
const PAIR = 'a\uD83D\uDE00b';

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

/** Runs the text script on one element; the element comes back with the raw result. */
function read(spec, options) {
    const page = new Page();
    const element = page.add('.e', new PageNode(spec));
    return { element, raw: run('_WV2DOM_JsText', page, '.e', '', options) };
}

/** A result that is text comes back as a JSON string literal. */
function readText(spec, options) {
    const { raw } = read(spec, options);
    const value = JSON.parse(raw);
    assert(typeof value === 'string', `expected a JSON string literal, got ${raw}`);
    return value;
}

function testDisplayedText() {
    assert(readText({ text: 'shown', textContent: 'shown hidden', displayed: true }) === 'shown',
        'a displayed element must give its innerText');
    const formatted = 'a\n  b\r\n\tc';
    assert(readText({ text: formatted, displayed: true }) === formatted, 'line feeds and spaces must stay');
}

function testNotDisplayedText() {
    for (const label of ['a hidden element', 'an element in a collapsed section']) {
        assert(readText({ text: '', textContent: 'raw text', displayed: false }) === 'raw text',
            `${label} must give its textContent`);
    }
}

function testDisplayedElementLeavesHiddenTextOut() {
    assert(readText({ text: '', textContent: 'only in hidden children', displayed: true }) === '',
        'a displayed element must stay empty when only hidden children have text');
}

function testEmptyStaysEmpty() {
    assert(readText({}) === '', 'an element without any text must stay empty');
    assert(readText({ text: '', textContent: '', displayed: false }) === '', 'an element with empty text must stay empty');
}

function testVisibilityIsAskedOnlyWhenNeeded() {
    const refused = { checkVisibility() { throw new Error('checkVisibility must not be called here'); } };
    assert(readText({ text: 'shown', ...refused }) === 'shown', 'a displayed text needs no visibility check');
    assert(readText({ text: '', textContent: '', ...refused }) === '', 'an element without text needs no visibility check');
    const { element } = read({ text: '', textContent: 'raw text', displayed: false });
    assert(element.visibilityAsked === 1, `checkVisibility must be asked once, was asked ${element.visibilityAsked} times`);
}

function testWithoutCheckVisibility() {
    // An older runtime has no checkVisibility(); the text then stays as displayed
    assert(readText({ text: '', textContent: 'raw text', displayed: false, checkVisibility: undefined }) === '',
        'without checkVisibility the raw text must not be read');
}

function testThrowingCheckVisibility() {
    const page = new Page();
    page.add('.e', new PageNode({ text: '', textContent: 'x', checkVisibility() { throw new TypeError('no layout'); } }));
    assert(JSON.parse(run('_WV2DOM_JsText', page, '.e')).e === 'TypeError: no layout',
        'the exception must come back as {e: ...}');
}

function testSurrogates(options) {
    assert(readText({ text: '', textContent: LONE, displayed: false }, options) === WELL_FORMED,
        'a lone surrogate in raw text must become U+FFFD');
    assert(readText({ text: '', textContent: PAIR, displayed: false }, options) === PAIR,
        'a complete pair in raw text must stay');
}

function main() {
    check('a displayed element gives its displayed text, line feeds included', testDisplayedText);
    check('a hidden element and an element in a collapsed section give their raw text', testNotDisplayedText);
    check('a displayed element leaves the text of hidden children out', testDisplayedElementLeavesHiddenTextOut);
    check('an element without text stays empty', testEmptyStaysEmpty);
    check('checkVisibility is asked only for an element with text that displays none', testVisibilityIsAskedOnlyWhenNeeded);
    check('without checkVisibility, as on an old runtime, the text stays as displayed', testWithoutCheckVisibility);
    check('a throwing checkVisibility comes back as {e: ...}', testThrowingCheckVisibility);
    check('a lone surrogate in raw text becomes U+FFFD, a complete pair stays', () => testSurrogates({}));
    check('the same without String.prototype.toWellFormed', () => testSurrogates({ withoutToWellFormed: true }));

    console.log(`[page-text] ${passes} passed, ${failures} failed`);
    if (failures > 0) process.exitCode = 1;
}

if (require.main === module) main();
