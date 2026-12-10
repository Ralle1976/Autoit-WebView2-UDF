#!/usr/bin/env python3
"""Protocol consistency check between WebView2Helper.c, the AutoIt UDF and the WebView2 SDK.

WebView2.h from the SDK package in bin/webview2.nupkg is the reference. The check fails on:
- vtable indices in the UDF or the helper DLL source that differ from the header
- a vtable in the UDF that is created at a size the check cannot read, or read at anything
  but a literal element (the index of a method is spelled out in the code)
- window message IDs that differ between WebView2Helper.c and the UDF
- DllCall signatures that differ from the exported helper functions
- by-value struct arguments marshalled as a pointer (valid on x64, corrupts the stack on x86)
- helper DLLs in bin/ whose architecture or exports differ from WebView2Helper.def, or that do
  not carry the message IDs of WebView2Helper.c (built from another source)
"""

from __future__ import annotations

import re
import struct
import sys
from pathlib import Path

from webview2_sdk import REPO_ROOT, header_slots, load_sdk, owns_slot, passes_by_value, split_top_level

HELPER_C = REPO_ROOT / "src" / "WebView2Helper.c"
HELPER_DEF = REPO_ROOT / "src" / "WebView2Helper.def"
HELPER_DLLS = [REPO_ROOT / "bin" / f"WebView2Helper{suffix}.dll" for suffix in ("", "_x86", "_x64")]
UDF_FILES = sorted((REPO_ROOT / "Include").glob("WebView2_*.au3"))

# Every COM interface starts with these three slots
IUNKNOWN_SLOTS = 3
PE_MACHINES = {0x14C: "x86", 0x8664: "x64"}
RETURN_TYPES = {"void": {"none"}, "BOOL": {"bool"}, "LPCWSTR": {"wstr"}, "void*": {"ptr"}}
PARAM_TYPES = {"HWND": {"hwnd", "ptr"}, "void*": {"ptr"}, "void**": {"ptr*"}, "HRESULT*": {"long*"}}

UDF_FUNC_RX = re.compile(r"^\s*Func\s+\w+\(", re.M)
UDF_SLOTS_RX = re.compile(r'(\$\w+)\s*=\s*DllStructCreate\("ptr\[(\d+)\]"')
UDF_ACCESS_RX = re.compile(r"DllStructGetData\(\s*(\$\w+)\s*,\s*1\s*,\s*(\d+)\s*\)")
UDF_CLAIM_RX = re.compile(r"(\w+) is at index (\d+)")
# A vtable is a struct created with a layout that starts with ptr[, named anywhere in the UDF or created in place
UDF_TABLE_CREATE_RX = re.compile(r"DllStructCreate\(\s*(?=[\"']ptr\[)", re.I)
UDF_TABLE_NAME_RX = re.compile(r"(\$\w+)\s*=\s*DllStructCreate\(\s*[\"']ptr\[", re.I)
UDF_TABLE_SLOTS_RX = re.compile(r"^[\"']ptr\[\d+\][\"']$")
UDF_STRUCT_READ_RX = re.compile(r"DllStructGetData\(", re.I)
C_ACCESS_RX = re.compile(r"\)\[(\d+)\]\)\(")
C_COMMENT_RX = re.compile(r"/\*.*?\*/", re.S)
C_LINE_COMMENT_RX = re.compile(r"//[^\n]*")
C_CLAIM_RX = re.compile(r"(\w+) is at VTable index (\d+)")
EXPORT_RX = re.compile(r"__declspec\(dllexport\)\s*(\w+\*?)\s+__stdcall\s+(\w+)\s*\(([^)]*)\)\s*\{")
DLLCALL_RX = re.compile(r"DllCall\(\$__g_hWV2_HelperDll")
C_ID_RX = re.compile(r"#define WM_WV2_(\w+)\s+\((\w+)\s*\+\s*(\d+)\)")
UDF_ID_RX = re.compile(r"(?m)^[ \t]*Global Const \$WM_WV2_(\w+)\s*=\s*(\w+)\s*\+\s*(\d+)")
WINDOW_MESSAGE_BASES = {"WM_USER": 0x400, "WM_APP": 0x8000}


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8", errors="replace")


def rel(path: Path) -> str:
    return path.relative_to(REPO_ROOT).as_posix()


def line_of(text: str, pos: int) -> int:
    return text.count("\n", 0, pos) + 1


def between_parens(text: str, open_index: int) -> str:
    """Content of the parenthesized group that starts at open_index."""
    depth = 0
    for position in range(open_index, len(text)):
        if text[position] == "(":
            depth += 1
        elif text[position] == ")":
            depth -= 1
            if depth == 0:
                return text[open_index + 1:position]
    raise ValueError(f"unbalanced parentheses at offset {open_index}")


