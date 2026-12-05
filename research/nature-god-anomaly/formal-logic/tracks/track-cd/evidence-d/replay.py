#!/usr/bin/env python3
"""Clean-build researcher-owned inputs in isolated copies and bind local evidence."""

import argparse
import hashlib
import json
import re
import shutil
import sys
import tomllib
from pathlib import Path

FORMAL = Path(__file__).resolve().parents[3]
ROOT = FORMAL.parents[2]
sys.path.insert(0, str(FORMAL / "scripts"))
from verify_lean import (  # noqa: E402
    compute_source_fingerprint, parse_axioms_output, resolve_elan_env, run_cmd,
    scan_forbidden_source_tokens, strip_lean_comments_and_strings,
)

TRACKS = {
    "track-cd": ("Phase2CD", "cd-sol-d", ("Speech", "Intervention"), "evidence-d", "-d"),
    "track-d-nature": ("Phase2Nature", "d-nature", ("Convention", "Invariance"), "evidence", ""),
}
DECLARATION = re.compile(
    r"^(?P<private>private +)?(?:protected +)?(?:noncomputable +)?"
    r"(?:abbrev|def|theorem|lemma|structure|inductive|class|instance|opaque) +"
    r"([A-Za-z_][\w'.]*)\b", re.M,
)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def json_bytes(item):
    return (json.dumps(item, indent=2, ensure_ascii=False) + "\n").encode("utf-8")


def put(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("xb") as f:
        f.write(data)


def snapshot(path, data):
    try:
        put(path, data)
    except FileExistsError:
        if path.read_bytes() != data:
            raise RuntimeError(f"Evidence address collision: {path}")


def replay(track, recheck=False):
    library, folder, modules, evidence, suffix = TRACKS[track]
    source = FORMAL / "tracks" / track
    lean = source / "lean"
    isolated = ROOT / "build" / "tmp" / folder
    if isolated.resolve() != isolated:
        raise RuntimeError(f"Unexpected isolation path: {isolated.resolve()}")
    config = tomllib.loads((lean / "lakefile.toml").read_text(encoding="utf-8"))
    assert any(lib["name"] == library and lib["leanOptions"]["warningAsError"] is True
               for lib in config["lean_lib"])
    listed = json.loads((source / f"declarations{suffix}.json").read_text(encoding="utf-8"))["declarations"]
    discovered = []
    source_paths = [lean / f"{library}/{module}.lean" for module in modules]
    for path in source_paths:
        original = path.read_bytes()
        assert not original.startswith(b"\xef\xbb\xbf") and b"\r" not in original
        text = strip_lean_comments_and_strings(original.decode("utf-8"))
        assert re.findall(r"^namespace (.+)$", text, re.M) == [library]
        discovered.extend(f"{library}.{match[2]}" for match in DECLARATION.finditer(text)
                          if not match["private"])
    assert len(listed) == len(set(listed)) and set(discovered) == set(listed), (
        set(discovered) - set(listed), set(listed) - set(discovered))

    fingerprint, inputs = compute_source_fingerprint(lean)
    shutil.copytree(lean, isolated, ignore=shutil.ignore_patterns(".lake"), dirs_exist_ok=True)
    audit_text = "".join(f"import {library}.{module}\n" for module in modules)
    audit_text += "\n".join(
        f"#check {name}\n#print {name}\n#print axioms {name}" for name in listed) + "\n"
    audit_input = audit_text.encode("utf-8")
    # The draft and audit logs stay outside the Lean input tree's fingerprint.
    (isolated / "AuditD.lean").unlink(missing_ok=True)
    assert compute_source_fingerprint(isolated) == (fingerprint, inputs)
    blocked = scan_forbidden_source_tokens(isolated)
    assert not blocked, blocked
    audit_input_path = isolated / "AuditD.lean"
    audit_input_path.write_bytes(audit_input)

    env = resolve_elan_env()
    runs = {}

    def run(key, command, cwd=isolated):
        completed = run_cmd(command, cwd, env)
        runs[key] = {"command": command, "cwd": cwd.relative_to(ROOT).as_posix(),
                     "exit_code": completed.returncode, "stdout": completed.stdout, "stderr": completed.stderr}
        if completed.returncode:
            failed = isolated / f"{key}-failed.log"
            failed.write_text(completed.stdout + completed.stderr, encoding="utf-8", newline="\n")
            raise RuntimeError(f"{key} exit {completed.returncode}: {failed}")
        return completed.stdout

    lean_version = run("lean_version", ["lean", "--version"]).strip()
    lake_version = run("lake_version", ["lake", "--version"]).strip()
    run("clean", ["lake", "clean"])
    run("build", ["lake", "build"])
    printed = run("audit", ["lake", "env", "lean", "-DwarningAsError=true", "AuditD.lean"])
    audited = parse_axioms_output(printed)
    assert set(audited) == set(listed), (set(listed) - set(audited), set(audited) - set(listed))
    assert not any(audited.values()), {n: a for n, a in audited.items() if a}
    witness_name = "check_witnesses_d.py" if suffix else "check_witnesses.py"
    witnesses = json.loads(run("witness", [sys.executable, "-B", str(source / witness_name)], ROOT))
    audit_input_path.unlink()
    assert compute_source_fingerprint(isolated) == compute_source_fingerprint(lean) == (fingerprint, inputs)
    result = {
        "track": track, "source_fingerprint": fingerprint, "sources": inputs,
        "toolchain": f"{lean_version}; {lake_version}", "exit_code": 0,
        "command": f"python -B {Path(__file__).relative_to(ROOT).as_posix()}"
                   f"{' --recheck' if recheck else ''} {track}",
        "cwd": isolated.relative_to(ROOT).as_posix(), "declarations": audited,
        "declaration_discovery": "Owned source top-level public written names; excludes private, namespace commands, structure projections and generated names.",
        "forbidden_tokens": blocked, "audit_input_sha256": digest(audit_input),
        "witness_checker_sha256": digest((source / witness_name).read_bytes()),
        "witness_replay": witnesses, "runs": runs,
    }
    blob = json_bytes(result)
    evidence_path = source / evidence
    archive = evidence_path / f"{track}-{fingerprint[:12]}-{digest(blob)}.json"
    snapshot(archive, blob)
    snapshot(evidence_path / f"audit-input-{digest(audit_input)[:12]}.lean", audit_input)
    index = {"log_path": archive.relative_to(ROOT).as_posix(), "log_sha256": digest(blob),
             "source_fingerprint": fingerprint, "declaration_count": len(listed)}
    index_path = evidence_path / "index.json"
    if recheck:
        original = json.loads(index_path.read_text(encoding="utf-8"))
        assert original["source_fingerprint"] == index["source_fingerprint"]
        original_log = json.loads((ROOT / original["log_path"]).read_text(encoding="utf-8"))
        for field in ("declarations", "forbidden_tokens", "witness_checker_sha256", "witness_replay"):
            assert original_log[field] == result[field], field
    else:
        index_path.write_bytes(json_bytes(index))
    print(json.dumps(index, ensure_ascii=False))


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Replay requires Python assertions.")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--recheck", action="store_true", help="Keep the submission's evidence index.")
    parser.add_argument("tracks", nargs="*")
    args = parser.parse_args()
    for name in args.tracks or TRACKS:
        replay(name, args.recheck)
