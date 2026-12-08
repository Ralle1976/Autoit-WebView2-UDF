/**
 * Offline tests for the page interaction feature (Include/WebView2_Dom*.au3).
 *
 * The eight page interaction functions each run one short script in the page. These
 * tests take the script templates from the AutoIt source and run them against a fake
 * page (see page-script-harness.js). Nothing here touches a browser.
 *
 * Usage: node tests/lib/page-interaction-tests.js
 */
'use strict';

const vm = require('vm');
const {
    templateNames, fill, Element, PageNode, trackAssignments, Page, run
} = require('./page-script-harness');

const TEMPLATES = templateNames();
const READERS = ['_WV2DOM_JsText', '_WV2DOM_JsValue', '_WV2DOM_JsAttribute', '_WV2DOM_JsProperty'];
const HOSTILE = 'a"b\'c\\d\ne\u00E9\u2028 </script> __SELECTOR__ __ARG__\0z';
const LONE = 'a\uD800b';
const WELL_FORMED = 'a\uFFFDb';
const PAIR = 'a\uD83D\uDE00b';
const HAS_TO_WELL_FORMED = vm.runInNewContext('typeof String.prototype.toWellFormed') === 'function';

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

/** A result that is text comes back as a JSON string literal. */
function text(raw) {
    const value = JSON.parse(raw);
    assert(typeof value === 'string', `expected a JSON string literal, got ${raw}`);
    return value;
}

function setValue(element, value) {
    const page = new Page();
    page.add('.e', element);
    return run('_WV2DOM_JsSetValue', page, '.e', value);
}

/** Text, value, attribute and property "title", each holding the sample. */
function readAll(sample, options) {
    const page = new Page();
    const element = page.add('.e', new Element({ text: sample, value: sample, attributes: { title: sample } }));
    element.title = sample;
    return READERS.map((name) => text(run(name, page, '.e', 'title', options)));
}

function testTemplatesParse() {
    assert(TEMPLATES.length === 7, `expected seven templates, found ${TEMPLATES.length}`);
    for (const name of TEMPLATES) new vm.Script(fill(name, HOSTILE, HOSTILE), { filename: name });
}

function testSelectorAndArgumentArriveUnchanged() {
    for (const name of TEMPLATES) {
        const page = new Page();
        const element = page.add(HOSTILE, new Element());
        Object.defineProperty(element, HOSTILE, { get() { this.propertyName = HOSTILE; return 'p'; } });
        run(name, page, HOSTILE, HOSTILE);
        assert(page.asked.length === 1, `${name} must look the element up once, did it ${page.asked.length} times`);
        assert(page.asked[0] === HOSTILE, `${name} changed the selector`);
        if (name.endsWith('Attribute')) assert(element.attributeName === HOSTILE, 'the attribute name changed');
        if (name.endsWith('Property')) assert(element.propertyName === HOSTILE, 'the property name changed');
        if (name.endsWith('SetValue')) assert(element.setValueCalls[0] === HOSTILE, 'the value changed');
    }
}

function testRejectedSelector() {
    for (const name of TEMPLATES) {
        const page = new Page();
        page.rejected.add('#');
        const raw = run(name, page, '#');
        assert(raw.startsWith('{"s":'), `${name} must report a rejected selector as {s: ...}, got ${raw}`);
        assert(JSON.parse(raw).s.includes("'#' is not a valid selector"), `${name} lost the message of the page`);
    }
}

function testMissingElement() {
    for (const name of TEMPLATES) {
        assert(run(name, new Page(), '.none') === 'false', `${name} must report a missing element as false`);
    }
}

function testMissingThingsReportOne() {
    const page = new Page();
    const bare = page.add('.bare', Object.create(PageNode.prototype));
    const nullValue = page.add('.null', Object.create(PageNode.prototype, { value: { value: null } }));
    const empty = page.add('.empty', new Element());
    assert(run('_WV2DOM_JsValue', page, '.bare') === '1', 'an element without value must give 1');
    assert(run('_WV2DOM_JsValue', page, '.null') === '1', 'an element whose value is null must give 1');
    assert(run('_WV2DOM_JsSetValue', page, '.bare', 'x') === '1', 'setting an element without value must give 1');
    assert(run('_WV2DOM_JsAttribute', page, '.empty', 'title') === '1', 'a missing attribute must give 1');
    assert(run('_WV2DOM_JsProperty', page, '.empty', 'title') === '1', 'a missing property must give 1');
}