def code_only(text: str) -> str:
    """The statements of an AutoIt file: comments dropped and continuation lines joined, the line count kept."""
    lines = []
    for line in text.split("\n"):
        code, quote = "", ""
        for char in line:
            if quote:
                if char == quote:
                    quote = ""
            elif char in "\"'":
                quote = char
            elif char == ";":
                break
            code += char
        lines.append(code)
    return re.sub(r"(?<=\s)_\s*\n", "\n", "\n".join(lines))


def struct_call_args(code: str, call) -> list[str]:
    """The arguments of the struct call (DllStructCreate or DllStructGetData) that starts at call.start()."""
    return [arg.strip() for arg in split_top_level(between_parens(code, code.index("(", call.start())))]


def check_udf_vtables(interfaces: dict, sdk_structs: set[str], findings: list[str]) -> int:
    """Each vtable element the UDF reads must agree with the '<method> is at index <n>' comment above it."""
    checked = 0
    for path in UDF_FILES:
        text = read(path)
        functions = list(UDF_FUNC_RX.finditer(text))
        for number, function in enumerate(functions):
            end = functions[number + 1].start() if number + 1 < len(functions) else len(text)
            body = text[function.start():end]
            slot_counts = {var: int(count) for var, count in UDF_SLOTS_RX.findall(body)}
            accesses = [m for m in UDF_ACCESS_RX.finditer(body) if m.group(1) in slot_counts]
            claims = UDF_CLAIM_RX.findall(body)
            if len(accesses) != len(claims):
                findings.append(
                    f"{rel(path)}:{line_of(text, function.start())}: {len(accesses)} vtable access(es) "
                    f"but {len(claims)} '<method> is at index <n>' comment(s)"
                )
            for access, (method, index) in zip(accesses, claims):
                checked += 1
                where = f"{rel(path)}:{line_of(text, function.start() + access.start())}"
                var, element = access.group(1), int(access.group(2))
                index, slots = int(index), slot_counts[var]
                entries = [methods[index] for methods in interfaces.values()
                           if len(methods) == slots and index < len(methods) and methods[index][0] == method]
                if element != index + 1:
                    findings.append(f"{where}: reads element {element} of {var} but {method} is declared at index {index}")
                elif not entries:
                    findings.append(
                        f"{where}: {method} at index {index} does not fit a vtable of {slots} slots; "
                        f"WebView2.h declares it at {header_slots(interfaces, method)}"
                    )
                elif "@AutoItX64" not in body:
                    by_value = [t for t in entries[0][1] if passes_by_value(t, sdk_structs)]
                    if by_value:
                        findings.append(
                            f"{where}: {method} takes {', '.join(by_value)} by value; "
                            "push the members individually on x86 (branch on @AutoItX64)"
                        )
    return checked


def check_udf_computed_vtables(udf_texts: list[str], findings: list[str]) -> None:
    """A vtable in the UDF that is created at a size the check cannot read, or read at anything but a literal element."""
    codes = [code_only(text) for text in udf_texts]
    # A name that stands for a vtable anywhere stands for one everywhere: AutoIt ignores the case of a name
    tables = {name.lower() for code in codes for name in UDF_TABLE_NAME_RX.findall(code)}
    for path, code in zip(UDF_FILES, codes):
        for create in UDF_TABLE_CREATE_RX.finditer(code):
            layout = struct_call_args(code, create)[0]
            if not UDF_TABLE_SLOTS_RX.match(layout):
                findings.append(
                    f"{rel(path)}:{line_of(code, create.start())}: vtable created as {layout}: write the number of slots"
                )
        for read in UDF_STRUCT_READ_RX.finditer(code):
            args = struct_call_args(code, read)
            if not (UDF_TABLE_CREATE_RX.match(args[0]) or args[0].lower() in tables):
                continue
            if not (len(args) == 3 and args[1] == "1" and args[2].isdigit()):
                findings.append(
                    f"{rel(path)}:{line_of(code, read.start())}: vtable read as DllStructGetData({', '.join(args)}): "
                    "read the element as the third argument, spelled out, and name the method in a comment above"
                )


