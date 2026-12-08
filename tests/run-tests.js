/**
 * Offline test runner for the AutoIt WebView2 UDF.
 *
 * Runs, in order:
 *   1. public-safety scan  (secrets / PII / local paths / binary artifacts)
 *   2. AutoIt static analysis (block structure, includes, script-escaping rules)
 *   3. JavaScript + bridge tests
 *   4. Script injection tests
 *   5. Page interaction tests
 *   6. Extension CSP tests
 *   7. UDF surface / docs alignment
 *
 * Everything runs locally - no network access, no external services.
 *
 * Usage:
 *   node tests/run-tests.js
 *   node tests/run-tests.js --skip-git
 */
'use strict';

const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const args = process.argv.slice(2);
const skipGit = args.includes('--skip-git');

let failed = 0;

function section(title) {
    console.log(`\n=== ${title} ===`);
}

function runNodeScript(relativePath, extraArgs = []) {
    const result = spawnSync(process.execPath, [path.join(ROOT, relativePath), ...extraArgs], {
        cwd: ROOT,
        stdio: 'inherit'
    });
    if (result.status !== 0) failed++;
    return result.status === 0;
}

function walk(dir, acc = []) {
    for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
        if (entry.name === '.git' || entry.name === 'node_modules') continue;
        const full = path.join(dir, entry.name);
        if (entry.isDirectory()) walk(full, acc);
        else acc.push(full);
    }
    return acc;
}

const TEXT_EXTENSIONS = new Set([
    '.au3', '.js', '.html', '.css', '.md', '.txt', '.c', '.h', '.def', '.bat',
    '.json', '.yml', '.yaml', '.xml', '.svg', '.gitignore'
]);

const SECRET_PATTERNS = [
    { name: 'private key block', re: /-----BEGIN (RSA |EC |DSA |OPENSSH |PGP )?PRIVATE KEY-----/ },
    { name: 'AWS access key', re: /\bAKIA[0-9A-Z]{16}\b/ },
    { name: 'GitHub token', re: /\bgh[pousr]_[A-Za-z0-9]{20,}\b/ },
    { name: 'OpenAI/Anthropic style key', re: /\bsk-(?:proj-|ant-)?[A-Za-z0-9_-]{20,}\b/ },
    { name: 'Slack token', re: /\bxox[baprs]-[A-Za-z0-9-]{10,}\b/ },
    { name: 'Google API key', re: /\bAIza[0-9A-Za-z_-]{35}\b/ },
    { name: 'IBAN', re: /\bDE\d{2}(?:[ ]?\d{4}){4}[ ]?\d{2}\b/ }
];

const PII_PATTERNS = [
    { name: 'local Windows user path', re: /[A-Za-z]:\\Users\\[^\\\s"']+/ },
    { name: 'local Unix home path', re: /\/(?:home|Users)\/[a-z][a-z0-9_-]+\//i }
];

const FORBIDDEN_ARTIFACT_EXT = new Set(['.exe', '.obj', '.pdb', '.lib', '.exp', '.log', '.tmp', '.tmpfile']);

function publicSafetyScan() {
    const files = walk(ROOT);
    const problems = [];

    for (const file of files) {
        const rel = path.relative(ROOT, file).replace(/\\/g, '/');
        const ext = path.extname(file).toLowerCase();

        if (path.basename(file) === '.env' || path.basename(file).startsWith('.env.')) {
            problems.push(`${rel}: .env file must never be committed`);
            continue;
        }
        if (FORBIDDEN_ARTIFACT_EXT.has(ext)) {
            problems.push(`${rel}: build artefact must not be committed`);
            continue;
        }
        if (!TEXT_EXTENSIONS.has(ext) && ext !== '') continue;

        const content = fs.readFileSync(file, 'utf8');
        const lines = content.split(/\r?\n/);
        lines.forEach((line, idx) => {
            if (line.includes('example.com')) return; // documented placeholders
            for (const pattern of [...SECRET_PATTERNS, ...PII_PATTERNS]) {
                if (pattern.re.test(line)) {
                    problems.push(`${rel}:${idx + 1}: possible ${pattern.name}`);
                }
            }
        });
    }

    if (!skipGit) {
        const git = spawnSync('git', ['ls-files'], { cwd: ROOT, encoding: 'utf8' });
        if (git.status === 0) {
            for (const rel of git.stdout.split(/\r?\n/)) {
                if (!rel) continue;
                const ext = path.extname(rel).toLowerCase();
                if (FORBIDDEN_ARTIFACT_EXT.has(ext)) {
                    problems.push(`${rel}: build artefact is tracked by git`);
                }
            }
        }
        const status = spawnSync('git', ['status', '--porcelain'], { cwd: ROOT, encoding: 'utf8' });
        if (status.status === 0) {
            for (const line of status.stdout.split(/\r?\n/)) {
                if (!line.startsWith('??')) continue;
                const rel = line.slice(3).trim();
                const ext = path.extname(rel).toLowerCase();
                if (FORBIDDEN_ARTIFACT_EXT.has(ext)) {
                    problems.push(`${rel}: untracked build artefact in working tree`);
                }
            }
        }
    }

    for (const problem of problems) console.error(`ERROR ${problem}`);
    console.log(`[safety] scanned ${files.length} files - ${problems.length} problem(s)`);
    return problems.length === 0;
}

function main() {
    section('Public safety scan');
    if (!publicSafetyScan()) failed++;

    section('AutoIt static analysis');
    if (!runNodeScript('tests/lib/au3-analyzer.js')) failed++;

    section('JavaScript and bridge tests');
    if (!runNodeScript('tests/lib/js-bridge-tests.js')) failed++;

    section('Script injection tests');
    if (!runNodeScript('tests/lib/script-injection-tests.js')) failed++;

    section('Page interaction tests');
    if (!runNodeScript('tests/lib/page-interaction-tests.js')) failed++;
    if (!runNodeScript('tests/lib/page-rules-tests.js')) failed++;
    if (!runNodeScript('tests/lib/page-text-tests.js')) failed++;

    section('Extension CSP tests');
    if (!runNodeScript('tests/lib/extension-csp-tests.js')) failed++;

    section('UDF surface / docs alignment');
    if (!runNodeScript('tests/lib/udf-surface-tests.js')) failed++;

    console.log('');
    if (failed > 0) {
        console.error(`RESULT: ${failed} check group(s) failed`);
        process.exit(1);
    }
    console.log('RESULT: all offline checks passed');
}

main();
