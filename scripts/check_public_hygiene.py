#!/usr/bin/env python3
"""Generic public repository hygiene checker.

Scans the working tree for accidental leaks before commits or in CI:
- Secret/token formats and private key blocks
- Tracked .env files (excluding .env.example/.env.sample/.env.template)
- Tracked Python bytecode caches (*.pyc/*.pyo)
- Absolute local user/drive paths (Windows, Linux, macOS)
- Non-example RFC1918 private IPv4 addresses
- Generic AI/agent local configuration artifacts and trailers
- Optional extra denylist entries via HYGIENE_EXTRA_DENYLIST_FILE
"""

from __future__ import annotations

import os
import pathlib
import re
import subprocess
import sys

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent

BINARY_EXTENSIONS = {
    ".7z",
    ".bin",
    ".bmp",
    ".dll",
    ".dylib",
    ".exe",
    ".gif",
    ".gz",
    ".ico",
    ".jar",
    ".jpeg",
    ".jpg",
    ".mp3",
    ".mp4",
    ".nupkg",
    ".otf",
    ".pdf",
    ".png",
    ".so",
    ".tar",
    ".ttf",
    ".wav",
    ".webp",
    ".woff",
    ".woff2",
    ".zip",
}

ALLOWED_ENV_NAMES = {
    ".env.example",
    ".env.sample",
    ".env.template",
}

FORBIDDEN_FILENAMES = {
    "agents" + ".md",
    "claude.local.md",
    ".clauderc",
    ".cursorrules",
    ".windsurfrules",
    ".aider.conf.yml",
    ".aider.chat.history.md",
    ".aider.input.history",
    "id_rsa",
    "id_ed25519",
    "id_dsa",
    "id_ecdsa",
}

FORBIDDEN_KEY_EXTENSIONS = {".pem", ".key", ".p12", ".pfx"}

ALLOWED_PLACEHOLDER_USERS = {
    "app",
    "codespace",
    "default",
    "dev",
    "example",
    "me",
    "node",
    "public",
    "runner",
    "shared",
    "ubuntu",
    "user",
    "username",
    "vscode",
    "your-user",
    "your_user",
    "yourname",
    "youruser",
}

ALLOWED_EXAMPLE_IPS = {
    "10.0.0.0",
    "10.0.0.1",
    "172.16.0.0",
    "172.16.0.1",
    "192.168.0.0",
    "192.168.0.1",
    "192.168.1.0",
    "192.168.1.1",
    "192.168.1.100",
}

# Build sensitive markers indirectly so this script never self-matches.
PRIV_KEY_RX = re.compile(
    r"-----BEGIN " + r"(?:RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----"
)
CO_AUTHOR_RX = re.compile(r"^\s*Co-Authored-" + r"By:\s+", re.IGNORECASE)

