#!/usr/bin/env python3
"""Compile Lean 4 formal-logic tracks, scan for forbidden tokens/axioms, and emit hashed verification evidence."""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
import pathlib
import re
import shutil
import string
import subprocess
import sys

ALLOWED_AXIOMS = {"propext", "Quot.sound", "Classical.choice"}
TRACK_CONFIG = {
    "track-a": {"lib": "TrackA", "phase": 1},
    "track-b": {"lib": "TrackB", "phase": 1},
    "track-c": {"lib": "TrackC", "phase": 1},
    "track-cd": {"lib": "Phase2CD", "phase": 2},
    "track-e": {"lib": "Phase2E", "phase": 2},
    "track-d-nature": {"lib": "Phase2Nature", "phase": 2},
}
DECL_RE = re.compile(
    r"^((?:(?:private|protected|noncomputable|unsafe|partial|meta|scoped|local|@[A-Za-z0-9_.\[\], ]+)\s+)*)"
    r"(?:theorem|lemma|def|abbrev|structure|inductive|class|opaque|instance)\s+"
    r"([A-Za-z_][A-Za-z0-9_.']*)\b"
)
NS_PUSH_RE = re.compile(r"^\s*namespace\s+([A-Za-z_][A-Za-z0-9_.']*)\b")
SECTION_PUSH_RE = re.compile(r"^\s*section(?:\s+([A-Za-z_][A-Za-z0-9_.']*))?\b")
END_RE = re.compile(r"^\s*end(?:\s+([A-Za-z_][A-Za-z0-9_.']*))?\b")
AXIOM_OUTPUT_NONE_RE = re.compile(r"'([^']+)'\s+does not depend on any axioms")
AXIOM_OUTPUT_LIST_RE = re.compile(r"'([^']+)'\s+depends on axioms:\s*\[([^\]]*)\]")


def resolve_paths() -> tuple[pathlib.Path, pathlib.Path]:
    script_path = pathlib.Path(__file__).resolve()
    formal_dir = script_path.parents[1]
    repo_root = script_path.parents[4]
    return repo_root, formal_dir


def resolve_elan_env() -> dict[str, str]:
    env = os.environ.copy()
    elan_bin = pathlib.Path.home() / ".elan" / "bin"
    if elan_bin.is_dir():
        cur_path = env.get("PATH", "")
        if str(elan_bin) not in cur_path:
            env["PATH"] = f"{elan_bin}{os.pathsep}{cur_path}"
    return env


def strip_lean_comments_and_strings(text: str) -> str:
    """Remove Lean line comments (--), nested block comments (/- ... -/), and string literals."""
    out: list[str] = []
    i = 0
    n = len(text)
    block_depth = 0
    in_string = False
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if block_depth > 0:
            if ch == "/" and nxt == "-":
                block_depth += 1
                i += 2
            elif ch == "-" and nxt == "/":
                block_depth -= 1
                i += 2
            else:
                if ch == "\n":
                    out.append("\n")
                i += 1
            continue
        if in_string:
            if ch == "\\" and i + 1 < n:
                i += 2
            elif ch == '"':
                in_string = False
                out.append(" ")
                i += 1
            else:
                if ch == "\n":
                    out.append("\n")
                i += 1
            continue
        if ch == "/" and nxt == "-":
            block_depth = 1
            i += 2
            continue
        if ch == "-" and nxt == "-":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == '"':
            in_string = True
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def scan_forbidden_source_tokens(lean_dir: pathlib.Path) -> list[str]:
    findings: list[str] = []
    for path in sorted(lean_dir.rglob("*.lean")):
        if ".lake" in path.parts:
            continue
        raw = path.read_text(encoding="utf-8")
        cleaned = strip_lean_comments_and_strings(raw)
        for lineno, line in enumerate(cleaned.splitlines(), 1):
            if re.search(r"\bsorry\b", line):
                findings.append(f"{path.relative_to(lean_dir).as_posix()}:{lineno}: forbidden token 'sorry'")
            if re.search(r"\bsorryAx\b", line):
                findings.append(f"{path.relative_to(lean_dir).as_posix()}:{lineno}: forbidden token 'sorryAx'")
            if re.search(r"\badmit\b", line):
                findings.append(f"{path.relative_to(lean_dir).as_posix()}:{lineno}: forbidden token 'admit'")
            if re.search(r"\bnative_decide\b", line):
                findings.append(f"{path.relative_to(lean_dir).as_posix()}:{lineno}: forbidden token 'native_decide'")
            if re.match(r"^\s*(?:private\s+|protected\s+|local\s+)?axiom\b", line):
                findings.append(f"{path.relative_to(lean_dir).as_posix()}:{lineno}: forbidden global 'axiom' declaration")
    return findings


