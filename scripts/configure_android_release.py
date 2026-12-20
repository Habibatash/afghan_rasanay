#!/usr/bin/env python3
"""Enable Android R8 code/resource shrinking on the generated Flutter project."""

from __future__ import annotations

import argparse
import re
import shutil
from pathlib import Path


def matching_brace(source: str, opening: int) -> int:
    depth = 0
    quote = None
    escaped = False
    line_comment = False
    block_comment = False
    i = opening
    while i < len(source):
        char = source[i]
        next_char = source[i + 1] if i + 1 < len(source) else ""
        if line_comment:
            if char == "\n":
                line_comment = False
            i += 1
            continue
        if block_comment:
            if char == "*" and next_char == "/":
                block_comment = False
                i += 2
            else:
                i += 1
            continue
        if quote is not None:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = None
            i += 1
            continue
        if char == "/" and next_char == "/":
            line_comment = True
            i += 2
            continue
        if char == "/" and next_char == "*":
            block_comment = True
            i += 2
            continue
        if char in ("'", '"'):
            quote = char
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return i
        i += 1
    raise RuntimeError("Unbalanced braces while locating Android release build type.")


def configure(project_root: Path, rules_file: Path) -> None:
    gradle = project_root / "android" / "app" / "build.gradle.kts"
    if not gradle.is_file():
        raise SystemExit(f"Missing generated Android Gradle file: {gradle}")

    source = gradle.read_text(encoding="utf-8")
    build_types = re.search(r"\bbuildTypes\s*\{", source)
    if not build_types:
        raise SystemExit("Could not locate buildTypes block in app/build.gradle.kts.")
    build_open = source.find("{", build_types.start())
    build_close = matching_brace(source, build_open)

    release = re.search(r"\brelease\s*\{", source[build_open + 1 : build_close])
    if not release:
        raise SystemExit("Could not locate release build type in app/build.gradle.kts.")
    release_open = source.find("{", build_open + 1 + release.start())
    release_close = matching_brace(source, release_open)
    body = source[release_open + 1 : release_close]

    first_content = next((line for line in body.splitlines() if line.strip()), "")
    indent = re.match(r"[ \t]*", first_content).group(0) if first_content else "            "
    if not indent:
        indent = "            "

    for prop in ("isMinifyEnabled", "isShrinkResources"):
        pattern = re.compile(rf"(?m)^([ \t]*){prop}\s*=\s*(?:true|false)\s*$")
        if pattern.search(body):
            body = pattern.sub(rf"\1{prop} = true", body, count=1)
        else:
            body = body.rstrip() + f"\n{indent}{prop} = true\n"

    if "proguard-android-optimize.txt" not in body or "proguard-rules.pro" not in body:
        body = body.rstrip() + (
            f'\n{indent}proguardFiles('
            'getDefaultProguardFile("proguard-android-optimize.txt"), '
            '"proguard-rules.pro")\n'
        )

    source = source[: release_open + 1] + body + source[release_close:]
    gradle.write_text(source, encoding="utf-8")

    if not rules_file.is_file():
        raise SystemExit(f"Missing checked-in ProGuard rules: {rules_file}")
    generated_rules = project_root / "android" / "app" / "proguard-rules.pro"
    generated_rules.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(rules_file, generated_rules)

    properties = project_root / "android" / "gradle.properties"
    if properties.is_file():
        current = properties.read_text(encoding="utf-8")
        cleaned = re.sub(r"(?m)^\s*android\.enableR8\.fullMode\s*=\s*false\s*\n?", "", current)
        if cleaned != current:
            properties.write_text(cleaned, encoding="utf-8")

    check = gradle.read_text(encoding="utf-8")
    release_slice = check[release_open + 1 : release_open + 1 + len(body)]
    for required in ("isMinifyEnabled = true", "isShrinkResources = true", "proguard-android-optimize.txt", "proguard-rules.pro"):
        if required not in release_slice:
            raise SystemExit(f"Failed to enable required R8 release setting: {required}")
    print("R8 enabled: code shrinking, resource shrinking, optimized defaults, and app ProGuard rules.")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--project-root", required=True, type=Path)
    parser.add_argument("--rules-file", required=True, type=Path)
    args = parser.parse_args()
    configure(args.project_root.resolve(), args.rules_file.resolve())


if __name__ == "__main__":
    main()
