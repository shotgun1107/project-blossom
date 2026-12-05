#!/usr/bin/env python3
"""Merge Phase 2 submissions (track-cd, track-e, track-d-nature) with canonical shared-root Lean verification logs into registry/propositions.json."""

from __future__ import annotations

import copy
import datetime
import hashlib
import json
import os
import pathlib
import re
import subprocess
import sys
import uuid

DECL_MENTION_RE = re.compile(r"\b(?:Phase2CD|Phase2E|Phase2Nature)\.[A-Za-z0-9_.']+\b")


def resolve_paths() -> tuple[pathlib.Path, pathlib.Path]:
    script_path = pathlib.Path(__file__).resolve()
    formal_dir = script_path.parents[1]
    repo_root = script_path.parents[4]
    return repo_root, formal_dir


def write_immutable_archive(archive_dir: pathlib.Path, track: str, fp12: str, raw: bytes) -> tuple[pathlib.Path, str]:
    sha = hashlib.sha256(raw).hexdigest()
    archive_dir.mkdir(parents=True, exist_ok=True)
    archive_path = archive_dir / f"{track}-{fp12}-{sha}.json"
    tmp_path = archive_dir / f".tmp-{track}-{os.getpid()}-{uuid.uuid4().hex}.json"
    try:
        with open(tmp_path, "xb") as fh:
            fh.write(raw)
            fh.flush()
            os.fsync(fh.fileno())
        try:
            os.link(tmp_path, archive_path)
        except FileExistsError:
            existing_sha = hashlib.sha256(archive_path.read_bytes()).hexdigest()
            if existing_sha != sha:
                raise FileExistsError(
                    f"Refusing to overwrite immutable archive {archive_path}: "
                    f"existing sha256={existing_sha}, new sha256={sha}"
                )
    finally:
        tmp_path.unlink(missing_ok=True)
    return archive_path, sha


def archive_verify_log(repo_root: pathlib.Path, formal_dir: pathlib.Path, track: str) -> tuple[dict, str, str]:
    latest_path = repo_root / f"build/formal-logic/verify-logs/latest-{track}.json"
    raw = latest_path.read_bytes()
    data = json.loads(raw.decode("utf-8"))
    if data.get("exit_code") != 0:
        raise RuntimeError(f"{track} verification log has non-zero exit_code: {data.get('exit_code')}")
    fp12 = data["source_fingerprint"][:12]
    archive_dir = formal_dir / "audit" / "verify-logs"
    archive_path, sha = write_immutable_archive(archive_dir, track, fp12, raw)
    archive_rel = archive_path.relative_to(repo_root).as_posix()
    return data, archive_rel, sha


def normalize_track_witness_paths(track: str, files: list[str]) -> list[str]:
    prefix = f"research/nature-god-anomaly/formal-logic/tracks/{track}/"
    out: list[str] = []
    for f in files:
        norm = f.replace("\\", "/")
        if norm.startswith(prefix) or norm.startswith("research/"):
            out.append(norm)
        else:
            out.append(prefix + norm.lstrip("./"))
    return out


def compute_axioms_for_decls(
    track: str, prop_key: str, log_data: dict, decls: list[str], primary_decl: str | None
) -> tuple[list[str], list[str], bool]:
    ax_map: dict[str, list[str]] = log_data.get("axioms_by_declaration", {})
    missing = [d for d in decls if d not in ax_map]
    if missing:
        raise RuntimeError(f"{track} / {prop_key}: declaration(s) missing from audited axioms log: {missing}")
    primary_ax = sorted(ax_map[primary_decl]) if primary_decl else []
    found: set[str] = set()
    for d in decls:
        found.update(ax_map[d])
    ordered = sorted(found)
    return primary_ax, ordered, ("Classical.choice" in ordered)