SECRET_PATTERNS = [
    ("github-token", re.compile(r"\b(?:ghp|gho|ghu|ghs)_[A-Za-z0-9]{20,}\b")),
    ("github-pat", re.compile(r"\bgithub_pat_[A-Za-z0-9_]{20,}\b")),
    ("api-key-sk", re.compile(r"\bsk-(?:proj-|ant-api\d+-)?[A-Za-z0-9_-]{24,}\b")),
    ("google-api-key", re.compile(r"\bAIza[0-9A-Za-z\-_]{30,}\b")),
    ("aws-access-key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    ("slack-token", re.compile(r"\bxox[baprs]-[0-9A-Za-z-]{10,}\b")),
    ("private-key-block", PRIV_KEY_RX),
]

WIN_USER_PATH_RX = re.compile(
    r"\b[A-Za-z]:" + r"\\Users\\" + r"([A-Za-z0-9._-]+)", re.IGNORECASE
)
WIN_MAPPED_DRIVE_RX = re.compile(
    r"(?<![A-Za-z0-9_])" + "G" + r":\\[^\s\"'`<>|]+", re.IGNORECASE
)
LINUX_HOME_PATH_RX = re.compile(r"(?<![A-Za-z0-9._-])" + "/home/" + r"([A-Za-z0-9._-]+)")
MAC_HOME_PATH_RX = re.compile(r"(?<![A-Za-z0-9._-])" + "/Users/" + r"([A-Za-z0-9._-]+)")

PRIVATE_IP_RX = re.compile(
    r"(?<![\d.])("
    r"10\.\d{1,3}\.\d{1,3}\.\d{1,3}|"
    r"192\.168\.\d{1,3}\.\d{1,3}|"
    r"172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}"
    r")(?:/(\d{1,2}))?(?![\d.])"
)

PLACEHOLDER_TOKEN_HINTS = ("example", "placeholder", "your", "dummy", "xxxx", "0000")


def list_working_tree_files(root: pathlib.Path) -> list[pathlib.Path]:
    """List tracked and non-ignored untracked files via git, with rglob fallback."""
    try:
        proc = subprocess.run(
            ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"],
            cwd=root,
            capture_output=True,
            check=True,
        )
        raw_items = proc.stdout.decode("utf-8", errors="replace").split("\0")
        files: list[pathlib.Path] = []
        for item in raw_items:
            if not item:
                continue
            p = root / item
            if p.is_file() and not p.is_symlink():
                files.append(p)
        return sorted(files)
    except Exception:
        skip_dirs = {".git", "node_modules", ".venv", "venv", "__pycache__"}
        files = []
        for p in sorted(root.rglob("*")):
            if any(part in skip_dirs for part in p.parts):
                continue
            if p.is_file() and not p.is_symlink():
                files.append(p)
        return files


def load_extra_denylist() -> list[tuple[str, re.Pattern[str]]]:
    """Load optional untracked denylist patterns from HYGIENE_EXTRA_DENYLIST_FILE."""
    env_path = os.environ.get("HYGIENE_EXTRA_DENYLIST_FILE", "").strip()
    if not env_path:
        return []
    denylist_path = pathlib.Path(env_path)
    if not denylist_path.is_file():
        print(
            f"ERROR: HYGIENE_EXTRA_DENYLIST_FILE not found: {denylist_path}",
            file=sys.stderr,
        )
        sys.exit(2)
    rules: list[tuple[str, re.Pattern[str]]] = []
    for idx, raw_line in enumerate(
        denylist_path.read_text(encoding="utf-8", errors="ignore").splitlines(), 1
    ):
        entry = raw_line.strip()
        if not entry or entry.startswith("#"):
            continue
        if entry.startswith("regex:"):
            expr = entry[len("regex:") :].strip()
            rules.append((f"extra-denylist:{idx}", re.compile(expr, re.IGNORECASE)))
        else:
            rules.append(
                (f"extra-denylist:{idx}", re.compile(re.escape(entry), re.IGNORECASE))
            )
    return rules


def is_valid_ipv4(ip: str) -> bool:
    parts = ip.split(".")
    return len(parts) == 4 and all(p.isdigit() and 0 <= int(p) <= 255 for p in parts)


def is_placeholder_user(name: str) -> bool:
    low = name.strip().lower()
    if low in ALLOWED_PLACEHOLDER_USERS:
        return True
    if low.startswith("<") or low.endswith(">") or "..." in low:
        return True
    return False


def check_filename(rel_posix: str, path: pathlib.Path) -> list[str]:
    findings: list[str] = []
    name_low = path.name.lower()
    if (name_low == ".env" or name_low.startswith(".env.")) and (
        name_low not in ALLOWED_ENV_NAMES
    ):
        findings.append(f"{rel_posix}: forbidden environment file")
    if name_low in FORBIDDEN_FILENAMES:
        findings.append(f"{rel_posix}: forbidden local/agent artifact filename")
    if path.suffix.lower() in {".pyc", ".pyo"}:
        findings.append(f"{rel_posix}: tracked Python bytecode cache")
    if path.suffix.lower() in FORBIDDEN_KEY_EXTENSIONS and not any(
        hint in name_low for hint in ("example", "sample", "template", "test")
    ):
        findings.append(f"{rel_posix}: forbidden private key/certificate file")
    return findings


def check_file_content(
    rel_posix: str,
    path: pathlib.Path,
    extra_rules: list[tuple[str, re.Pattern[str]]],
) -> list[str]:
    if path.suffix.lower() in BINARY_EXTENSIONS:
        return []
    try:
        raw = path.read_bytes()
    except OSError:
        return []
    if b"\x00" in raw:
        return []

    text = raw.decode("utf-8", errors="ignore")
    findings: list[str] = []

    for line_no, line in enumerate(text.splitlines(), 1):
        for rule_name, rx in SECRET_PATTERNS:
            m = rx.search(line)
            if m:
                token_low = m.group(0).lower()
                if rule_name == "api-key-sk" and any(
                    h in token_low for h in PLACEHOLDER_TOKEN_HINTS
                ):
                    continue
                findings.append(f"{rel_posix}:{line_no}: potential secret ({rule_name})")

        for m in WIN_USER_PATH_RX.finditer(line):
            if not is_placeholder_user(m.group(1)):
                findings.append(
                    f"{rel_posix}:{line_no}: absolute Windows user path"
                )

        if WIN_MAPPED_DRIVE_RX.search(line):
            findings.append(f"{rel_posix}:{line_no}: absolute local drive path")

        for m in LINUX_HOME_PATH_RX.finditer(line):
            if not is_placeholder_user(m.group(1)):
                findings.append(f"{rel_posix}:{line_no}: absolute Linux home path")

        for m in MAC_HOME_PATH_RX.finditer(line):
            if not is_placeholder_user(m.group(1)):
                findings.append(f"{rel_posix}:{line_no}: absolute macOS home path")

        for m in PRIVATE_IP_RX.finditer(line):
            ip = m.group(1)
            cidr = m.group(2)
            if not is_valid_ipv4(ip):
                continue
            if ip in ALLOWED_EXAMPLE_IPS or cidr in {"8", "12", "16", "24"}:
                continue
            findings.append(
                f"{rel_posix}:{line_no}: non-example private IPv4 address"
            )

        if CO_AUTHOR_RX.search(line):
            findings.append(f"{rel_posix}:{line_no}: commit trailer artifact")

        for rule_name, rx in extra_rules:
            if rx.search(line):
                findings.append(f"{rel_posix}:{line_no}: matched {rule_name}")

    return findings


def main() -> int:
    extra_rules = load_extra_denylist()
    files = list_working_tree_files(REPO_ROOT)
    findings: list[str] = []

    for file_path in files:
        rel_posix = file_path.relative_to(REPO_ROOT).as_posix()
        findings.extend(check_filename(rel_posix, file_path))
        findings.extend(check_file_content(rel_posix, file_path, extra_rules))

    if findings:
        print(f"Hygiene check FAILED with {len(findings)} finding(s):", file=sys.stderr)
        for item in findings:
            print(f"  - {item}", file=sys.stderr)
        return 1

    print(f"Hygiene check PASSED: 0 findings across {len(files)} file(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
