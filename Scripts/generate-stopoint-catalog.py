#!/usr/bin/env python3
"""
Stop-oint catalog code generator (macro-free).

Scans Swift sources for the marker comment:

    // stopoint:catalog "Display Name"
    enum SomeApi: BaseTargetType { ... }

and generates `StopOintCatalogProvider` conformances plus a single
`StopOintGenerated.registerAll()` entry point. This replaces the
`@StopOintCatalog` Swift macro so a host app can build on CI without the
"macro must be enabled" trust prompt.

This script ships inside the Stop-oint Swift package and is meant to be invoked
from a host app's Run Script build phase, pointing at the app's own sources:

    python3 "$SCRIPT" "<SOURCE_DIR>" "<OUTPUT_FILE>"

Arguments (CLI args take precedence over environment variables):
    SOURCE_DIR   argv[1] or $STOPOINT_SOURCE_DIR   (directory to scan)
    OUTPUT_FILE  argv[2] or $STOPOINT_OUTPUT_FILE  (Swift file to (re)write)

If OUTPUT_FILE is omitted it defaults to
    <SOURCE_DIR>/StopOintGenerated.swift
"""

import os
import re
import sys

MARKER_RE = re.compile(r'//\s*stopoint:catalog\s*"([^"]+)"')
ENUM_RE = re.compile(r'^\s*(?:public\s+|internal\s+|private\s+|fileprivate\s+)?'
                     r'(?:indirect\s+)?enum\s+([A-Za-z_]\w*)')
CASE_ELEMENT_RE = re.compile(r'^([A-Za-z_]\w*)\s*(?:\((.*)\))?\s*$')

PRIMITIVE_PLACEHOLDERS = {
    "String": '""',
    "Int": "0",
    "Int8": "0",
    "Int16": "0",
    "Int32": "0",
    "Int64": "0",
    "UInt": "0",
    "UInt8": "0",
    "UInt16": "0",
    "UInt32": "0",
    "UInt64": "0",
    "Bool": "false",
    "Double": "0",
    "Float": "0",
    "CGFloat": "0",
    "URL": 'URL(fileURLWithPath: "/")',
    "UUID": "UUID()",
}


def sanitize(text):
    """Replace comment/string contents with spaces while preserving length
    and newlines, so brace-depth tracking and parsing ignore them."""
    out = []
    i = 0
    n = len(text)
    state = "code"
    while i < n:
        c = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if state == "code":
            if c == "/" and nxt == "/":
                out.append("  ")
                i += 2
                state = "line_comment"
            elif c == "/" and nxt == "*":
                out.append("  ")
                i += 2
                state = "block_comment"
            elif text[i:i + 3] == '"""':
                out.append("   ")
                i += 3
                state = "multistring"
            elif c == '"':
                out.append(" ")
                i += 1
                state = "string"
            else:
                out.append(c)
                i += 1
        elif state == "line_comment":
            if c == "\n":
                out.append("\n")
                i += 1
                state = "code"
            else:
                out.append("\t" if c == "\t" else " ")
                i += 1
        elif state == "block_comment":
            if c == "*" and nxt == "/":
                out.append("  ")
                i += 2
                state = "code"
            else:
                out.append("\n" if c == "\n" else " ")
                i += 1
        elif state == "string":
            if c == "\\":
                out.append("  ")
                i += 2
            elif c == '"':
                out.append(" ")
                i += 1
                state = "code"
            else:
                out.append("\n" if c == "\n" else " ")
                i += 1
        elif state == "multistring":
            if text[i:i + 3] == '"""':
                out.append("   ")
                i += 3
                state = "code"
            else:
                out.append("\n" if c == "\n" else " ")
                i += 1
    return "".join(out)


def split_top_level(s, sep=","):
    """Split on `sep` only when not nested inside (), [], {}, <>."""
    parts = []
    depth = 0
    cur = ""
    for ch in s:
        if ch in "([{<":
            depth += 1
        elif ch in ")]}>":
            depth = max(0, depth - 1)
        if ch == sep and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    parts.append(cur)
    return parts


def placeholder_for_type(type_name):
    t = type_name.strip()
    if t in PRIMITIVE_PLACEHOLDERS:
        return PRIMITIVE_PLACEHOLDERS[t]
    if t.endswith("?") or t.startswith("Optional<"):
        return "nil"
    if t.startswith("[") and t.endswith("]"):
        return "[]"
    return f"{t}.stopointSample"


def parse_param(param):
    """Return (label_or_None, placeholder_value) for one associated value."""
    param = param.strip()
    if ":" in param:
        left, right = param.split(":", 1)
        type_name = right.strip()
        names = left.split()
        first = names[0] if names else None
        if first and first != "_":
            label = first
        elif len(names) > 1:
            label = names[1]
        else:
            label = None
    else:
        label = None
        type_name = param
    return label, placeholder_for_type(type_name)


def build_case_expression(element):
    """Turn `name(label: Type, ...)` into `.name(label: value, ...)`."""
    m = CASE_ELEMENT_RE.match(element.strip())
    if not m:
        return None
    name = m.group(1)
    params_blob = m.group(2)
    if not params_blob or not params_blob.strip():
        return f".{name}"
    args = []
    for param in split_top_level(params_blob):
        if not param.strip():
            continue
        label, value = parse_param(param)
        args.append(f"{label}: {value}" if label else value)
    return f".{name}(" + ", ".join(args) + ")"


