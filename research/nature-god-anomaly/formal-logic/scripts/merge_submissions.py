#!/usr/bin/env python3
"""Merge Track A, B, and C submissions with canonical shared-root Lean verification logs into registry/propositions.json."""

from __future__ import annotations

import datetime
import hashlib
import json
import os
import pathlib
import re
import subprocess
import sys
import uuid

TRACK_A_NEW_META = {
    "THM-A-coarsen@1": {
        "kind": "THM",
        "title": "기원 사상 거칠게 하기(coarsening) 하에서의 공유 보존 및 서로소 역반사",
        "attribution": "Sol A (Phase 1 자율 제안)",
        "domain": "abstract_model",
        "statement_ko": "같은 사상 f로 두 기원 집합의 상을 취한 Coarsen f orig에 대해, 원래 기원을 공유하면 거칠게 한 기원도 공유하며(Share orig → Share (Coarsen f orig)), 거칠게 한 기원이 서로소이면 원래 기원도 서로소이다(Disj (Coarsen f orig) → Disj orig). 역방향은 여러 기원 표지가 합쳐질 때 성립하지 않는다.",
        "pi_restatement": "기원 표지 사상 f에 따른 기원 공유 보존 및 서로소 반사 정리.",
        "quantifier_and_sorts": "Universal over X, O, O', map f : O → O', relation orig : X → O → Prop",
        "model_class": "Multi-sorted relational structures under origin quotienting",
        "hidden_struct_fields": [],
        "alternative_semantics": ["Pedigree ancestor stepping vs marker mapping"],
        "uses": ["DEF-O-base@1"],
        "relations": {
            "refutes": [],
            "competes_with": [],
            "motivates": [{"target": "CE-A-resolution@1", "note": "해상도 변화에 따른 기원 공유 역전 대조"}],
            "supersedes": [],
            "interprets": [],
        },
    },
    "CE-A-resolution@1": {
        "kind": "CE",
        "title": "직접 부모 서로소 · 2단계 조상 공유 · 표지 병합 공유 해상도 반례",
        "attribution": "Sol A (Phase 1 자율 제안)",
        "domain": "abstract_model",
        "statement_ko": "같은 두 대상의 직접 부모 기원(2, 3)은 서로소이나 두 단계 조상(4)은 공유하며, 부모 표지를 단원자 타입으로 병합(Coarsen)할 때도 공유가 성립한다. 계보 거슬러 올라가기와 표지 사상은 서로 다른 해상도 변경임을 보인다.",
        "pi_restatement": "계보 단계 해상도 및 표지 병합 해상도에 따라 Disj와 Share 판정이 달라지는 유한 반례.",
        "quantifier_and_sorts": "Finite pedigree relation over Fin 5 markers",
        "model_class": "Finite pedigree relational models",
        "hidden_struct_fields": [],
        "alternative_semantics": [],
        "uses": ["DEF-O-base@1", "THM-A-coarsen@1"],
        "relations": {
            "refutes": [],
            "competes_with": [],
            "motivates": [],
            "supersedes": [],
            "interprets": [],
        },
    },
    "CE-A-picked-roots@1": {
        "kind": "CE",
        "title": "상호 다른 대표 표지 선택과 실제 기원 집합 일치 분리 반례",
        "attribution": "Sol A (Phase 1 자율 제안)",
        "domain": "abstract_model",
        "statement_ko": "복합 기원 집합 두 개에서 대상마다 서로 다른 기원 표지(pick 0 ≠ pick 1)를 뽑을 수 있어도 실제 기원 집합은 동일할 수 있다(EqOrig orig 0 1). 또한 공통 뿌리를 공유하는 충돌이 있어도 서로소 충돌은 없을 수 있음을 보인다.",
        "pi_restatement": "대표별 선택 함수의 비동일성이 기원 집합 불일치나 서로소성을 보장하지 않음을 보이는 반례.",
        "quantifier_and_sorts": "Existential finite composite-origin witness with selection function pick",
        "model_class": "Finite composite-origin relational models",
        "hidden_struct_fields": [],
        "alternative_semantics": [],
        "uses": ["DEF-O-base@1", "THM-A-cap@1"],
        "relations": {
            "refutes": [],
            "competes_with": [],
            "motivates": [],
            "supersedes": [],
            "interprets": [],
        },
    },
    "THM-A-min-tests@1": {
        "kind": "THM",
        "title": "유한 보정 표본에서의 최소 구분 시험 부분집합 완전 열거 및 전역 최소성",
        "attribution": "Sol A (Phase 1 자율 제안)",
        "domain": "abstract_model",
        "statement_ko": "유한 대표·시험과 판정 가능한 출력 등식·기원 집합 일치가 주어질 때, 가능한 모든 시험 비트마스크를 열거해 모든 이기원 쌍을 가르는 최소 크기의 시험 부분집합을 찾거나, 전체 시험으로도 실패할 때에 한해 None을 반환한다.",
        "pi_restatement": "정적 최소 히팅셋 시험 선택 알고리즘의 건전성, 전역 최소성, 완전성 정리.",
        "quantifier_and_sorts": "Finite calibrated representatives Fin n and finite test suite Fin m",
        "model_class": "Finite calibrated identification models",
        "hidden_struct_fields": [],
        "alternative_semantics": ["Cost-weighted test selection", "Adaptive decision trees"],
        "uses": ["DEF-O-base@1", "DEF-O-profile@1", "THM-A-sep@1"],
        "relations": {
            "refutes": [],
            "competes_with": [],
            "motivates": [],
            "supersedes": [],
            "interprets": [],
        },
    },
    "THM-A-majority-radius@1": {
        "kind": "THM",
        "title": "3비트 다수결 보정 코드의 복원 한계(반전 ≤1 복원 vs 반전 2 임의 복호기 불가능)",
        "attribution": "Sol A (Phase 1 자율 제안)",
        "domain": "abstract_model",
        "statement_ko": "코드워드 000과 111로 외부 보정된 단일 기원 모형에서 해밍 거리 1 이하의 판독 오류에서는 다수결이 항상 기원을 복원하지만, 오류 2개를 허용하면 110이 000(오류 2)과 111(오류 1) 양쪽에서 도달 가능하므로 어떤 복호 함수 decodeWord도 두 기원을 균일하게 분리할 수 없다.",
        "pi_restatement": "오류 반경 1 복원 가능성과 오류 반경 2 정보이론적 불가능성 정리.",
        "quantifier_and_sorts": "Universal over Fin 8 → Fin 2 decoders",
        "model_class": "Calibrated noisy reading models",
        "hidden_struct_fields": [],
        "alternative_semantics": [],
        "uses": ["DEF-O-base@1", "DEF-O-profile@1", "THM-A-sep@1"],
        "relations": {
            "refutes": [],
            "competes_with": [],
            "motivates": [],
            "supersedes": [],
            "interprets": [],
        },
    },
}