def make_verification_record(
    track: str,
    prop_key: str,
    log_data: dict,
    log_rel: str,
    log_sha: str,
    lean_decl: str | None,
    all_decls: list[str],
    argument_summary: str,
    witness_files: list[str],
    local_hypotheses: list[str],
    verified_by: str,
    verdict_reason: str,
) -> dict:
    primary_ax, axioms, uses_classical = compute_axioms_for_decls(track, prop_key, log_data, all_decls, lean_decl)
    tc = log_data["toolchain"]
    toolchain_str = f"{tc['lean_version']} / {tc['lake_version']}"
    bundle_note = (
        f"[primary={lean_decl} axioms={primary_ax}; audited_bundle({len(all_decls)})={all_decls}; "
        f"union_axioms={axioms}]"
    )
    return {
        "argument_summary": argument_summary,
        "witness_files": normalize_track_witness_paths(track, witness_files),
        "track": track,
        "lean_decl": lean_decl,
        "local_hypotheses": local_hypotheses,
        "transitive_axioms": axioms,
        "uses_classical": uses_classical,
        "source_fingerprint": log_data["source_fingerprint"],
        "toolchain": toolchain_str,
        "command": f"python research/nature-god-anomaly/formal-logic/scripts/verify_lean.py --track {track} --clean",
        "cwd": log_data["cwd"],
        "exit_code": log_data["exit_code"],
        "log_path": log_rel,
        "log_sha256": log_sha,
        "verified_by": verified_by,
        "verdict_reason": f"{verdict_reason} {bundle_note}",
    }


def dedupe_history(entries: list[dict]) -> list[dict]:
    out: list[dict] = []
    seen: set[str] = set()
    for item in entries:
        sig = json.dumps(item, ensure_ascii=False, sort_keys=True)
        if sig not in seen:
            seen.add(sig)
            out.append(item)
    return out


