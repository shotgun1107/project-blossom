#!/usr/bin/env python3
"""Verify that the 25 baseline philosophy research files remain unmodified."""

from __future__ import annotations

import hashlib
import json
import pathlib
import sys


def resolve_repo_root() -> pathlib.Path:
    script_path = pathlib.Path(__file__).resolve()
    # Expected layout: <repo>/research/nature-god-anomaly/formal-logic/scripts/check_immutability.py
    return script_path.parents[4]


def main() -> int:
    repo_root = resolve_repo_root()
    manifest_path = (
        repo_root
        / "research"
        / "nature-god-anomaly"
        / "formal-logic"
        / "registry"
        / "immutable-sources.json"
    )
    if not manifest_path.is_file():
        print(f"ERROR: manifest not found: {manifest_path}", file=sys.stderr)
        return 1

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    files = manifest.get("files", [])
    expected_count = manifest.get("file_count")
    if expected_count != len(files):
        print(
            f"ERROR: manifest file_count ({expected_count}) != len(files) ({len(files)})",
            file=sys.stderr,
        )
        return 1

    failures: list[str] = []
    for entry in files:
        rel = entry["path"]
        target = repo_root / pathlib.PurePosixPath(rel)
        if not target.is_file():
            failures.append(f"MISSING: {rel}")
            continue
        data = target.read_bytes()
        actual_bytes = len(data)
        actual_sha = hashlib.sha256(data).hexdigest()
        if actual_bytes != entry["bytes"] or actual_sha != entry["sha256"]:
            failures.append(
                f"MODIFIED: {rel} (expected {entry['bytes']}B {entry['sha256'][:12]}, "
                f"got {actual_bytes}B {actual_sha[:12]})"
            )

    if failures:
        print(f"FAIL: {len(failures)}/{len(files)} immutable source violations:", file=sys.stderr)
        for item in failures:
            print(f"  - {item}", file=sys.stderr)
        return 1

    print(f"OK: {len(files)}/{len(files)} immutable research sources verified (SHA-256 match).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