def check_helper_vtables(interfaces: dict, c_text: str, findings: list[str]) -> int:
    """Raw vtable calls in the helper need a truthful '<method> is at VTable index <n>' comment right above."""
    checked = 0
    accesses = list(C_ACCESS_RX.finditer(c_text))
    for number, access in enumerate(accesses):
        slot = int(access.group(1))
        if slot < IUNKNOWN_SLOTS:
            continue
        checked += 1
        since_previous = c_text[accesses[number - 1].end() if number else 0:access.start()]
        comments = C_COMMENT_RX.findall(since_previous)
        claim = C_CLAIM_RX.search(comments[-1]) if comments else None
        where = f"{rel(HELPER_C)}:{line_of(c_text, access.start())}"
        if claim is None:
            findings.append(f"{where}: slot {slot} is called without a '<method> is at VTable index <n>' comment directly above")
        elif int(claim.group(2)) != slot or not owns_slot(interfaces, claim.group(1), slot):
            method = claim.group(1)
            findings.append(f"{where}: slot {slot} is called as {method}, WebView2.h declares that at {header_slots(interfaces, method)}")
    return checked


def check_message_ids(c_text: str, udf_texts: list[str], findings: list[str]) -> tuple[int, list[int]]:
    """Compare the message IDs of the helper source and of the UDF; return their count in C and their numeric values."""
    # A define in a comment is no define, and one that comes last must not win over the real one
    c_text = C_LINE_COMMENT_RX.sub("", C_COMMENT_RX.sub("", c_text))
    c_ids = {name: (base, offset) for name, base, offset in C_ID_RX.findall(c_text)}
    udf_ids: dict[str, tuple[str, str]] = {}
    for text in udf_texts:
        udf_ids.update({name: (base, offset) for name, base, offset in UDF_ID_RX.findall(text)})
    values = []
    for name in sorted(c_ids.keys() | udf_ids.keys()):
        c_id, udf_id = c_ids.get(name), udf_ids.get(name)
        c_value = message_value(*c_id) if c_id else None
        udf_value = message_value(*udf_id) if udf_id else None
        # WM_APP + 100 in C and 0x8000 + 100 in the UDF are the same message.
        # A value that cannot be computed on either side would compare equal to itself, so it is a finding.
        if c_value is None or udf_value is None or c_value != udf_value:
            findings.append(
                f"WM_WV2_{name} is {' + '.join(c_id) if c_id else 'missing'} in {rel(HELPER_C)}, "
                f"{' + '.join(udf_id) if udf_id else 'missing'} in the UDF, or its base is no number and no known name"
            )
        if c_value is not None:
            values.append(c_value)
    return len(c_ids), values


def message_value(base: str, offset: str) -> int | None:
    """Numeric value of '<base> + <offset>' as Windows computes it; None for a base that is no number and no known name."""
    total = WINDOW_MESSAGE_BASES.get(base)
    if total is None:
        try:
            total = int(base, 0)
        except ValueError:
            return None
    try:
        return total + int(offset)
    except ValueError:
        return None


def check_dll_calls(c_text: str, udf_texts: list[str], findings: list[str]) -> tuple[int, list[str]]:
    """Compare the UDF's DllCall() sites with the exported helper functions; return both name lists."""
    exports: dict[str, tuple[str, list[str]]] = {}
    for match in EXPORT_RX.finditer(c_text):
        parameters = [] if match.group(3).strip() == "void" else [
            re.sub(r"\s*\*", "*", part.strip().rsplit(None, 1)[0]) for part in match.group(3).split(",")
        ]
        exports[match.group(2)] = (re.sub(r"\s*\*", "*", match.group(1)), parameters)
    def_names = [line.strip() for line in read(HELPER_DEF).splitlines() if line.strip().startswith("WV2Helper_")]

    for name in sorted(exports.keys() ^ set(def_names)):
        state = "missing from WebView2Helper.def" if name in exports else "not defined in WebView2Helper.c"
        findings.append(f"{rel(HELPER_DEF)}: {name} {state}")

    checked = 0
    for path, text in zip(UDF_FILES, udf_texts):
        text = re.sub(r"(?<=\s)_\s*\n", "\n", text)  # drop line continuations, keep the line count
        for match in DLLCALL_RX.finditer(text):
            args = [arg.strip().strip('"') for arg in split_top_level(between_parens(text, text.index("(", match.start())))]
            where = f"{rel(path)}:{line_of(text, match.start())}"
            if len(args) < 3 or len(args[3:]) % 2:
                findings.append(f"{where}: malformed DllCall()")
                continue
            checked += 1
            return_type, name, arg_types = args[1], args[2], args[3::2]
            if name not in exports:
                findings.append(f"{where}: calls {name}(), which WebView2Helper.c does not export")
                continue
            c_return, c_parameters = exports[name]
            if return_type not in RETURN_TYPES.get(c_return, {c_return}):
                findings.append(f"{where}: {name}() returns {c_return}, read as '{return_type}'")
            if len(arg_types) != len(c_parameters):
                findings.append(f"{where}: {name}() takes {len(c_parameters)} argument(s), called with {len(arg_types)}")
            for number, (c_type, arg_type) in enumerate(zip(c_parameters, arg_types)):
                if arg_type not in PARAM_TYPES.get(c_type, {c_type}):
                    findings.append(f"{where}: {name}() takes {c_type} as argument {number + 1}, passed as '{arg_type}'")
    return checked, def_names


