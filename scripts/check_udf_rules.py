#!/usr/bin/env python3
"""Rules of the UDF that a reading of the code keeps, where a test on one machine cannot.

The check fails on:
- code in Include/ that reads wParam or lParam of a window message. Any process of
  the user can post the messages of a creation, so the UDF takes no pointer and no
  result code out of a message: _WV2CB_NotifyProc hands both on to CallWindowProcW
  and does nothing else with them, and a wait asks the handler of the helper DLL
  (docs/REGELWERK.md section 4.1, S-SEC-6)
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
UDF_FILES = sorted((REPO_ROOT / "Include").glob("WebView2_*.au3"))

PAYLOAD_RX = re.compile(r"""\$(?:wparam|lparam)\b|"(?:wparam|lparam)\"""", re.I)
NOTIFY_HEAD_RX = re.compile(r"""^\s*Func\s+_WV2CB_NotifyProc\s*\([^)]*\$wParam[^)]*\$lParam[^)]*\)""", re.I)
FORWARDED_RX = re.compile(r""""(wparam|lparam)"\s*,\s*\$\1\b""", re.I)


def rel(path: Path) -> str:
    return path.relative_to(REPO_ROOT).as_posix()


def without_comment(line: str) -> str:
    """The code of one line: a ; outside a string ends it."""
    quoted = False
    for index, char in enumerate(line):
        if char == '"':
            quoted = not quoted
        elif char == ";" and not quoted:
            return line[:index]
    return line


def statements(text: str) -> list[tuple[int, str]]:
    """The statements of an AutoIt file as (first line, statement), continuation lines joined."""
    result: list[tuple[int, str]] = []
    parts: list[str] = []
    first = 0
    for number, line in enumerate(text.splitlines(), 1):
        code = without_comment(line).strip()
        if not parts:
            first = number
        if code.endswith("_"):
            parts.append(code[:-1].rstrip())
            continue
        parts.append(code)
        result.append((first, " ".join(part for part in parts if part)))
        parts = []
    return result


def check_message_payload(findings: list[str]) -> int:
    """No statement of the UDF reads wParam or lParam of a window message."""
    forwarded = 0
    for path in UDF_FILES:
        text = path.read_text(encoding="utf-8", errors="replace")
        for line, statement in statements(text):
            if not PAYLOAD_RX.search(statement):
                continue
            if NOTIFY_HEAD_RX.match(statement):
                continue
            # Handed on unchanged is the one use a procedure has for them
            if "CallWindowProcW" in statement and not PAYLOAD_RX.search(FORWARDED_RX.sub("", statement)):
                forwarded += 1
                continue
            findings.append(f"{rel(path)}:{line}: reads wParam or lParam of a window message: {statement[:70]}")
    return forwarded


def main() -> int:
    findings: list[str] = []
    forwarded = check_message_payload(findings)
    if forwarded != 1:
        findings.insert(0, f"{forwarded} statement(s) of the UDF hand wParam and lParam on to CallWindowProcW, expected 1")

    if findings:
        print(f"UDF rule check FAILED with {len(findings)} finding(s):", file=sys.stderr)
        for item in findings:
            print(f"  - {item}", file=sys.stderr)
        return 1
    print(f"UDF rule check PASSED: {len(UDF_FILES)} file(s), 1 rule(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