function testExceptionReportsE() {
    const page = new Page();
    const element = page.add('.e', new Element());
    Object.defineProperty(element, 'innerText', { get() { throw new RangeError('boom'); } });
    assert(JSON.parse(run('_WV2DOM_JsText', page, '.e')).e === 'RangeError: boom', 'the exception must come back as {e: ...}');
    Object.defineProperty(element, 'thing', { get() { throw new TypeError('nope'); } });
    assert(JSON.parse(run('_WV2DOM_JsProperty', page, '.e', 'thing')).e === 'TypeError: nope',
        'a throwing property must give {e: ...}, not 1');
}

function testReadersReturnText() {
    const page = new Page();
    const element = page.add('.e', new Element({ value: 'v', text: 't', attributes: { id: 'i' } }));
    element.thing = true;
    assert(text(run('_WV2DOM_JsText', page, '.e')) === 't', 'text');
    assert(text(run('_WV2DOM_JsValue', page, '.e')) === 'v', 'value');
    assert(text(run('_WV2DOM_JsAttribute', page, '.e', 'id')) === 'i', 'attribute');
    assert(text(run('_WV2DOM_JsProperty', page, '.e', 'thing')) === 'true', 'a property must come back as text');
}

function testValueGoesThroughThePrototypeSetter() {
    const assignments = [];
    const element = trackAssignments(new Element({ value: 'old' }), assignments);
    assert(setValue(element, 'new') === 'true');
    assert(assignments.length === 0, `a tracker on the instance saw ${assignments.length} assignment(s)`);
    assert(element.value === 'new', 'the element must hold the new value');
    // The control: a plain assignment goes through the instance, and the tracker sees it
    vm.runInNewContext('e.value = "plain"', { e: element });
    assert(assignments.length === 1 && assignments[0] === 'plain', 'the control must let the tracker see the assignment');
}

function testNearestSetterWins() {
    function accessor(where, counter) {
        Object.defineProperty(where, 'value', {
            get() { return this.held; },
            set(text) { this[counter] = (this[counter] || 0) + 1; this.held = text; }
        });
    }
    function Middle() { Element.call(this); }
    Middle.prototype = Object.create(Element.prototype);
    function Leaf() { Element.call(this); }
    Leaf.prototype = Object.create(Middle.prototype);
    accessor(Middle.prototype, 'middleCalls');
    accessor(Leaf.prototype, 'leafCalls');
    const leaf = new Leaf();
    const middle = new Middle();
    assert(setValue(leaf, 'x') === 'true' && leaf.leafCalls === 1 && leaf.middleCalls === undefined,
        'the setter of the class of the element must be used');
    assert(setValue(middle, 'x') === 'true' && middle.middleCalls === 1 && middle.setValueCalls.length === 0,
        'a class without its own setter must lend the setter further up');
}

function testElementWithoutSetterReportsTwo() {
    // Like a custom element with a class field: `value` is an own data property
    const plain = Object.assign(new PageNode(), { value: 'fixed' });
    assert(setValue(plain, 'x') === '2', 'an element whose value cannot be set must give 2');
    assert(plain.value === 'fixed', 'the value must stay');
}

function testEvents() {
    const element = new Element();
    assert(setValue(element, 'v') === 'true');
    assert(element.events.map((e) => e.type).join() === 'input,change',
        `expected input then change, got ${element.events.map((e) => e.type).join()}`);
    assert(element.events.every((e) => e.bubbles === true), 'input and change must bubble');
}

function testRefusalsLeaveTheElementAlone() {
    const cases = [
        ['file input', { type: 'file' }, '5'],
        ['checkbox', { type: 'checkbox' }, '6'],
        ['radio button', { type: 'radio' }, '6'],
        ['select without the option', { tagName: 'SELECT', options: [{ value: 'a' }] }, '7'],
        ['disabled element', { disabled: true }, '4']
    ];
    for (const [label, spec, code] of cases) {
        const element = new Element({ value: 'old', ...spec });
        const raw = setValue(element, 'new');
        assert(raw === code, `${label}: expected ${code}, got ${raw}`);
        assert(element.setValueCalls.length === 0 && element.events.length === 0 && element.value === 'old',
            `${label}: the element must be left alone`);
    }
    const select = new Element({ tagName: 'SELECT', options: [{ value: 'a' }, { value: 'new' }] });
    assert(setValue(select, 'new') === 'true', 'a select with the option must take the value');
}

