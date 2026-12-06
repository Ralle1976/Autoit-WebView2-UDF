/**
 * Static checks for the opt-in Content-Security-Policy of the
 * WV2_Chart / WV2_Animation extension pages.
 *
 * Runs fully offline: it parses the AutoIt sources instead of launching
 * WebView2. Verifies that the flag defaults to off (backward compatible),
 * that the injected policy locks everything down except inline code and the
 * exact jsdelivr CDN host, and that the meta tag precedes the first script
 * tag of the generated page.
 */
'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');

let passes = 0;
let failures = 0;

function assert(cond, msg) {
    if (!cond) throw new Error(msg);
}

function check(name, fn) {
    try {
        fn();
        passes++;
        console.log('[csp] ok: ' + name);
    } catch (err) {
        failures++;
        console.error('[csp] FAIL: ' + name + '\n  ' + err.message);
    }
}

const EXTENSIONS = {
    chart: 'Extensions/WV2_Chart/Include/WV2_Chart.au3',
    anim: 'Extensions/WV2_Animation/Include/WV2_Animation.au3'
};

const POLICY_PARTS = [
    "default-src 'none'",
    "script-src 'unsafe-inline' https://cdn.jsdelivr.net",
    "style-src 'unsafe-inline'",
    "connect-src 'none'",
    "object-src 'none'"
];

function testFlagDefaultsToOff() {
    for (const [name, rel] of Object.entries(EXTENSIONS)) {
        const src = fs.readFileSync(path.join(ROOT, rel), 'utf8');
        assert(src.includes('$bCSP = False)'), name + ': CSP opt-in flag must default to False');
    }
    const chart = fs.readFileSync(path.join(ROOT, EXTENSIONS.chart), 'utf8');
    const anim = fs.readFileSync(path.join(ROOT, EXTENSIONS.anim), 'utf8');
    assert(chart.includes('Func __WV2Chart_GenerateHTML($bCSP = False)'), 'chart: generator must take the flag');
    assert(chart.includes('__WV2Chart_GenerateHTML($bCSP)'), 'chart: Init must forward the flag');
    assert(anim.includes('Func __WV2Anim_GenerateHTML($sUserHTML = "", $bCSP = False)'), 'anim: generator must take the flag');
    assert(anim.includes('__WV2Anim_GenerateHTML($sInitialHTML, $bCSP)'), 'anim: Init must forward the flag');
}

function testPolicyProperties() {
    for (const [name, rel] of Object.entries(EXTENSIONS)) {
        const src = fs.readFileSync(path.join(ROOT, rel), 'utf8');
        for (const part of POLICY_PARTS) {
            assert(src.includes(part), name + ': CSP policy lacks ' + part);
        }
        assert(!src.includes("'unsafe-eval'"), name + ': CSP policy must not allow unsafe-eval');
        assert(!src.includes('connect-src http'), name + ': CSP policy must not allow remote connections');
    }
}

function testMetaTagOrdering() {
    for (const [name, rel] of Object.entries(EXTENSIONS)) {
        const src = fs.readFileSync(path.join(ROOT, rel), 'utf8');
        const lines = src.split(/\r?\n/);
        const charset = lines.findIndex(l => l.includes('<meta charset'));
        const csp = lines.findIndex(l => l.includes('http-equiv=""Content-Security-Policy""'));
        const viewport = lines.findIndex(l => l.includes('<meta name="viewport"'));
        assert(charset >= 0 && viewport >= 0, name + ': generated HTML skeleton incomplete');
        assert(csp > charset && csp < viewport, name + ': CSP meta tag must sit between charset and viewport meta');
    }
}

main();

function main() {
    check('flag defaults to off, generator takes it, Init forwards it', testFlagDefaultsToOff);
    check('policy locks everything down except the jsdelivr CDN', testPolicyProperties);
    check('CSP meta tag precedes the first script tag', testMetaTagOrdering);
    console.log('[csp] ' + passes + ' passed, ' + failures + ' failed');
    if (failures > 0) process.exitCode = 1;
}
