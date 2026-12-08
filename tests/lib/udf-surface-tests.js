/**
 * UDF surface / docs alignment tests.
 *
 * Verifies that the documented API surface matches the UDF in both
 * directions:
 *   1. every function listed in a #CURRENT# block of Include/*.au3
 *      appears in the README API tables and in the wiki API reference
 *   2. every function documented in README or wiki actually exists
 *      as a public Func in Include/*.au3
 *   3. every Include/*.au3 file is listed in the README file structure
 *   4. no function is defined in two Include files
 *   5. in the page interaction modules, every function is either an internal
 *      _WV2 helper or listed in #CURRENT#
 *
 * Everything runs locally - no network access, no external services.
 */
'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');
const INCLUDE_DIR = path.join(ROOT, 'Include');
const README = path.join(ROOT, 'README.md');
const WIKI_API = path.join(ROOT, 'docs/wiki/API-Reference.md');

function read(p) {
    return fs.readFileSync(p, 'utf8');
}

// --- UDF side ------------------------------------------------------------

function extractCurrentBlock(content) {
    // State machine over lines: after the "#CURRENT#" marker line, every
    // "; Name" line lists one documented function until the closing ruler
    const names = [];
    let inBlock = false;
    for (const line of content.split(/\r?\n/)) {
        if (line.includes('#CURRENT#')) {
            inBlock = true;
            continue;
        }
        if (!inBlock) continue;
        if (/^; =+\s*$/.test(line)) break; // closing ruler of the banner
        const m = line.match(/^;\s*(_[A-Za-z0-9_]+)\s*$/);
        if (m) names.push(m[1]);
    }
    return names;
}

// --- Docs side -------------------------------------------------------------

// `_Func()` occurrences in README API table rows
function extractReadmeFunctions(content) {
    const names = [];
    for (const line of content.split(/\r?\n/)) {
        const m = line.match(/^\|\s*`(_[A-Za-z0-9_]+)\(\)`/);
        if (m) names.push(m[1]);
    }
    return names;
}

// `### _Func` section headings in the wiki API reference
function extractWikiFunctions(content) {
    const names = [];
    for (const line of content.split(/\r?\n/)) {
        const m = line.match(/^### (_[A-Za-z0-9_]+)\s*$/);
        if (m) names.push(m[1]);
    }
    return names;
}

// --- Checks ----------------------------------------------------------------

let failed = 0;

const udfFiles = fs.readdirSync(INCLUDE_DIR)
    .filter((f) => f.endsWith('.au3'))
    .sort();

const udfFunctions = new Set();
const documented = new Set(); // union of #CURRENT# blocks over all UDF files
const definedIn = new Map(); // function name -> the files that define it
const currentByFile = new Map();

for (const file of udfFiles) {
    const content = read(path.join(INCLUDE_DIR, file));
    for (const m of content.matchAll(/^Func (_[A-Za-z0-9_]+)/gm)) {
        udfFunctions.add(m[1]);
        if (!definedIn.has(m[1])) definedIn.set(m[1], []);
        definedIn.get(m[1]).push(file);
    }
    currentByFile.set(file, extractCurrentBlock(content));
    for (const name of currentByFile.get(file)) {
        documented.add(name);
    }
}

const readmeNames = extractReadmeFunctions(read(README));
const wikiNames = extractWikiFunctions(read(WIKI_API));

const problems = [];

// 1. Every #CURRENT# function is documented in README and wiki
for (const name of [...documented].sort()) {
    if (!readmeNames.includes(name)) {
        problems.push(`${name}: listed in #CURRENT# but missing from README API tables`);
    }
    if (!wikiNames.includes(name)) {
        problems.push(`${name}: listed in #CURRENT# but missing from docs/wiki/API-Reference.md`);
    }
}

// 2. Every documented function exists in the UDF (no invented docs)
for (const name of readmeNames) {
    if (!udfFunctions.has(name)) {
        problems.push(`README documents ${name}() but no such Func exists in Include/*.au3`);
    }
}
for (const name of wikiNames) {
    if (!udfFunctions.has(name)) {
        problems.push(`wiki API reference documents ${name}() but no such Func exists in Include/*.au3`);
    }
}

// 3. Every Include/*.au3 file is listed in the README file structure tree
const readmeTree = read(README);
for (const file of udfFiles) {
    if (!readmeTree.includes(file)) {
        problems.push(`${file}: exists in Include/ but missing from README file structure`);
    }
}

// 4. No function is defined twice: which copy runs would depend on the include order
for (const [name, files] of definedIn) {
    if (files.length > 1) problems.push(`${name}: defined in ${files.join(' and ')}`);
}

// 5. In the modules of the page interaction feature only names with the internal
//    prefix _WV2 stay out of #CURRENT#; every other function there is public API
for (const file of ['WebView2_Dom.au3', 'WebView2_Execute.au3', 'WebView2_Json.au3']) {
    for (const [name, files] of definedIn) {
        if (files.length === 1 && files[0] === file && !name.startsWith('_WV2') && !currentByFile.get(file).includes(name)) {
            problems.push(`${file}: ${name} is neither an internal _WV2 helper nor listed in #CURRENT#`);
        }
    }
}

// Report
console.log(`[surface] ${udfFiles.length} UDF files, ${documented.size} documented functions, ` +
    `${readmeNames.length} README rows, ${wikiNames.length} wiki sections`);

if (problems.length > 0) {
    for (const p of problems) console.error(`ERROR ${p}`);
    console.error(`RESULT: ${problems.length} docs/UDF alignment problem(s)`);
    process.exit(1);
}
console.log('RESULT: UDF surface and docs are aligned');