function testClick() {
    const page = new Page();
    const element = page.add('.on', new Element());
    const disabled = page.add('.off', new Element({ disabled: true }));
    const flat = page.add('.flat', new Element({ click: undefined }));
    assert(run('_WV2DOM_JsClick', page, '.on') === 'true' && element.clicks === 1, 'click must call click() once');
    assert(run('_WV2DOM_JsClick', page, '.off') === '4' && disabled.clicks === 0, 'a disabled element must give 4');
    assert(disabled.matchedWith.includes(':disabled'), 'the script must ask the page whether the element is disabled');
    assert(run('_WV2DOM_JsClick', page, '.flat') === '3', 'an element without click() must give 3');
}

function testAlteredValueReportsEight() {
    const textarea = (t) => t.replace(/\r\n?/g, '\n');
    const number = (t) => (/^-?\d*$/.test(t) ? t : '');
    const cases = [
        ['a single-line input drops line breaks', { accept: (t) => t.replace(/[\r\n]/g, '') }, 'a\r\nb', 'ab'],
        ['a textarea turns CRLF into LF', { tagName: 'TEXTAREA', accept: textarea }, 'a\r\nb', 'a\nb'],
        ['a number field refuses text', { type: 'number', accept: number }, 'abc', ''],
        ['a range field refuses a value between steps', { type: 'range', accept: (t) => String(Math.round(Number(t))) }, '3.5', '4']
    ];
    for (const [label, spec, value, held] of cases) {
        const element = new Element(spec);
        const raw = setValue(element, value);
        assert(raw === '8', `${label}: expected 8, got ${raw}`);
        assert(element.value === held && element.events.length === 0, `${label}: the element holds the changed value, no event`);
    }
    const taken = [['a textarea takes LF', { accept: textarea }, 'a\nb'], ['a number field takes digits', { type: 'number', accept: number }, '12']];
    for (const [label, spec, value] of taken) {
        const element = new Element(spec);
        assert(setValue(element, value) === 'true' && element.events.length === 2, `${label}: expected true`);
    }
}

function testLoneSurrogate(options) {
    assert(readAll(LONE, options).every((r) => r === WELL_FORMED),
        'a lone surrogate must become U+FFFD in text, value, attribute and property');
    assert(readAll(PAIR, options).every((r) => r === PAIR), 'a complete pair must stay');
    assert(readAll('\uD800a\uD83D\uDE00', options).every((r) => r === '\uFFFDa\uD83D\uDE00'),
        'only the lone unit may be replaced');
}

function testFallbackAgreesWithToWellFormed() {
    if (!HAS_TO_WELL_FORMED) {
        console.log('SKIP  this Node.js has no String.prototype.toWellFormed; the fallback is the only path');
        return;
    }
    const alphabet = ['a', '\uD800', '\uDC00', '\uD83D\uDE00', '\uFFFD'];
    let samples = [''];
    for (let length = 1; length <= 3; length++) {
        samples = samples.flatMap((s) => alphabet.map((c) => s + c));
        for (const sample of samples) {
            const native = readAll(sample)[0];
            const fallback = readAll(sample, { withoutToWellFormed: true })[0];
            assert(fallback === native, `the fallback of w() differs for ${JSON.stringify(sample)}`);
        }
    }
}

function main() {
    check('templates parse as JavaScript', testTemplatesParse);
    check('selector and argument reach the page unchanged', testSelectorAndArgumentArriveUnchanged);
    check('a rejected selector comes back as {s: ...} with the message of the page', testRejectedSelector);
    check('a missing element comes back as false', testMissingElement);
    check('a missing value, attribute or property comes back as 1', testMissingThingsReportOne);
    check('an exception comes back as {e: ...}', testExceptionReportsE);
    check('text, value, attribute and property come back as text', testReadersReturnText);
    check('the value goes through the prototype setter, unseen by a tracker on the instance', testValueGoesThroughThePrototypeSetter);
    check('the nearest setter in the prototype chain is used', testNearestSetterWins);
    check('an element without a setter gives 2', testElementWithoutSetterReportsTwo);
    check('input fires before change, both bubble, nothing else fires', testEvents);
    check('refusals 4 to 7 leave the element alone', testRefusalsLeaveTheElementAlone);
    check('click calls click() once; 3 without a click method, 4 on a disabled element', testClick);
    check('a value the browser changes gives 8 without an event', testAlteredValueReportsEight);
    check('a lone surrogate becomes U+FFFD, a complete pair stays', () => testLoneSurrogate({}));
    check('the same without String.prototype.toWellFormed', () => testLoneSurrogate({ withoutToWellFormed: true }));
    check('the fallback of w() agrees with String.prototype.toWellFormed', testFallbackAgreesWithToWellFormed);

    console.log(`[page-interaction] ${passes} passed, ${failures} failed`);
    if (failures > 0) process.exitCode = 1;
}

if (require.main === module) main();
