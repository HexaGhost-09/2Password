#!/usr/bin/env python3
"""Generate a best-effort license inventory from the resolved Dart package graph."""
from __future__ import annotations
import json
import os
from pathlib import Path
import subprocess

def classify(text: str) -> str:
    value = text.upper()
    if "GNU AFFERO GENERAL PUBLIC LICENSE" in value and "VERSION 3" in value:
        return "AGPL-3.0"
    if "GNU GENERAL PUBLIC LICENSE" in value and "VERSION 3" in value:
        return "GPL-3.0"
    if "APACHE LICENSE" in value and "VERSION 2.0" in value:
        return "Apache-2.0"
    if "BSD 3-CLAUSE" in value or (
        "REDISTRIBUTION AND USE IN SOURCE AND BINARY FORMS" in value
        and "NEITHER THE NAME" in value
    ):
        return "BSD-3-Clause"
    if "BSD 2-CLAUSE" in value:
        return "BSD-2-Clause"
    if "MOZILLA PUBLIC LICENSE" in value and "2.0" in value:
        return "MPL-2.0"
    if "PERMISSION IS HEREBY GRANTED, FREE OF CHARGE" in value:
        return "MIT"
    if "ISC LICENSE" in value or "PERMISSION TO USE, COPY, MODIFY" in value:
        return "ISC"
    return "Needs manual review"

def main() -> None:
    result = subprocess.run(
        ["flutter", "pub", "deps", "--json"],
        check=True,
        capture_output=True,
        text=True,
    )
    graph = json.loads(result.stdout)
    cache = Path(os.environ.get("PUB_CACHE", str(Path.home() / ".pub-cache")))
    rows = []
    for package in graph.get("packages", []):
        source = package.get("source", "")
        if source in {"root", "sdk"}:
            continue
        name = package["name"]
        version = package.get("version", "unknown")
        root = cache / "hosted" / "pub.dev" / f"{name}-{version}" if source == "hosted" else None
        license_name = "Not found"
        if root is not None:
            for candidate in (
                "LICENSE", "LICENSE.md", "LICENSE.txt", "LICENCE",
                "LICENCE.md", "COPYING", "COPYING.txt", "LICENSE-MIT", "LICENSE-BSD",
            ):
                path = root / candidate
                if path.is_file():
                    license_name = classify(path.read_text(errors="replace"))
                    break
        rows.append((name, version, source, license_name))

    rows.sort(key=lambda item: item[0].lower())
    print("# Dependency and license inventory")
    print()
    print("Generated from the resolved flutter pub deps --json graph and package-cache license files.")
    print("This is a best-effort inventory, not legal advice or a substitute for reviewing full licenses and notices.")
    print()
    print("| Package | Resolved version | Source | Detected license |")
    print("|---|---:|---|---|")
    for name, version, source, license_name in rows:
        print(f"| {name} | {version} | {source} | {license_name} |")
    print()
    unknown = sum(1 for row in rows if row[3] in {"Not found", "Needs manual review"})
    print(f"Packages inventoried: {len(rows)}")
    print(f"License files requiring manual review: {unknown}")
    print()
    print("## Known project-level review item")
    print()
    print("The application repository is licensed GPL-3.0. The flutter_autofill_service upstream repository declares AGPL-3.0. GPLv3 and AGPLv3 permit combination under their section 13 terms; preserve each component's notices and satisfy corresponding-source obligations for the combined distribution. Do not change the project license automatically.")
    print()
    print("Review all transitive licenses, copyright notices, and attribution requirements before each public release.")

if __name__ == "__main__":
    main()