def discover_declarations(lean_dir: pathlib.Path) -> list[str]:
    decls: list[str] = []
    for path in sorted(lean_dir.rglob("*.lean")):
        if ".lake" in path.parts:
            continue
        cleaned = strip_lean_comments_and_strings(path.read_text(encoding="utf-8"))
        # Stack of (kind, segment_count_or_0)
        scope_stack: list[tuple[str, list[str]]] = []
        for line in cleaned.splitlines():
            if line.startswith((" ", "\t")):
                continue
            m_ns = NS_PUSH_RE.match(line)
            if m_ns:
                parts = m_ns.group(1).split(".")
                scope_stack.append(("namespace", parts))
                continue
            m_sec = SECTION_PUSH_RE.match(line)
            if m_sec:
                scope_stack.append(("section", []))
                continue
            m_end = END_RE.match(line)
            if m_end and scope_stack:
                scope_stack.pop()
                continue
            m_decl = DECL_RE.match(line)
            if m_decl:
                modifiers = m_decl.group(1) or ""
                if re.search(r"\bprivate\b", modifiers):
                    continue
                prefix: list[str] = []
                for kind, parts in scope_stack:
                    if kind == "namespace":
                        prefix.extend(parts)
                name = m_decl.group(2)
                full_name = ".".join(prefix + [name]) if prefix else name
                if full_name not in decls:
                    decls.append(full_name)
    return decls


def compute_source_fingerprint(lean_dir: pathlib.Path) -> tuple[str, list[dict[str, object]]]:
    files: list[pathlib.Path] = []
    for fixed in ("lean-toolchain", "lakefile.toml", "lake-manifest.json"):
        cand = lean_dir / fixed
        if cand.is_file():
            files.append(cand)
    for lf in sorted(lean_dir.rglob("*.lean")):
        if ".lake" not in lf.parts:
            files.append(lf)

    items: list[dict[str, object]] = []
    hasher = hashlib.sha256()
    for f in sorted(set(files), key=lambda p: p.relative_to(lean_dir).as_posix()):
        rel = f.relative_to(lean_dir).as_posix()
        data = f.read_bytes()
        fsha = hashlib.sha256(data).hexdigest()
        items.append({"path": rel, "bytes": len(data), "sha256": fsha})
        hasher.update(rel.encode("utf-8"))
        hasher.update(b"\x00")
        hasher.update(fsha.encode("ascii"))
        hasher.update(b"\n")
    return hasher.hexdigest(), items


def pick_free_drive_letter() -> str:
    for letter in reversed(string.ascii_uppercase):
        if letter in ("A", "B", "C"):
            continue
        if not pathlib.Path(f"{letter}:\\").exists():
            return letter
    raise RuntimeError("No free Windows drive letter available for subst fallback")


def resolve_exe(name: str, env: dict[str, str]) -> str:
    resolved = shutil.which(name, path=env.get("PATH"))
    if resolved:
        return resolved
    cand = pathlib.Path.home() / ".elan" / "bin" / (f"{name}.exe" if os.name == "nt" else name)
    if cand.is_file():
        return str(cand)
    return name


