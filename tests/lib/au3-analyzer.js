/**
 * Deterministic offline static analyzer for AutoIt3 (.au3) sources.
 *
 * It does not try to replace AU3Check - it catches the structural mistakes
 * that break a script at load time (unbalanced blocks, duplicate functions,
 * missing includes) and enforces a few security regression rules.
 *
 * Usage: node tests/lib/au3-analyzer.js [--json]
 */
'use strict';

const fs = require('fs');
const path = require('path');

const BLOCK_PAIRS = {
    func: 'EndFunc',
    if: 'EndIf',
    while: 'WEnd',
    for: 'Next',
    select: 'EndSelect',
    switch: 'EndSwitch',
    with: 'EndWith',
    do: 'Loop/Until',
    region: '#EndRegion'
};

const WHITESPACE = /^[ \t]*/;

/** Removes #cs/#ce block comments. Keeps line count intact. */
function stripBlockComments(text) {
    const lines = text.split(/\r?\n/);
    const out = [];
    let inComment = false;
    for (const line of lines) {
        const trimmed = line.trim().toLowerCase();
        if (!inComment && (trimmed === '#cs' || trimmed.startsWith('#comments-start'))) {
            inComment = true;
            out.push('');
            continue;
        }
        if (inComment) {
            if (trimmed === '#ce' || trimmed.startsWith('#comments-end')) inComment = false;
            out.push('');
            continue;
        }
        out.push(line);
    }
    return out;
}

/** Removes ; comments and string literals so keyword matching cannot see them. */
function stripCommentsAndStrings(line) {
    let out = '';
    let i = 0;
    while (i < line.length) {
        const ch = line[i];
        if (ch === ';') break;
        if (ch === '"' || ch === "'") {
            const quote = ch;
            i++;
            while (i < line.length) {
                if (line[i] === quote) {
                    if (line[i + 1] === quote) { i += 2; continue; } // doubled quote
                    i++;
                    break;
                }
                i++;
            }
            out += ' ';
            continue;
        }
        out += ch;
        i++;
    }
    return out;
}

/** Merges AutoIt line continuations (trailing underscore). */
function mergeContinuations(lines) {
    const merged = [];
    let buffer = '';
    let startLine = 0;
    for (let idx = 0; idx < lines.length; idx++) {
        let line = stripCommentsAndStrings(lines[idx]);
        if (buffer === '') startLine = idx + 1;
        const trimmedEnd = line.replace(/[ \t]+$/, '');
        if (trimmedEnd.endsWith('_')) {
            buffer += trimmedEnd.slice(0, -1) + ' ';
            continue;
        }
        merged.push({ text: buffer + line, line: startLine });
        buffer = '';
    }
    if (buffer !== '') merged.push({ text: buffer, line: startLine });
    return merged;
}