DECL_MENTION_RE = re.compile(r"\bTrack[ABC]\.[A-Za-z0-9_.']+\b")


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
        if norm.startswith(prefix):
            out.append(norm)
        elif norm.startswith("research/"):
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


def main() -> int:
    repo_root, formal_dir = resolve_paths()
    reg_path = formal_dir / "registry" / "propositions.json"
    reg = json.loads(reg_path.read_text(encoding="utf-8"))
    now_iso = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=9))).isoformat(timespec="seconds")

    logs = {t: archive_verify_log(repo_root, formal_dir, t) for t in ("track-a", "track-b", "track-c")}

    # Index baseline propositions preserving initial insertion order
    by_key: dict[str, dict] = {}
    ordered_keys: list[str] = []
    for p in reg["propositions"]:
        key = f"{p['id']}@{p['revision']}"
        by_key[key] = p
        ordered_keys.append(key)

    # 1. Merge Track A
    sub_a = json.loads((formal_dir / "tracks" / "track-a" / "propositions-submission.json").read_text(encoding="utf-8"))
    log_a, log_a_rel, log_a_sha = logs["track-a"]
    for item in sub_a["propositions"]:
        key = item["id"]
        pid, rev_str = key.split("@")
        rev = int(rev_str)
        lean_decl = item["lean_decl"]
        sup_decls = item.get("supporting_lean_decls", [])
        mentioned = [m.rstrip(".,;:") for m in DECL_MENTION_RE.findall(item.get("formal_statement", ""))]
        all_decls = list(dict.fromkeys([lean_decl, *sup_decls, *mentioned]))
        ver = make_verification_record(
            track="track-a",
            prop_key=key,
            log_data=log_a,
            log_rel=log_a_rel,
            log_sha=log_a_sha,
            lean_decl=lean_decl,
            all_decls=all_decls,
            argument_summary=item["argument_summary"],
            witness_files=item.get("witness_files", []),
            local_hypotheses=item.get("local_hypotheses", []),
            verified_by="Neon shared-root Lean audit (Sol A submission)",
            verdict_reason="공용 루트 clean 빌드 및 #print axioms 전수 감사 통과.",
        )

        if key in by_key:
            base = by_key[key]
            prev_status = base["formal_status"]
            base["owner"] = "Sol A"
            base["source_anchor"] = item["source_anchor"]
            base["formal_statement"] = item["formal_statement"]
            for opt_field in (
                "title",
                "statement_ko",
                "pi_restatement",
                "quantifier_and_sorts",
                "model_class",
                "hidden_struct_fields",
                "alternative_semantics",
                "uses",
                "relations",
            ):
                if opt_field in item:
                    base[opt_field] = item[opt_field]
            base["explicit_premises"] = item.get("local_hypotheses", base["explicit_premises"])
            if item.get("witness_files"):
                base["realization_witness"] = normalize_track_witness_paths("track-a", item["witness_files"])[0]
            base["verification"] = ver
            base["formal_status"] = item["formal_status"]
            base["review_status"] = "unreviewed"
            base["epistemic_class"] = item["epistemic_class"]
            base["non_triviality_tag"] = item["non_triviality_tag"]
            base["history"].append(
                {
                    "date": now_iso,
                    "actor": "Sol A + Neon",
                    "reason": "Track A Lean 형식화 및 공용 루트 커널·공리 감사 병합",
                    "prev_status": prev_status,
                    "new_status": item["formal_status"],
                    "affected_ids": [key],
                }
            )
        else:
            meta = TRACK_A_NEW_META[key]
            wfiles = normalize_track_witness_paths("track-a", item.get("witness_files", []))
            entry = {
                "id": pid,
                "revision": rev,
                "kind": meta["kind"],
                "title": item.get("title", meta["title"]),
                "source_anchor": f"research/nature-god-anomaly/formal-logic/tracks/track-a/report.md ({item['source_anchor']})",
                "attribution": meta["attribution"],
                "domain": meta["domain"],
                "owner": "Sol A",
                "statement_ko": item.get("statement_ko", meta["statement_ko"]),
                "pi_restatement": item.get("pi_restatement", meta["pi_restatement"]),
                "formal_statement": item["formal_statement"],
                "quantifier_and_sorts": item.get("quantifier_and_sorts", meta["quantifier_and_sorts"]),
                "model_class": item.get("model_class", meta["model_class"]),
                "explicit_premises": item.get("local_hypotheses", []),
                "hidden_struct_fields": item.get("hidden_struct_fields", meta["hidden_struct_fields"]),
                "realization_witness": wfiles[0] if wfiles else None,
                "alternative_semantics": item.get("alternative_semantics", meta["alternative_semantics"]),
                "uses": item.get("uses", meta["uses"]),
                "relations": item.get("relations", meta["relations"]),
                "history": [
                    {
                        "date": now_iso,
                        "actor": "Sol A + Neon",
                        "reason": "Sol A 자율 발굴 신규 명제 등록 및 공용 루트 커널·공리 감사 완료",
                        "prev_status": None,
                        "new_status": item["formal_status"],
                        "affected_ids": [key],
                    }
                ],
                "verification": ver,
                "formal_status": item["formal_status"],
                "review_status": "unreviewed",
                "epistemic_class": item["epistemic_class"],
                "non_triviality_tag": item["non_triviality_tag"],
            }
            by_key[key] = entry
            ordered_keys.append(key)

    # 2. Merge Track B and Track C (both already follow schema.json structure)
    for track_name in ("track-b", "track-c"):
        sub = json.loads((formal_dir / "tracks" / track_name / "propositions-submission.json").read_text(encoding="utf-8"))
        log_data, log_rel, log_sha = logs[track_name]
        for item in sub["propositions"]:
            key = f"{item['id']}@{item['revision']}"
            entry = json.loads(json.dumps(item))  # deep copy
            entry["review_status"] = "unreviewed"
            if entry.get("verification") is not None:
                v = entry["verification"]
                mentioned_decls = [m.rstrip(".,;:") for m in DECL_MENTION_RE.findall(entry.get("formal_statement", ""))]
                primary_decl = v.get("lean_decl")
                all_decls = list(dict.fromkeys(([primary_decl] if primary_decl else []) + mentioned_decls))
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
                    verified_by=f"Neon shared-root Lean audit ({v.get('verified_by', track_name)})",
                    verdict_reason="공용 루트 clean 빌드 및 #print axioms 전수 감사 재현 통과.",
                )
            if key in by_key:
                prev_status = by_key[key]["formal_status"]
                entry["history"].append(
                    {
                        "date": now_iso,
                        "actor": "Neon",
                        "reason": f"{track_name} 공용 루트 재검증 로그({log_sha[:12]})로 정규화 병합",
                        "prev_status": prev_status,
                        "new_status": entry["formal_status"],
                        "affected_ids": [key],
                    }
                )
                by_key[key] = entry
            else:
                entry["history"].append(
                    {
                        "date": now_iso,
                        "actor": "Neon",
                        "reason": f"{track_name} 신규/개정 판본 병합 및 공용 루트 재검증 로그({log_sha[:12]}) 바인딩",
                        "prev_status": entry["formal_status"],
                        "new_status": entry["formal_status"],
                        "affected_ids": [key],
                    }
                )
                by_key[key] = entry
                ordered_keys.append(key)

    # 3. Retire any historical @1 nodes superseded by newer revisions whose stale verification pointed outside immutable archives
    superseded_targets: set[str] = set()
    for entry in by_key.values():
        for link in entry.get("relations", {}).get("supersedes", []):
            superseded_targets.add(link["target"])
    for key in superseded_targets:
        if key in by_key:
            old_entry = by_key[key]
            ver = old_entry.get("verification")
            if ver is not None and (
                not ver.get("log_path", "").startswith("research/nature-god-anomaly/formal-logic/audit/verify-logs/")
                or pathlib.PurePosixPath(ver.get("log_path", "")).name.startswith("latest-")
            ):
                prev_status = old_entry["formal_status"]
                old_entry["verification"] = None
                old_entry["formal_status"] = "unverified"
                old_entry["review_status"] = "unreviewed"
                old_entry["history"].append(
                    {
                        "date": now_iso,
                        "actor": "Neon",
                        "reason": "후속 개정판(@2)에 의해 대체되어 구판의 가변 로그 검증 기록을 해제하고 이력만 보존",
                        "prev_status": prev_status,
                        "new_status": "unverified",
                        "affected_ids": [key],
                    }
                )

    merged = {
        "schema_version": reg["schema_version"],
        "updated_at": now_iso,
        "propositions": [by_key[k] for k in ordered_keys],
    }
    reg_path.write_text(json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"Merged {len(ordered_keys)} propositions into {reg_path.relative_to(repo_root).as_posix()}.")

    val = subprocess.run(
        [sys.executable, str(formal_dir / "scripts" / "validate_registry.py")],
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
