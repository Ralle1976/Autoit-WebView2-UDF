/**
 * Runs the script templates of Include/WebView2_DomScripts.au3 against a fake page.
 *
 * The templates are plain string literals in the AutoIt source. This module uses them
 * the way the UDF does: _WV2DOM_Fill puts selector and argument in, _WV2DOM_Run wraps
 * the script in an array that starts with a label, and the result comes back as JSON
 * text. The page below is a small object model with the properties the scripts call;
 * it is not a browser.
 */
'use strict';

const fs = require('fs');
const path = require('path');
const vm = require('vm');

const INCLUDE_DIR = path.resolve(__dirname, '..', '..', 'Include');

function readInclude(name) {
    return fs.readFileSync(path.join(INCLUDE_DIR, name), 'utf8');
}

const SOURCE = readInclude('WebView2_DomScripts.au3');

const PARTS = ['_WV2DOM_JsHead', '_WV2DOM_JsTail'];

/** The complete scripts; _WV2DOM_JsHead and _WV2DOM_JsTail are parts of them. */
function templateNames() {
    return [...SOURCE.matchAll(/^Func (_WV2DOM_Js\w+)\(\)/gm)].map((m) => m[1])
        .filter((name) => !PARTS.includes(name));
}

/**
 * Rebuilds one template from its AutoIt function: literals are concatenated and a call
 * to another template builder puts that template in its place. The placeholders stay
 * open.
 */
function template(name) {
    const start = SOURCE.indexOf(`Func ${name}()`);
    if (start < 0) throw new Error(`Func ${name} not found`);
    const end = SOURCE.indexOf('\nEndFunc', start);
    let js = '';
    for (const rawLine of SOURCE.slice(start, end).split(/\r?\n/)) {
        const line = rawLine.trim();
        let match;
        if ((match = /^Local \$sJs = '(.*)'$/.exec(line))) js = match[1];
        else if ((match = /^(?:Local )?\$sJs = (_WV2DOM_Js\w+)\(\)$/.exec(line))) js = template(match[1]);
        else if ((match = /^\$sJs &= '(.*)'$/.exec(line))) js += match[1];
        else if ((match = /^Return \$sJs(?: & (_WV2DOM_Js\w+)\(\))?$/.exec(line))) {
            return js + (match[1] ? template(match[1]) : '');
        } else if (line === '' || line.startsWith(';') || line.startsWith('Func ')) continue;
        else throw new Error(`${name}: unexpected line in a template builder: ${rawLine.trim()}`);
    }
    throw new Error(`${name}: no Return found`);
}

/**
 * Fills the placeholders by splitting, as _WV2DOM_Fill does. The quoting stands in for
 * _WebView2_JsonQuote, which the AutoIt self-tests cover.
 */
function fill(name, selector, argument = '') {
    const parts = template(name).split('__SELECTOR__');
    if (parts.length !== 2) throw new Error(`${name}: __SELECTOR__ must appear exactly once`);
    const head = parts[0] + JSON.stringify(String(selector));
    const rest = parts[1].split('__ARG__');
    if (rest.length === 1) return head + rest[0];
    if (rest.length !== 2) throw new Error(`${name}: __ARG__ must appear exactly once`);
    return head + rest[0] + JSON.stringify(String(argument)) + rest[1];
}

/** What a page hands to an `input` or `change` listener in the scripts. */
class PageEvent {
    constructor(type, options) {
        this.type = type;
        this.bubbles = Boolean(options && options.bubbles);
    }
}

/** An element that is not a form control: `text` is its innerText, `textContent` its raw text. */
function PageNode(spec = {}) {
    this.textContent = '';
    Object.assign(this, spec);
    this.events = [];
    this.clicks = 0;
    this.matchedWith = [];
}
PageNode.prototype.matches = function (selector) {
    this.matchedWith.push(selector);
    return this.disabled === true && selector === ':disabled';
};
PageNode.prototype.click = function () {
    this.clicks++;
};
PageNode.prototype.dispatchEvent = function (event) {
    this.events.push(event);
    return true;
};
PageNode.prototype.getAttribute = function (name) {
    this.attributeName = name;
    return Object.prototype.hasOwnProperty.call(this.attributes || {}, name) ? this.attributes[name] : null;
};
Object.defineProperty(PageNode.prototype, 'innerText', {
    get() { return this.text || ''; }
});
// `displayed` is what checkVisibility() answers in a browser
PageNode.prototype.checkVisibility = function () {
    this.visibilityAsked = (this.visibilityAsked || 0) + 1;
    return this.displayed !== false;
};

/**
 * A form control: `value` is an accessor on the prototype, as on HTMLInputElement.
 * `accept` models a browser that changes a value on the way in (line breaks, number
 * fields); `setValueCalls` lists what the setter was given.
 */
function Element(spec = {}) {
    const { value, ...rest } = spec;
    PageNode.call(this, { tagName: 'INPUT', type: 'text', ...rest });
    // A form control that was never filled has the value "", not undefined
    this.held = value === undefined ? '' : value;
    this.setValueCalls = [];
}
Element.prototype = Object.create(PageNode.prototype);
Object.defineProperty(Element.prototype, 'value', {
    get() { return this.held; },
    set(text) {
        this.setValueCalls.push(text);
        this.held = this.accept ? this.accept(text) : text;
    }
});

/**
 * A framework-like tracker: an own accessor on the instance that logs every assignment
 * and passes it on to the accessor of the prototype.
 */
function trackAssignments(element, log) {
    const accessor = Object.getOwnPropertyDescriptor(Element.prototype, 'value');
    Object.defineProperty(element, 'value', {
        configurable: true,
        get() { return accessor.get.call(this); },
        set(text) { log.push(text); accessor.set.call(this, text); }
    });
    return element;
}

/** A document that remembers every selector it was asked for. */
function Page() {
    this.elements = new Map();
    this.asked = [];
    this.rejected = new Set();
}
Page.prototype.add = function (selector, element) {
    this.elements.set(selector, element);
    return element;
};
Page.prototype.querySelector = function (selector) {
    this.asked.push(selector);
    if (this.rejected.has(selector)) throw new SyntaxError(`'${selector}' is not a valid selector`);
    return this.elements.get(selector) || null;
};

/**
 * Runs one filled template against a page and returns the inner result as JSON text:
 * what _WV2DOM_Classify sees after _WV2DOM_Run removed the label.
 */
function run(name, page, selector, argument = '', options = {}) {
    const label = String(run.serial++);
    const prefix = `["${label}",`;
    const script = `(function(){return [${JSON.stringify(label)},${fill(name, selector, argument)}];})()`;
    const context = vm.createContext({ document: page, Event: PageEvent });
    if (options.withoutToWellFormed) {
        vm.runInContext('delete String.prototype.toWellFormed', context);
        if (vm.runInContext('typeof String.prototype.toWellFormed', context) !== 'undefined') {
            throw new Error('String.prototype.toWellFormed could not be removed from the page');
        }
    }
    const result = vm.runInContext(script, context, { filename: `WebView2_DomScripts: ${name}` });
    const raw = vm.runInContext('JSON.stringify', context)(result);
    if (!raw.startsWith(prefix) || !raw.endsWith(']')) throw new Error(`${name}: the label is missing from ${raw}`);
    return raw.slice(prefix.length, -1);
}
run.serial = 1;

module.exports = {
    readInclude, SOURCE, templateNames, template, fill, Element, PageNode, trackAssignments, Page, run
};
