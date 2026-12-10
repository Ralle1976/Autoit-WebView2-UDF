#!/usr/bin/env python3
"""Rules of the UDF that a reading of the code keeps, where a test on one machine cannot.

The check fails on:
- code in Include/ that reads wParam or lParam of a window message. Any process of
  the user can post the messages of a creation, so the UDF takes no pointer and no
  result code out of a message: _WV2CB_NotifyProc hands both on to CallWindowProcW
  and does nothing else with them, and a wait asks the handler of the helper DLL
  (docs/REGELWERK.md section 4.1, S-SEC-6)
- a function of the UDF that opens a DLL and names a system folder or the profile of
  the user. Every program of the user can write into the profile, so a DLL there
  would be loaded by every application that uses the UDF: the search knows the
  folder of the script and its bin and Include folders only
  (docs/REGELWERK.md section 4.2, S-SEC-7)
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
FUNC_HEAD_RX = re.compile(r"^\s*Func\s+(\w+)", re.I)
FUNC_END_RX = re.compile(r"^\s*EndFunc\b", re.I)
SYSTEM_PLACE_RX = re.compile(r"@(?:SystemDir|WindowsDir|LocalAppDataDir)\b", re.I)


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


def functions(text: str) -> list[tuple[str, list[tuple[int, str]]]]:
    """The functions of an AutoIt file as (name, [(line, code)])."""
    result: list[tuple[str, list[tuple[int, str]]]] = []
    name = ""
    body: list[tuple[int, str]] = []
    for number, line in enumerate(text.splitlines(), 1):
        code = without_comment(line).strip()
        head = FUNC_HEAD_RX.match(code)
        if head:
            name, body = head.group(1), []
        elif name and FUNC_END_RX.match(code):
            result.append((name, body))
            name = ""
        elif name:
            body.append((number, code))
    return result


def check_dll_search(findings: list[str]) -> None:
    """No function of the UDF that opens a DLL names a system folder or the profile of the user."""
    for path in UDF_FILES:
        for name, body in functions(path.read_text(encoding="utf-8", errors="replace")):
            if not any("dllopen" in code.lower() for _, code in body):
                continue
            for line, code in body:
                if SYSTEM_PLACE_RX.search(code):
                    findings.append(f"{rel(path)}:{line}: {name} looks for a DLL in the system folder or in the profile: {code[:60]}")


def main() -> int:
    findings: list[str] = []
    forwarded = check_message_payload(findings)
    if forwarded != 1:
        findings.insert(0, f"{forwarded} statement(s) of the UDF hand wParam and lParam on to CallWindowProcW, expected 1")
    check_dll_search(findings)

    if findings:
        print(f"UDF rule check FAILED with {len(findings)} finding(s):", file=sys.stderr)
        for item in findings:
            print(f"  - {item}", file=sys.stderr)
        return 1
    print(f"UDF rule check PASSED: {len(UDF_FILES)} file(s), 2 rule(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
