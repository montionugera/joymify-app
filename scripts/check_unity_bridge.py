#!/usr/bin/env python3
"""Fast (<1s) Unity C# syntax, .meta GUID sidecar, and JSON/inputactions check."""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GUID_RE = re.compile(r"^guid:\s*([0-9a-f]{32})\s*$", re.MULTILINE)
DECL_RE = re.compile(r"\b(class|struct|interface|enum|namespace)\s+[A-Za-z_]\w*")


def strip_csharp_strings_and_comments(src: str) -> str:
    out: list[str] = []
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        nxt = src[i + 1] if i + 1 < n else ""
        if c == "/" and nxt == "/":
            i += 2
            while i < n and src[i] != "\n":
                i += 1
        elif c == "/" and nxt == "*":
            i += 2
            while i + 1 < n and not (src[i] == "*" and src[i + 1] == "/"):
                i += 1
            i += 2
        elif c == "@" and nxt == '"':
            i += 2
            while i < n:
                if src[i] == '"':
                    if i + 1 < n and src[i + 1] == '"':
                        i += 2
                        continue
                    i += 1
                    break
                i += 1
        elif c in ('"', "'"):
            q = c
            i += 1
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == q:
                    i += 1
                    break
                i += 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


def check_balanced(cleaned: str) -> str | None:
    pairs = {"{": "}", "(": ")", "[": "]"}
    closing = set(pairs.values())
    stack: list[str] = []
    for ch in cleaned:
        if ch in pairs:
            stack.append(pairs[ch])
        elif ch in closing:
            if not stack or stack.pop() != ch:
                return f"unmatched {ch!r}"
    return f"unclosed {stack[-1]!r}" if stack else None


def main() -> int:
    root = Path(__file__).resolve().parent.parent / "unity"
    if not root.is_dir():
        print("FAIL: unity/ directory missing", file=sys.stderr)
        return 1

    errors: list[str] = []
    cs_files = sorted(root.rglob("*.cs"))
    if not cs_files:
        errors.append("no .cs files found under unity/")

    for cs in cs_files:
        meta = Path(f"{cs}.meta")
        if not meta.is_file():
            errors.append(f"missing .meta sidecar: {cs.relative_to(root.parent)}")
        src = cs.read_text(encoding="utf-8")
        cleaned = strip_csharp_strings_and_comments(src)
        bal = check_balanced(cleaned)
        if bal:
            errors.append(f"C# syntax error in {cs.relative_to(root.parent)}: {bal}")
        if not DECL_RE.search(cleaned):
            errors.append(f"no C# type/namespace declaration in {cs.relative_to(root.parent)}")

    seen_guids: dict[str, str] = {}
    meta_files = sorted(root.rglob("*.meta"))
    for meta in meta_files:
        m = GUID_RE.search(meta.read_text(encoding="utf-8", errors="replace"))
        rel = str(meta.relative_to(root.parent))
        if not m:
            errors.append(f"missing valid 32-hex guid in {rel}")
            continue
        guid = m.group(1)
        if guid in seen_guids:
            errors.append(f"duplicate Unity GUID {guid}: {seen_guids[guid]} and {rel}")
        else:
            seen_guids[guid] = rel

    json_files = sorted(list(root.rglob("*.json")) + list(root.rglob("*.inputactions")))
    for jf in json_files:
        try:
            json.loads(jf.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            errors.append(f"invalid JSON in {jf.relative_to(root.parent)}: {exc}")

    if errors:
        for err in errors:
            print(f"FAIL: {err}", file=sys.stderr)
        return 1

    print(
        f"OK: {len(cs_files)} C# scripts, {len(meta_files)} unique .meta GUIDs, "
        f"{len(json_files)} JSON/inputactions valid"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