function findFunctions(lines) {
    const funcs = [];
    for (const { text, line } of lines) {
        const m = /^\s*Func\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(/.exec(text);
        if (m) funcs.push({ name: m[1], line });
    }
    return funcs;
}

function analyzeFile(file) {
    const errors = [];
    const warnings = [];
    const raw = fs.readFileSync(file, 'utf8');
    const noBlockComments = stripBlockComments(raw);
    const lines = mergeContinuations(noBlockComments);
    const stack = [];

    const open = (type, line) => stack.push({ type, line });
    const close = (type, line) => {
        const top = stack[stack.length - 1];
        if (!top) {
            errors.push({ line, message: `Unmatched ${BLOCK_PAIRS[type] || type} - no open block` });
            return;
        }
        if (top.type !== type) {
            errors.push({
                line,
                message: `Unmatched ${BLOCK_PAIRS[type] || type} - expected ${BLOCK_PAIRS[top.type]} for block opened at line ${top.line}`
            });
            return;
        }
        stack.pop();
    };

    for (const { text, line } of lines) {
        // AutoIt accepts both "EndIf" and "End If" - normalize before matching
        const t = text
            .trim()
            .replace(/^End\s+(If|Func|Select|Switch|With|Region)\b/i, 'End$1')
            .replace(/^#End\s+Region\b/i, '#EndRegion');
        if (t === '') continue;

        if (/^If\b/i.test(t)) {
            const thenMatch = /\bThen\b/i.exec(t);
            if (thenMatch) {
                const rest = t.slice(thenMatch.index + 4).trim();
                if (rest !== '') continue; // single-line If
            }
            open('if', line);
            continue;
        }
        if (/^ElseIf\b/i.test(t)) continue;
        if (/^Else\s*$/i.test(t)) continue;
        if (/^EndIf\b/i.test(t)) { close('if', line); continue; }

        if (/^While\b/i.test(t)) { open('while', line); continue; }
        if (/^WEnd\b/i.test(t)) { close('while', line); continue; }

        if (/^For\b/i.test(t)) { open('for', line); continue; }
        if (/^Next\b/i.test(t)) { close('for', line); continue; }

        if (/^Select\s*$/i.test(t)) { open('select', line); continue; }
        if (/^EndSelect\b/i.test(t)) { close('select', line); continue; }

        if (/^Switch\b/i.test(t)) { open('switch', line); continue; }
        if (/^EndSwitch\b/i.test(t)) { close('switch', line); continue; }

        if (/^With\b/i.test(t)) { open('with', line); continue; }
        if (/^EndWith\b/i.test(t)) { close('with', line); continue; }

        if (/^Do\s*$/i.test(t)) { open('do', line); continue; }
        if (/^Until\b/i.test(t)) { close('do', line); continue; }
        // Do ... Loop / Do ... Loop Until / Do ... Loop While
        if (/^Loop\b/i.test(t)) { close('do', line); continue; }

        if (/^Func\s+/i.test(t)) { open('func', line); continue; }
        if (/^EndFunc\b/i.test(t)) { close('func', line); continue; }

        if (/^#Region\b/i.test(t)) { open('region', line); continue; }
        if (/^#EndRegion\b/i.test(t)) { close('region', line); continue; }
    }

    for (const block of stack) {
        errors.push({
            line: block.line,
            message: `Unclosed block (${block.type}) - missing ${BLOCK_PAIRS[block.type]}`
        });
    }

    // Duplicate function names inside one file
    const seen = new Map();
    for (const fn of findFunctions(lines)) {
        const key = fn.name.toLowerCase();
        if (seen.has(key)) {
            errors.push({ line: fn.line, message: `Duplicate Func ${fn.name} (first at line ${seen.get(key)})` });
        } else {
            seen.set(key, fn.line);
        }
    }

    // Include directives must resolve relative to the file.
    // Scan the raw lines: mergeContinuations() strips string literals, which would
    // erase the quoted include path before the pattern ever sees it.
    const dir = path.dirname(file);
    const includeRe = /^\s*#include\s+"([^"]+)"/i;
    for (let idx = 0; idx < noBlockComments.length; idx++) {
        const m = includeRe.exec(noBlockComments[idx]);
        if (!m) continue;
        // AutoIt include paths use backslashes - normalise so the check also works
        // on case-sensitive CI runners.
        const target = path.resolve(dir, m[1].replace(/\\/g, '/'));
        if (!fs.existsSync(target)) {
            errors.push({ line: idx + 1, message: `#include target not found: ${m[1]}` });
        }
    }

    // Library files should be include-guarded (directive may follow the header comment)
    const header = raw.split(/\r?\n/).slice(0, 60).join('\n').toLowerCase();
    const isLibrary = /[\\/](include|extensions)[\\/]/i.test(file) && !/[\\/]examples?[\\/]/i.test(file);
    if (isLibrary && !header.includes('#include-once')) {
        warnings.push({ line: 1, message: 'Library file without #include-once' });
    }

    return { file, errors, warnings };
}

/** Security regression rules over the whole tree (documented in SECURITY.md). */
function analyzeScriptInterpolation(files) {
    const findings = [];
    // Raw single-quoted JS string built from a variable:
    //   "Foo('" & $value & "')"   or   "Foo('" & $value ...
    //
    // Scope note: this rule targets single-quoted JS literals, which is where
    // the historical injection paths were (a raw value inside '...'). A
    // double-quoted literal ("Foo(" & $value & ")") is not matched, because in
    // this code base that form carries an already escaped JSON literal built by
    // _WebView2_JsonQuote() - flagging it would report the correct code.
    const rawSingleQuoted = /\('['"]?\s*&\s*\$[A-Za-z_][A-Za-z0-9_]*\s*&\s*['"]/;
    for (const file of files) {
        const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
        lines.forEach((line, idx) => {
            if (line.trim().startsWith(';')) return;
            if (!rawSingleQuoted.test(line)) return;
            // $Q is the constant single-quote character, not dynamic data
            const vars = [...line.matchAll(/&\s*\$([A-Za-z_][A-Za-z0-9_]*)\s*&/g)].map(m => m[1]);
            if (vars.length > 0 && vars.every(v => v === 'Q')) return;
            findings.push({
                file,
                line: idx + 1,
                message: 'Raw value interpolated into a JS string literal - use _WebView2_JsonQuote()'
            });
        });
    }
    return findings;
}

function walk(dir, acc) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
        if (entry.name === '.git' || entry.name === 'node_modules') continue;
        const full = path.join(dir, entry.name);
        if (entry.isDirectory()) walk(full, acc);
        else if (entry.name.toLowerCase().endsWith('.au3')) acc.push(full);
    }
    return acc;
}

function main() {
    const root = path.resolve(__dirname, '..', '..');
    const files = walk(root, []).sort();
    let errorCount = 0;
    let warningCount = 0;

    for (const file of files) {
        const result = analyzeFile(file);
        const rel = path.relative(root, file).replace(/\\/g, '/');

        for (const err of result.errors) {
            errorCount++;
            console.error(`ERROR ${rel}:${err.line} ${err.message}`);
        }
        for (const warn of result.warnings) {
            warningCount++;
            console.warn(`WARN  ${rel}:${warn.line} ${warn.message}`);
        }
    }

    for (const finding of analyzeScriptInterpolation(files)) {
        errorCount++;
        console.error(
            `ERROR ${path.relative(root, finding.file).replace(/\\/g, '/')}:${finding.line} ${finding.message}`
        );
    }

    console.log(`[au3] analysed ${files.length} files - ${errorCount} error(s), ${warningCount} warning(s)`);
    if (errorCount > 0) process.exitCode = 1;
}

if (require.main === module) main();

module.exports = { analyzeFile, analyzeScriptInterpolation, walk };
