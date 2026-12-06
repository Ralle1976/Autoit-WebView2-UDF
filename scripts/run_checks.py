#!/usr/bin/env python3
"""Run every check this repository can run without a compiler.

Steps: public hygiene, WebView2 protocol, JavaScript syntax (node --check) and, when Au3Check.exe
is available, the AutoIt syntax of every .au3 file.

Usage:
    python scripts/run_checks.py [--au3check <Au3Check.exe>]

Au3Check.exe is located through --au3check, the AU3CHECK environment variable or an AutoIt
installation in its default location; otherwise the AutoIt step is reported as skipped.
REQUIRE_TOOLS=1 (set by CI) turns a missing Node.js into a failure instead of a skip.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

from check_public_hygiene import list_working_tree_files

REPO_ROOT = Path(__file__).resolve().parent.parent
SCRIPT_CHECKS = ["check_public_hygiene.py", "check_protocol.py"]


def working_tree_files(suffix: str) -> list[Path]:
    return [path for path in list_working_tree_files(REPO_ROOT) if path.suffix.lower() == suffix]


def find_au3check(explicit: str | None) -> Path | None:
    candidates = [explicit, os.environ.get("AU3CHECK")]
    for variable in ("ProgramFiles(x86)", "ProgramFiles"):
        candidates.append(os.path.join(os.environ.get(variable, ""), "AutoIt3", "Au3Check.exe"))
    return next((Path(candidate) for candidate in candidates if candidate and Path(candidate).is_file()), None)


def check_javascript(node: str, files: list[Path]) -> list[str]:
    findings = []
    for path in files:
        process = subprocess.run([node, "--check", str(path)], capture_output=True, text=True, errors="replace")
        if process.returncode != 0:
            findings.append(f"{path.relative_to(REPO_ROOT).as_posix()}: node --check failed\n{process.stderr.strip()}")
    return findings


def check_autoit(au3check: Path, files: list[Path]) -> list[str]:
    findings = []
    for path in files:
        # Au3Check resolves relative #include paths against the current directory
        process = subprocess.run([str(au3check), path.name], cwd=path.parent, capture_output=True, text=True,
                                 errors="replace", timeout=60)
        if process.returncode != 0:
            findings.append(f"{path.relative_to(REPO_ROOT).as_posix()}: Au3Check failed\n{process.stdout.strip()}")
    return findings


def main() -> int:
    parser = argparse.ArgumentParser(description="Run every repository check.")
    parser.add_argument("--au3check", help="path to Au3Check.exe; enables the AutoIt syntax check")
    args = parser.parse_args()

    failed = 0
    for script in SCRIPT_CHECKS:
        print(f"==> {script}", flush=True)
        failed += subprocess.run([sys.executable, str(REPO_ROOT / "scripts" / script)]).returncode != 0

    required = os.environ.get("REQUIRE_TOOLS") == "1"
    steps = [
        ("JavaScript syntax (node --check)", shutil.which("node"), ".js", check_javascript, required),
        ("AutoIt syntax (Au3Check)", find_au3check(args.au3check), ".au3", check_autoit, False),
    ]
    for name, tool, suffix, check, needed in steps:
        files = working_tree_files(suffix)
        if tool is None:
            state = "FAILED" if needed else "SKIPPED"
            print(f"{state}: {name} over {len(files)} file(s), tool not found.", file=sys.stderr if needed else sys.stdout)
            failed += needed
            continue
        print(f"==> {name}", flush=True)
        findings = check(tool, files)
        if findings:
            print(f"FAILED: {name}, {len(findings)} finding(s):", file=sys.stderr)
            for item in findings:
                print(f"  - {item}", file=sys.stderr)
            failed += 1
        else:
            print(f"PASSED: {name}, {len(files)} file(s).")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