def run_cmd(cmd: list[str], cwd: pathlib.Path, env: dict[str, str]) -> subprocess.CompletedProcess[str]:
    exe = resolve_exe(cmd[0], env)
    return subprocess.run([exe, *cmd[1:]], cwd=str(cwd), env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")


def parse_axioms_output(text: str) -> dict[str, list[str]]:
    found: dict[str, list[str]] = {}
    for line in text.splitlines():
        m_none = AXIOM_OUTPUT_NONE_RE.search(line)
        if m_none:
            found[m_none.group(1)] = []
            continue
        m_list = AXIOM_OUTPUT_LIST_RE.search(line)
        if m_list:
            decl = m_list.group(1)
            raw_list = m_list.group(2).strip()
            axioms = [a.strip() for a in raw_list.split(",") if a.strip()] if raw_list else []
            found[decl] = axioms
    return found


def verify_track(
    track: str,
    repo_root: pathlib.Path,
    formal_dir: pathlib.Path,
    clean: bool,
    decls_override: list[str] | None,
    use_subst: bool,
) -> tuple[bool, dict]:
    cfg = TRACK_CONFIG[track]
    lib_name = cfg["lib"]
    track_dir = formal_dir / "tracks" / track
    lean_dir = track_dir / "lean"
    env = resolve_elan_env()
    ts = datetime.datetime.now(datetime.timezone(datetime.timedelta(hours=9))).isoformat(timespec="seconds")
    ts_slug = ts.replace(":", "").replace("+", "_")

    build_root = repo_root / "build" / "formal-logic"
    logs_dir = build_root / "verify-logs"
    logs_dir.mkdir(parents=True, exist_ok=True)

    drive_letter: str | None = None
    work_lean_dir = lean_dir
    work_build_root = build_root
    try:
        if use_subst:
            drive_letter = pick_free_drive_letter()
            subprocess.run(["subst", f"{drive_letter}:", str(repo_root)], check=True, capture_output=True)
            rel_lean = lean_dir.relative_to(repo_root)
            work_lean_dir = pathlib.Path(f"{drive_letter}:\\") / rel_lean
            work_build_root = pathlib.Path(f"{drive_letter}:\\build\\formal-logic")

        if clean:
            lake_build_dir = work_lean_dir / ".lake" / "build"
            if lake_build_dir.exists():
                shutil.rmtree(lake_build_dir)

        lean_ver = run_cmd(["lean", "--version"], work_lean_dir, env)
        lake_ver = run_cmd(["lake", "--version"], work_lean_dir, env)
        static_errors = scan_forbidden_source_tokens(work_lean_dir)

        build_res = run_cmd(["lake", "build"], work_lean_dir, env)
        build_ok = build_res.returncode == 0 and not static_errors

        discovered_decls = discover_declarations(work_lean_dir)
        unlisted_source_declarations: list[str] = []
        extra_manifest_declarations: list[str] = []
        if decls_override is not None:
            target_decls = decls_override
        elif (track_dir / "declarations.json").is_file():
            loaded = json.loads((track_dir / "declarations.json").read_text(encoding="utf-8"))
            target_decls = loaded["declarations"] if isinstance(loaded, dict) else loaded
            unlisted_source_declarations = sorted(set(discovered_decls) - set(target_decls))
            extra_manifest_declarations = sorted(set(target_decls) - set(discovered_decls))
        else:
            target_decls = discovered_decls

        audit_file = work_build_root / f"audit_{track}.lean"
        audit_lines = [f"import {lib_name}", ""]
        for d in target_decls:
            audit_lines.append(f"#check @{d}")
            audit_lines.append(f"#print {d}")
            audit_lines.append(f"#print axioms {d}")
        audit_file.write_text("\n".join(audit_lines) + "\n", encoding="utf-8", newline="\n")

        audit_res = run_cmd(["lake", "env", "lean", str(audit_file)], work_lean_dir, env) if target_decls else None
        parsed_axioms: dict[str, list[str]] = {}
        missing_decls: list[str] = []
        forbidden_by_decl: dict[str, list[str]] = {}
        uses_classical_by_decl: dict[str, bool] = {}

        if audit_res is not None:
            combined_audit = f"{audit_res.stdout}\n{audit_res.stderr}"
            parsed_axioms = parse_axioms_output(combined_audit)
            for d in target_decls:
                if d not in parsed_axioms:
                    missing_decls.append(d)
                else:
                    axs = parsed_axioms[d]
                    bad = [a for a in axs if a not in ALLOWED_AXIOMS]
                    if bad:
                        forbidden_by_decl[d] = bad
                    uses_classical_by_decl[d] = "Classical.choice" in axs

        manifest_ok = not unlisted_source_declarations and not extra_manifest_declarations
        audit_ok = (
            (audit_res is None or audit_res.returncode == 0)
            and not missing_decls
            and not forbidden_by_decl
            and manifest_ok
        )
        overall_ok = build_ok and audit_ok
        src_fp, src_files = compute_source_fingerprint(lean_dir)

        record = {
            "track": track,
            "lib": lib_name,
            "verified_at": ts,
            "cwd": str(work_lean_dir),
            "used_subst": use_subst,
            "clean_build": clean,
            "toolchain": {
                "lean_version": lean_ver.stdout.strip(),
                "lake_version": lake_ver.stdout.strip(),
            },
            "command_build": "lake build",
            "command_audit": f"lake env lean {audit_file.as_posix()}" if target_decls else None,
            "exit_code": 0 if overall_ok else 1,
            "build_exit_code": build_res.returncode,
            "build_stdout": build_res.stdout,
            "build_stderr": build_res.stderr,
            "audit_exit_code": audit_res.returncode if audit_res else 0,
            "audit_stdout": audit_res.stdout if audit_res else "",
            "audit_stderr": audit_res.stderr if audit_res else "",
            "static_errors": static_errors,
            "target_declarations": target_decls,
            "discovered_declarations": discovered_decls,
            "unlisted_source_declarations": unlisted_source_declarations,
            "extra_manifest_declarations": extra_manifest_declarations,
            "axioms_by_declaration": parsed_axioms,
            "uses_classical_by_declaration": uses_classical_by_decl,
            "missing_declarations": missing_decls,
            "forbidden_axioms_by_declaration": forbidden_by_decl,
            "source_fingerprint": src_fp,
            "source_files": src_files,
        }
    finally:
        if drive_letter is not None:
            subprocess.run(["subst", f"{drive_letter}:", "/D"], capture_output=True)

    log_json = json.dumps(record, ensure_ascii=False, indent=2) + "\n"
    ts_log = logs_dir / f"{track}-{ts_slug}.json"
    latest_log = logs_dir / f"latest-{track}.json"
    ts_log.write_text(log_json, encoding="utf-8", newline="\n")
    latest_log.write_text(log_json, encoding="utf-8", newline="\n")
    latest_sha = hashlib.sha256(latest_log.read_bytes()).hexdigest()

    status_tag = "PASS" if record["exit_code"] == 0 else "FAIL"
    print(
        f"[{status_tag}] {track}: build={record['build_exit_code']}, "
        f"audit={record['audit_exit_code']}, decls={len(record['target_declarations'])}, "
        f"static_errs={len(record['static_errors'])}, forbidden_ax={len(record['forbidden_axioms_by_declaration'])}, "
        f"log={latest_log.relative_to(repo_root).as_posix()} (sha256={latest_sha[:12]}...)"
    )
    if record["exit_code"] != 0:
        if record["static_errors"]:
            for e in record["static_errors"]:
                print(f"  STATIC_ERR: {e}", file=sys.stderr)
        if record["missing_declarations"]:
            print(f"  MISSING_DECLS: {record['missing_declarations']}", file=sys.stderr)
        if record["unlisted_source_declarations"]:
            print(f"  UNLISTED_SOURCE_DECLS: {record['unlisted_source_declarations']}", file=sys.stderr)
        if record["extra_manifest_declarations"]:
            print(f"  EXTRA_MANIFEST_DECLS: {record['extra_manifest_declarations']}", file=sys.stderr)
        if record["forbidden_axioms_by_declaration"]:
            print(f"  FORBIDDEN_AXIOMS: {record['forbidden_axioms_by_declaration']}", file=sys.stderr)
        if record["build_exit_code"] != 0:
            print(f"  BUILD_ERR:\n{record['build_stdout']}\n{record['build_stderr']}", file=sys.stderr)
        if record["audit_exit_code"] != 0:
            print(f"  AUDIT_ERR:\n{record['audit_stdout']}\n{record['audit_stderr']}", file=sys.stderr)

    return record["exit_code"] == 0, record


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify Lean 4 formal-logic tracks and audit axioms.")
    parser.add_argument(
        "--track",
        required=True,
        choices=["track-a", "track-b", "track-c", "track-cd", "track-e", "track-d-nature", "phase1", "phase2", "all"],
    )
    parser.add_argument("--clean", action="store_true")
    parser.add_argument("--decls-file", type=pathlib.Path, default=None)
    parser.add_argument("--use-subst", action="store_true")
    args = parser.parse_args()

    repo_root, formal_dir = resolve_paths()
    decls_override: list[str] | None = None
    if args.decls_file is not None:
        loaded = json.loads(args.decls_file.read_text(encoding="utf-8"))
        decls_override = loaded["declarations"] if isinstance(loaded, dict) else loaded

    if args.track == "phase1":
        tracks = [k for k, v in TRACK_CONFIG.items() if v["phase"] == 1]
    elif args.track == "phase2":
        tracks = [k for k, v in TRACK_CONFIG.items() if v["phase"] == 2]
    elif args.track == "all":
        tracks = list(TRACK_CONFIG.keys())
    else:
        tracks = [args.track]
    all_ok = True
    for t in tracks:
        ok, _ = verify_track(t, repo_root, formal_dir, args.clean, decls_override, args.use_subst)
        if not ok:
            all_ok = False
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