def pe_machine_and_exports(path: Path) -> tuple[str, list[str]]:
    data = path.read_bytes()
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe:pe + 4] != b"PE\0\0":
        raise ValueError(f"{path.name} is not a PE file")
    machine, section_count = struct.unpack_from("<HH", data, pe + 4)
    optional_size = struct.unpack_from("<H", data, pe + 20)[0]
    optional = pe + 24
    magic = struct.unpack_from("<H", data, optional)[0]
    export_rva = struct.unpack_from("<I", data, optional + (96 if magic == 0x10B else 112))[0]

    sections = []
    for number in range(section_count):
        virtual_size, address, raw_size, raw_pointer = struct.unpack_from("<IIII", data, optional + optional_size + number * 40 + 8)
        sections.append((address, max(virtual_size, raw_size), raw_pointer))

    def offset(rva: int) -> int:
        for address, size, raw_pointer in sections:
            if address <= rva < address + size:
                return rva - address + raw_pointer
        raise ValueError(f"RVA {rva:#x} outside all sections")

    if not export_rva:
        return PE_MACHINES.get(machine, hex(machine)), []
    export = offset(export_rva)
    name_count = struct.unpack_from("<I", data, export + 24)[0]
    names = offset(struct.unpack_from("<I", data, export + 32)[0])
    export_names = []
    for number in range(name_count):
        start = offset(struct.unpack_from("<I", data, names + number * 4)[0])
        export_names.append(data[start:data.index(b"\0", start)].decode("ascii"))
    return PE_MACHINES.get(machine, hex(machine)), export_names


def check_helper_dlls(def_names: list[str], message_values: list[int], findings: list[str]) -> int:
    checked = 0
    for path in HELPER_DLLS:
        if not path.is_file():
            findings.append(f"{rel(path)}: missing")
            continue
        checked += 1
        machine, export_names = pe_machine_and_exports(path)
        expected_machine = "x86" if path.stem in ("WebView2Helper", "WebView2Helper_x86") else "x64"
        if machine != expected_machine:
            findings.append(f"{rel(path)}: built for {machine}, expected {expected_machine}")
        if set(export_names) != set(def_names):
            missing = sorted(set(def_names) - set(export_names))
            extra = sorted(set(export_names) - set(def_names))
            findings.append(f"{rel(path)}: exports differ from WebView2Helper.def (missing {missing}, extra {extra})")
        # The sources may agree and the DLL in bin/ may still be the one built before they did:
        # a message ID is an immediate in the code of the DLL, as a little-endian dword
        data = path.read_bytes()
        missing_ids = [hex(value) for value in message_values if struct.pack("<I", value) not in data]
        if missing_ids:
            findings.append(f"{rel(path)}: does not carry the message ID(s) {missing_ids} of {rel(HELPER_C)}: built from another source?")
    return checked


def main() -> int:
    interfaces, sdk_structs, sdk_version = load_sdk()
    if len(interfaces) < 10:
        print(f"Protocol check FAILED: only {len(interfaces)} interface(s) parsed from WebView2.h", file=sys.stderr)
        return 1
    findings: list[str] = []
    c_text = read(HELPER_C)
    udf_texts = [read(path) for path in UDF_FILES]

    udf_sites = check_udf_vtables(interfaces, sdk_structs, findings)
    check_udf_computed_vtables(udf_texts, findings)
    helper_sites = check_helper_vtables(interfaces, c_text, findings)
    message_ids, message_values = check_message_ids(c_text, udf_texts, findings)
    dll_calls, def_names = check_dll_calls(c_text, udf_texts, findings)
    dlls = check_helper_dlls(def_names, message_values, findings)

    if findings:
        print(f"Protocol check FAILED with {len(findings)} finding(s):", file=sys.stderr)
        for item in findings:
            print(f"  - {item}", file=sys.stderr)
        return 1
    print(
        f"Protocol check PASSED against WebView2 SDK {sdk_version}: {udf_sites} UDF vtable access(es), "
        f"{helper_sites} helper vtable access(es), {message_ids} message id(s), {dll_calls} DllCall signature(s), "
        f"{dlls} helper DLL(s)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
