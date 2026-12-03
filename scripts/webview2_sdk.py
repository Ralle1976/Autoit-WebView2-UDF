"""Reader for the WebView2 SDK header that ships in bin/webview2.nupkg.

The header declares every interface as a C vtable struct and again as a C++ class. This module
reads the vtable structs, so a slot number already includes the three IUnknown methods at
indices 0 to 2 - the same numbering a `DllStructCreate("ptr[N]")` read relies on.
"""

from __future__ import annotations

import re
import zipfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SDK_PACKAGE = REPO_ROOT / "bin" / "webview2.nupkg"
SDK_HEADER = "build/native/include/WebView2.h"
SDK_SPEC = "Microsoft.Web.WebView2.nuspec"

# C parameter types that AutoIt passes the same way on x86 and x64
SCALARS = {
    "HRESULT", "BOOL", "int", "INT", "INT32", "UINT", "UINT32", "INT64", "UINT64", "LONG", "ULONG",
    "DWORD", "WORD", "BYTE", "DOUBLE", "double", "float", "HANDLE", "HWND", "LPCWSTR", "LPWSTR", "BSTR",
    "REFIID", "EventRegistrationToken",
}

STRUCT_RX = re.compile(r"typedef struct (\w+)\s*\{(.*?)\n\s*\}\s*(\w+);", re.S)
METHOD_RX = re.compile(
    r"DECLSPEC_XFGVIRT\(\s*\w+\s*,\s*(\w+)\s*\)\s*"  # method
    r"(?:/\*.*?\*/\s*)?\w+\s*\(\s*STDMETHODCALLTYPE\s*\*\s*\w+\s*\)\s*\((.*?);",  # prototype parameters
    re.S,
)
ANNOTATION_RX = re.compile(r"/\*.*?\*/", re.S)
SAL_RX = re.compile(r"(?<!\w)_[A-Z][A-Za-z_]*_(?!\w)")


def split_top_level(text: str) -> list[str]:
    """Split on commas that are outside parentheses."""
    parts, depth, start = [], 0, 0
    for position, char in enumerate(text):
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
        elif char == "," and depth == 0:
            parts.append(text[start:position])
            start = position + 1
    parts.append(text[start:])
    return parts


def param_types(params: str) -> list[str]:
    """C types of a prototype's parameters, 'This' excluded, e.g. ['HWND', 'ICoreWebView2Controller**']."""
    params = SAL_RX.sub("", ANNOTATION_RX.sub("", params)).strip().rstrip(")")
    types = []
    for part in split_top_level(params):
        words = part.replace("*", " * ").split()  # 'ICoreWebView2 **CoreWebView2' -> ['ICoreWebView2', '*', '*', 'CoreWebView2']
        if len(words) > 1 and words[-1] != "This":
            types.append("".join(word if word == "*" else f" {word}" for word in words[:-1]).strip())
    return types


def load_sdk() -> tuple[dict[str, list[tuple[str, list[str]]]], set[str], str]:
    """Return {interface: [(method, [parameter types])]} in vtable order, SDK struct names, SDK version."""
    with zipfile.ZipFile(SDK_PACKAGE) as package:
        header = package.read(SDK_HEADER).decode("utf-8", errors="replace")
        spec = package.read(SDK_SPEC).decode("utf-8", errors="replace")

    interfaces: dict[str, list[tuple[str, list[str]]]] = {}
    structs: set[str] = set()
    for tag, body, name in STRUCT_RX.findall(header):
        if tag.endswith("Vtbl"):
            interfaces[name.removesuffix("Vtbl")] = [(method, param_types(params)) for method, params in METHOD_RX.findall(body)]
        else:
            structs.add(name)
    version = re.search(r"<version>([^<]+)</version>", spec)
    return interfaces, structs, version.group(1) if version else "?"


def owns_slot(interfaces: dict, method: str, slot: int) -> bool:
    return any(slot < len(methods) and methods[slot][0] == method for methods in interfaces.values())


def header_slots(interfaces: dict, method: str) -> str:
    """Where WebView2.h declares a method, e.g. 'index 25 of ICoreWebView2Controller (+3 more)'."""
    hits = [(name, slot) for name, methods in interfaces.items() for slot, entry in enumerate(methods) if entry[0] == method]
    if not hits:
        return "no such method"
    first = min(slot for _, slot in hits)
    owners = [name for name, slot in hits if slot == first]
    more = f" (+{len(owners) - 1} more)" if len(owners) > 1 else ""
    return f"index {first} of {owners[0]}{more}"


def passes_by_value(c_type: str, sdk_structs: set[str]) -> bool:
    """True for types AutoIt cannot hand over as a single pointer or scalar."""
    c_type = c_type.replace("const ", "")
    if c_type.endswith("*") or c_type in SCALARS:
        return False
    return not c_type.startswith("COREWEBVIEW2_") or c_type in sdk_structs