def main() -> int:
    repo_root, formal_dir = resolve_paths()
    reg_path = formal_dir / "registry" / "propositions.json"
    reg = json.loads(reg_path.read_text(encoding="utf-8"))
    now_iso = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=9))).isoformat(timespec="seconds")

    assert len(reg["propositions"]) >= 67, f"Expected at least 67 Phase 1 propositions, got {len(reg['propositions'])}"
    phase1_67 = copy.deepcopy(reg["propositions"][:67])
    phase1_keys = {f"{p['id']}@{p['revision']}" for p in phase1_67}

    logs = {t: archive_verify_log(repo_root, formal_dir, t) for t in ("track-cd", "track-e", "track-d-nature")}

    bindings_c = json.loads(
        (formal_dir / "tracks/track-cd/evidence-c/registry-check.json").read_text(encoding="utf-8")
    ).get("bindings", {})

    by_key: dict[str, dict] = {}
    ordered_keys: list[str] = []
    for p in reg["propositions"]:
        key = f"{p['id']}@{p['revision']}"
        by_key[key] = copy.deepcopy(p)
        ordered_keys.append(key)

    submissions = [
        ("track-cd", formal_dir / "tracks/track-cd/propositions-submission-c.json", "Sol C"),
        ("track-cd", formal_dir / "tracks/track-cd/propositions-submission-d.json", "Sol D"),
        ("track-e", formal_dir / "tracks/track-e/propositions-submission.json", "Sol E"),
        ("track-d-nature", formal_dir / "tracks/track-d-nature/propositions-submission.json", "Sol D"),
    ]

    merged_shared_open_keys: set[str] = set()

    for track_name, sub_path, submitter in submissions:
        sub = json.loads(sub_path.read_text(encoding="utf-8"))
        log_data, log_rel, log_sha = logs[track_name]

        for item in sub["propositions"]:
            key = f"{item['id']}@{item['revision']}"
            if key in phase1_keys:
                raise RuntimeError(f"Refusing to overwrite Phase 1 proposition: {key}")

            entry = copy.deepcopy(item)
            entry["review_status"] = "unreviewed"

            if key == "OPEN-CD-revision@1":
                entry["formal_status"] = "unverified"
                entry["verification"] = None
                if key in merged_shared_open_keys:
                    existing = by_key[key]
                    existing["history"] = dedupe_history(existing["history"] + entry["history"])
                    existing["history"].append(
                        {
                            "date": now_iso,
                            "actor": "Neon",
                            "reason": "Sol C·Sol D 공동 제출의 OPEN-CD-revision@1 이력을 통합(미결 유지)",
                            "prev_status": existing["formal_status"],
                            "new_status": "unverified",
                            "affected_ids": [key],
                        }
                    )
                    continue
                merged_shared_open_keys.add(key)

            elif submitter == "Sol C" and track_name == "track-cd" and key in bindings_c:
                b = bindings_c[key]
                primary_decl = b["representative"]
                sup_decls = b.get("support_declarations", [])
                mentioned = [m.rstrip(".,;:") for m in DECL_MENTION_RE.findall(entry.get("formal_statement", ""))]
                all_decls = list(dict.fromkeys([primary_decl, *sup_decls, *mentioned]))
                rw = entry.get("realization_witness")
                wfiles = [rw] if rw else []
                prev_sub_status = entry["formal_status"]
                entry["verification"] = make_verification_record(
                    track=track_name,
                    prop_key=key,
                    log_data=log_data,
                    log_rel=log_rel,
                    log_sha=log_sha,
                    lean_decl=primary_decl,
                    all_decls=all_decls,
                    argument_summary=entry.get("pi_restatement") or entry["statement_ko"],
                    witness_files=wfiles,
                    local_hypotheses=entry.get("explicit_premises", []),
                    verified_by="Neon shared-root Lean audit (Phase 2 Sol C submission)",
                    verdict_reason="공용 루트 clean 빌드 및 #print axioms 전수 감사 통과.",
                )
                entry["formal_status"] = "kernel_verified"
                entry["history"].append(
                    {
                        "date": now_iso,
                        "actor": "Neon",
                        "reason": f"{track_name} ({submitter}) 공용 루트 재검증 로그({log_sha[:12]})로 커널 검증 바인딩",
                        "prev_status": prev_sub_status,
                        "new_status": "kernel_verified",
                        "affected_ids": [key],
                    }
                )

            elif entry.get("verification") is not None:
                v = entry["verification"]
                primary_decl = v.get("lean_decl")
                mentioned = [m.rstrip(".,;:") for m in DECL_MENTION_RE.findall(entry.get("formal_statement", ""))]
                all_decls = list(dict.fromkeys(([primary_decl] if primary_decl else []) + mentioned))
                entry["verification"] = make_verification_record(
                    track=track_name,
                    prop_key=key,
                    log_data=log_data,
                    log_rel=log_rel,
                    log_sha=log_sha,
                    lean_decl=primary_decl,
                    all_decls=all_decls,
                    argument_summary=v["argument_summary"],
                    witness_files=v.get("witness_files", []),
                    local_hypotheses=v.get("local_hypotheses", []),
                    verified_by=f"Neon shared-root Lean audit ({v.get('verified_by', submitter)})",
                    verdict_reason="공용 루트 clean 빌드 및 #print axioms 전수 감사 재현 통과.",
                )

            if key in by_key:
                prev_status = by_key[key]["formal_status"]
                if key != "OPEN-CD-revision@1":
                    already_reason = f"{track_name} ({submitter})"
                    if not any(already_reason in h.get("reason", "") for h in entry["history"]):
                        entry["history"].append(
                            {
                                "date": now_iso,
                                "actor": "Neon",
                                "reason": f"{track_name} ({submitter}) 공용 루트 재검증 로그({log_sha[:12]})로 정규화 병합",
                                "prev_status": prev_status,
                                "new_status": entry["formal_status"],
                                "affected_ids": [key],
                            }
                        )
                by_key[key] = entry
            else:
                if not any(h.get("actor") == "Neon" for h in entry["history"]):
                    entry["history"].append(
                        {
                            "date": now_iso,
                            "actor": "Neon",
                            "reason": f"{track_name} ({submitter}) 자율 발굴 신규 판본 병합 및 공용 루트 감사 바인딩({log_sha[:12]})",
                            "prev_status": entry["formal_status"],
                            "new_status": entry["formal_status"],
                            "affected_ids": [key],
                        }
                    )
                by_key[key] = entry
                ordered_keys.append(key)

    merged_props = [by_key[k] for k in ordered_keys]
    assert merged_props[:67] == phase1_67, "Phase 1 67 propositions were modified!"
    assert len(merged_props) == 110, f"Expected 110 total propositions (94 + 16), got {len(merged_props)}"

    merged = {
        "schema_version": reg["schema_version"],
        "updated_at": now_iso,
        "propositions": merged_props,
    }
    reg_path.write_text(json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"Merged {len(merged_props)} propositions (Phase 1 67 preserved + Phase 2 {len(merged_props)-67}) into {reg_path.relative_to(repo_root).as_posix()}.")

    for tr, (_, lrel, lsha) in logs.items():
        print(f"  archive {tr}: {lrel} (sha256={lsha})")

    val = subprocess.run(
        [sys.executable, "-B", str(formal_dir / "scripts" / "validate_registry.py")],
        capture_output=True,
        text=True,
        encoding="utf-8",
    )
    print(val.stdout.strip())
    if val.stderr:
        print(val.stderr.strip(), file=sys.stderr)
    return val.returncode


if __name__ == "__main__":
    sys.exit(main())
