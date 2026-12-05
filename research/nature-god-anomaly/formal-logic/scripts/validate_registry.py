#!/usr/bin/env python3
"""Validate propositions.json against schema.json, immutability manifest, DAG acyclicity, and verification evidence, and regenerate dependency-graph.md."""

from __future__ import annotations

import hashlib
import json
import pathlib
import re
import subprocess
import sys

import jsonschema

ALLOWED_AXIOMS = {"propext", "Quot.sound", "Classical.choice"}
ID_PREFIX_RE = re.compile(r"^(DEF|AX|HYP|THM|CE|OPEN|DES)-[A-Za-z0-9-]+$")
REF_RE = re.compile(r"^((?:DEF|AX|HYP|THM|CE|OPEN|DES)-[A-Za-z0-9-]+)@([1-9][0-9]*)$")


def resolve_paths() -> tuple[pathlib.Path, pathlib.Path]:
    script_path = pathlib.Path(__file__).resolve()
    formal_dir = script_path.parents[1]
    repo_root = script_path.parents[4]
    return repo_root, formal_dir


def run_immutability_check(formal_dir: pathlib.Path) -> list[str]:
    checker = formal_dir / "scripts" / "check_immutability.py"
    res = subprocess.run(
        [sys.executable, str(checker)],
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    if res.returncode != 0:
        return [f"Immutability check failed: {res.stdout} {res.stderr}".strip()]
    return []


def check_dag(nodes: dict[str, dict]) -> list[str]:
    errors: list[str] = []
    color: dict[str, int] = {k: 0 for k in nodes}  # 0=unvisited, 1=visiting, 2=done
    stack: list[str] = []

    def dfs(u: str) -> None:
        color[u] = 1
        stack.append(u)
        for v in nodes[u].get("uses", []):
            if v not in nodes:
                continue
            if color[v] == 1:
                idx = stack.index(v)
                cycle = " -> ".join(stack[idx:] + [v])
                errors.append(f"Cycle detected in `uses` DAG: {cycle}")
            elif color[v] == 0:
                dfs(v)
        stack.pop()
        color[u] = 2

    for key in nodes:
        if color[key] == 0:
            dfs(key)
    return errors


def render_dependency_graph(data: dict, nodes: dict[str, dict]) -> str:
    props = data["propositions"]
    total = len(props)
    by_kind: dict[str, int] = {}
    by_formal: dict[str, int] = {}
    by_review: dict[str, int] = {}
    by_epistemic: dict[str, int] = {}
    for p in props:
        by_kind[p["kind"]] = by_kind.get(p["kind"], 0) + 1
        by_formal[p["formal_status"]] = by_formal.get(p["formal_status"], 0) + 1
        by_review[p["review_status"]] = by_review.get(p["review_status"], 0) + 1
        by_epistemic[p["epistemic_class"]] = by_epistemic.get(p["epistemic_class"], 0) + 1

    lines: list[str] = [
        "# 명제 의존성 그래프 (자동 생성 — 수동 편집 금지)",
        "",
        f"- **Schema Version**: `{data['schema_version']}`",
        f"- **Updated At**: `{data['updated_at']}`",
        f"- **Total Propositions**: `{total}`",
        f"- **By Kind**: {', '.join(f'`{k}`={v}' for k, v in sorted(by_kind.items()))}",
        f"- **By Formal Status**: {', '.join(f'`{k}`={v}' for k, v in sorted(by_formal.items()))}",
        f"- **By Review Status**: {', '.join(f'`{k}`={v}' for k, v in sorted(by_review.items()))}",
        f"- **By Epistemic Class**: {', '.join(f'`{k}`={v}' for k, v in sorted(by_epistemic.items()))}",
        "",
        "## 명제 목록 및 의존 관계",
        "",
        "| ID@Rev | Kind | Owner | Formal Status | Review Status | Epistemic Class | Uses | Relations |",
        "|---|---|---|---|---|---|---|---|",
    ]
    for p in props:
        key = f"{p['id']}@{p['revision']}"
        uses_str = ", ".join(f"`{u}`" for u in p["uses"]) if p["uses"] else "-"
        rels = []
        for rel_type, targets in p["relations"].items():
            for link in targets:
                rels.append(f"{rel_type}: `{link['target']}`")
        rel_str = "; ".join(rels) if rels else "-"
        lines.append(
            f"| `{key}` | `{p['kind']}` | {p['owner']} | `{p['formal_status']}` | `{p['review_status']}` | `{p['epistemic_class']}` | {uses_str} | {rel_str} |"
        )

    lines.extend(["", "## 의존성 DAG (Mermaid)", "", "```mermaid", "flowchart TD"])
    def node_id(ref: str) -> str:
        return re.sub(r"[^A-Za-z0-9_]", "_", ref)

    for p in props:
        key = f"{p['id']}@{p['revision']}"
        nid = node_id(key)
        lines.append(f'  {nid}["{key} ({p["formal_status"]})"]')

    for p in props:
        key = f"{p['id']}@{p['revision']}"
        dst = node_id(key)
        for u in p["uses"]:
            lines.append(f"  {node_id(u)} --> {dst}")
        for rel_type, targets in p["relations"].items():
            for link in targets:
                lines.append(f"  {dst} -. {rel_type} .-> {node_id(link['target'])}")

    lines.append("```")
    lines.append("")
    return "\n".join(lines)


def main() -> int:
    repo_root, formal_dir = resolve_paths()
    reg_dir = formal_dir / "registry"
    schema_path = reg_dir / "schema.json"
    props_path = reg_dir / "propositions.json"
    graph_path = reg_dir / "dependency-graph.md"

    errors: list[str] = []
    errors.extend(run_immutability_check(formal_dir))

    schema = json.loads(schema_path.read_text(encoding="utf-8"))
    data = json.loads(props_path.read_text(encoding="utf-8"))

    try:
        jsonschema.validate(instance=data, schema=schema)
    except jsonschema.ValidationError as exc:
        errors.append(f"JSON Schema validation error at {list(exc.path)}: {exc.message}")

    nodes: dict[str, dict] = {}
    for idx, prop in enumerate(data.get("propositions", [])):
        pid = prop.get("id", "")
        rev = prop.get("revision", 0)
        kind = prop.get("kind", "")
        key = f"{pid}@{rev}"
        if key in nodes:
            errors.append(f"Duplicate proposition key: {key}")
        nodes[key] = prop

        m = ID_PREFIX_RE.match(pid)
        if not m or m.group(1) != kind:
            errors.append(f"Index {idx}: id '{pid}' prefix does not match kind '{kind}'")

    for key, prop in nodes.items():
        for u in prop.get("uses", []):
            if u not in nodes:
                errors.append(f"{key}: unknown dependency in `uses`: {u}")
            elif prop["kind"] == "AX" and u.startswith("HYP-"):
                errors.append(f"{key}: AX proposition must not depend on HYP '{u}' (stealth promotion forbidden)")

        for rel_type, links in prop.get("relations", {}).items():
            for link in links:
                target = link["target"]
                if target not in nodes:
                    errors.append(f"{key}: unknown target in `relations.{rel_type}`: {target}")

        ver = prop.get("verification")
        if prop.get("formal_status") == "kernel_verified" and ver is None:
            errors.append(f"{key}: formal_status='kernel_verified' requires non-null verification record")
        if ver is not None:
            if prop.get("formal_status") == "kernel_verified" and ver.get("exit_code") != 0:
                errors.append(f"{key}: kernel_verified requires exit_code == 0 (got {ver.get('exit_code')})")
            bad_ax = [a for a in ver.get("transitive_axioms", []) if a not in ALLOWED_AXIOMS]
            if bad_ax:
                errors.append(f"{key}: forbidden axioms present: {bad_ax}")
            log_rel = ver.get("log_path", "")
            log_name = pathlib.PurePosixPath(log_rel).name
            expected_sha = ver.get("log_sha256", "")
            track_name = ver.get("track", "")
            ca_pattern = re.compile(rf"^{re.escape(track_name)}-[0-9a-f]{{12}}-{re.escape(expected_sha)}\.json$")
            if not log_rel.startswith("research/nature-god-anomaly/formal-logic/audit/verify-logs/") or not ca_pattern.fullmatch(log_name):
                errors.append(
                    f"{key}: verification log_path must be content-addressed under "
                    f"research/nature-god-anomaly/formal-logic/audit/verify-logs/<track>-<fp12>-<log_sha256>.json (got '{log_rel}')"
                )
            log_file = repo_root / pathlib.PurePosixPath(log_rel)
            if not log_file.is_file():
                errors.append(f"{key}: verification log file missing: {log_rel}")
            else:
                actual_sha = hashlib.sha256(log_file.read_bytes()).hexdigest()
                if actual_sha != ver.get("log_sha256"):
                    errors.append(
                        f"{key}: log_sha256 mismatch for {log_rel} "
                        f"(expected {ver.get('log_sha256')}, got {actual_sha})"
                    )

    errors.extend(check_dag(nodes))

    if errors:
        print(f"FAIL: {len(errors)} registry validation error(s):", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    graph_md = render_dependency_graph(data, nodes)
    graph_path.write_text(graph_md, encoding="utf-8", newline="\n")
    print(f"OK: {len(nodes)} propositions validated; regenerated {graph_path.relative_to(repo_root).as_posix()}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
