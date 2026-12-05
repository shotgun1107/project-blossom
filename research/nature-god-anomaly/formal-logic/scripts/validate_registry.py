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
DECL_MENTION_RE = re.compile(r"\b(?:Track[ABC]|Phase2CD|Phase2E|Phase2Nature)\.[A-Za-z0-9_.']+\b")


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
                raw_log = log_file.read_bytes()
                actual_sha = hashlib.sha256(raw_log).hexdigest()
                if actual_sha != expected_sha:
                    errors.append(
                        f"{key}: log_sha256 mismatch for {log_rel} "
                        f"(expected {expected_sha}, got {actual_sha})"
                    )
                else:
                    try:
                        log_data = json.loads(raw_log.decode("utf-8"))
                    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                        errors.append(f"{key}: verification log JSON unreadable ({log_rel}): {exc}")
                    else:
                        if not isinstance(log_data, dict):
                            errors.append(
                                f"{key}: verification log top-level JSON must be an object ({log_rel}, got {type(log_data).__name__})"
                            )
                        else:
                            log_fp = log_data.get("source_fingerprint")
                            has_valid_fp = isinstance(log_fp, str) and bool(re.fullmatch(r"[0-9a-f]{64}", log_fp))
                            if not has_valid_fp or ver.get("source_fingerprint") != log_fp:
                                errors.append(
                                    f"{key}: source_fingerprint mismatch (reg='{ver.get('source_fingerprint')}', log='{log_fp!r}')"
                                )
                            log_track = log_data.get("track")
                            if not isinstance(log_track, str) or ver.get("track") != log_track:
                                errors.append(
                                    f"{key}: track mismatch (reg='{ver.get('track')}', log='{log_track!r}')"
                                )
                            log_exit = log_data.get("exit_code")
                            if not (isinstance(log_exit, int) and not isinstance(log_exit, bool)) or ver.get("exit_code") != log_exit:
                                errors.append(
                                    f"{key}: exit_code mismatch (reg={ver.get('exit_code')}, log={log_exit!r})"
                                )
                            if has_valid_fp:
                                expected_ca_name = f"{track_name}-{log_fp[:12]}-{expected_sha}.json"
                                if log_name != expected_ca_name:
                                    errors.append(
                                        f"{key}: archive filename fp12/hash mismatch (expected '{expected_ca_name}', got '{log_name}')"
                                    )
                            if prop.get("formal_status") == "kernel_verified":
                                if not (isinstance(log_exit, int) and not isinstance(log_exit, bool)) or log_exit != 0:
                                    errors.append(f"{key}: log exit_code != 0 ({log_exit!r})")
                                static_errs = log_data.get("static_errors")
                                if not isinstance(static_errs, list) or len(static_errs) != 0:
                                    errors.append(f"{key}: archive log static_errors must be empty list (got {static_errs!r})")
                                forb_ax = log_data.get("forbidden_axioms_by_declaration")
                                if not isinstance(forb_ax, dict) or len(forb_ax) != 0:
                                    errors.append(
                                        f"{key}: archive log forbidden_axioms_by_declaration must be empty dict (got {forb_ax!r})"
                                    )
                                missing_decls = log_data.get("missing_declarations")
                                if not isinstance(missing_decls, list) or len(missing_decls) != 0:
                                    errors.append(
                                        f"{key}: archive log missing_declarations must be empty list (got {missing_decls!r})"
                                    )
                                for field in ("unlisted_source_declarations", "extra_manifest_declarations"):
                                    if field in log_data or track_name in {"track-cd", "track-e", "track-d-nature"}:
                                        field_val = log_data.get(field)
                                        if not isinstance(field_val, list) or len(field_val) != 0:
                                            errors.append(
                                                f"{key}: archive log {field} must be empty list (got {field_val!r})"
                                            )
                            ax_map = log_data.get("axioms_by_declaration")
                            if not isinstance(ax_map, dict):
                                errors.append(
                                    f"{key}: archive log axioms_by_declaration must be a dict (got {type(ax_map).__name__})"
                                )
                            else:
                                primary_decl = ver.get("lean_decl")
                                mentions = [m.rstrip(".,;:") for m in DECL_MENTION_RE.findall(prop.get("formal_statement", ""))]
                                req_decls = list(dict.fromkeys(([primary_decl] if primary_decl else []) + mentions))
                                if prop.get("formal_status") == "kernel_verified" and not req_decls:
                                    errors.append(f"{key}: kernel_verified proposition must bind at least one Lean declaration")
                                missing_in_log = [d for d in req_decls if d not in ax_map]
                                if missing_in_log:
                                    errors.append(
                                        f"{key}: declaration(s) missing in archive log axioms_by_declaration: {missing_in_log}"
                                    )
                                else:
                                    bad_ax_lists = [
                                        d
                                        for d in req_decls
                                        if not (isinstance(ax_map[d], list) and all(isinstance(ax, str) for ax in ax_map[d]))
                                    ]
                                    if bad_ax_lists:
                                        errors.append(
                                            f"{key}: archive log axioms_by_declaration entries must be lists of strings for {bad_ax_lists}"
                                        )
                                    else:
                                        req_ax_union = {ax for d in req_decls for ax in ax_map[d]}
                                        disallowed_in_log = sorted(req_ax_union - ALLOWED_AXIOMS)
                                        if disallowed_in_log:
                                            errors.append(f"{key}: disallowed axioms in archive log: {disallowed_in_log}")
                                        reg_ax_set = set(ver.get("transitive_axioms", []))
                                        if not req_ax_union.issubset(reg_ax_set):
                                            errors.append(
                                                f"{key}: transitive_axioms {sorted(reg_ax_set)} misses required log axioms {sorted(req_ax_union)}"
                                            )
                            if ver.get("uses_classical") != ("Classical.choice" in ver.get("transitive_axioms", [])):
                                errors.append(
                                    f"{key}: uses_classical={ver.get('uses_classical')} inconsistent with transitive_axioms={ver.get('transitive_axioms')}"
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