def extract_enum_cases(sanitized_lines, enum_line_index):
    """Collect enum case expressions for the enum starting at the given line."""
    cases = []
    depth = 0
    started = False
    for idx in range(enum_line_index, len(sanitized_lines)):
        line = sanitized_lines[idx]
        start_depth = depth
        if started and start_depth == 1:
            stripped = line.strip()
            if stripped.startswith("case "):
                body = stripped[len("case "):]
                for element in split_top_level(body):
                    if not element.strip():
                        continue
                    expr = build_case_expression(element)
                    if expr:
                        cases.append(expr)
        for ch in line:
            if ch == "{":
                depth += 1
                started = True
            elif ch == "}":
                depth -= 1
                if started and depth == 0:
                    return cases
    return cases


def discover(source_dir, skip_path=None):
    """Return a list of (display_name, enum_name, [case_exprs])."""
    skip_abs = os.path.abspath(skip_path) if skip_path else None
    catalogs = []
    for root, _dirs, files in os.walk(source_dir):
        for filename in files:
            if not filename.endswith(".swift"):
                continue
            path = os.path.join(root, filename)
            if skip_abs and os.path.abspath(path) == skip_abs:
                continue
            try:
                with open(path, "r", encoding="utf-8") as handle:
                    text = handle.read()
            except (OSError, UnicodeDecodeError):
                continue
            if "stopoint:catalog" not in text:
                continue
            orig_lines = text.split("\n")
            sanitized_lines = sanitize(text).split("\n")
            for index, line in enumerate(orig_lines):
                marker = MARKER_RE.search(line)
                if not marker:
                    continue
                display_name = marker.group(1)
                enum_index = None
                enum_name = None
                for look in range(index + 1, min(index + 6, len(orig_lines))):
                    enum_match = ENUM_RE.match(orig_lines[look])
                    if enum_match:
                        enum_index = look
                        enum_name = enum_match.group(1)
                        break
                if enum_index is None:
                    sys.stderr.write(
                        f"warning: stopoint marker without enum in {path}:{index + 1}\n"
                    )
                    continue
                cases = extract_enum_cases(sanitized_lines, enum_index)
                catalogs.append((display_name, enum_name, cases))
    catalogs.sort(key=lambda item: (item[0].lower(), item[1]))
    return catalogs


def render(catalogs):
    lines = [
        "//",
        "//  StopOintGenerated.swift",
        "//",
        "//  Generated by Stop-oint's generate-stopoint-catalog.py. DO NOT EDIT.",
        "//  Add or remove endpoints behind a stopoint catalog marker comment",
        "//  and rebuild; this file is regenerated automatically.",
        "//",
        "",
        "import StopOint",
        "import Foundation",
        "",
    ]

    for display_name, enum_name, cases in catalogs:
        lines.append(f"extension {enum_name}: StopOintCatalogProvider {{")
        lines.append(f'    static var endpointDisplayName: String {{ "{display_name}" }}')
        lines.append("")
        lines.append(f"    static var endpointSamples: [{enum_name}] {{")
        if cases:
            lines.append("        [")
            for case_expr in cases:
                lines.append(f"            {case_expr},")
            lines.append("        ]")
        else:
            lines.append("        []")
        lines.append("    }")
        lines.append("}")
        lines.append("")

    lines.append("enum StopOintGenerated {")
    lines.append("    static func registerAll() {")
    if catalogs:
        for _display_name, enum_name, _cases in catalogs:
            lines.append(f"        StopOintCatalog.register({enum_name}.self)")
    else:
        lines.append("        // No stopoint catalog markers found.")
    lines.append("    }")
    lines.append("}")
    lines.append("")
    return "\n".join(lines)


def main():
    source_dir = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("STOPOINT_SOURCE_DIR")
    output_file = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("STOPOINT_OUTPUT_FILE")

    if not source_dir:
        sys.stderr.write(
            "warning: Stop-oint generator: no SOURCE_DIR given "
            "(argv[1] or $STOPOINT_SOURCE_DIR); skipping.\n"
        )
        return

    if not os.path.isdir(source_dir):
        sys.stderr.write(
            f"warning: Stop-oint generator: SOURCE_DIR not found: {source_dir}; skipping.\n"
        )
        return

    if not output_file:
        output_file = os.path.join(source_dir, "StopOintGenerated.swift")

    catalogs = discover(source_dir, skip_path=output_file)
    new_content = render(catalogs)

    existing = None
    if os.path.exists(output_file):
        with open(output_file, "r", encoding="utf-8") as handle:
            existing = handle.read()

    if existing == new_content:
        print(f"StopOint catalog up to date ({len(catalogs)} endpoint groups).")
        return

    os.makedirs(os.path.dirname(os.path.abspath(output_file)), exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as handle:
        handle.write(new_content)
    print(f"Generated StopOint catalog for {len(catalogs)} endpoint groups -> {output_file}")


if __name__ == "__main__":
    main()
