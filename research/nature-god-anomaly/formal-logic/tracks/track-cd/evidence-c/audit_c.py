"""Build only the isolated CD copy and audit C's manually named public declarations."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import tomllib

EVIDENCE = Path(__file__).resolve().parent
TRACK = EVIDENCE.parent
FORMAL = TRACK.parents[1]
REPO = TRACK.parents[4]
SOURCE = TRACK / "lean"
ISOLATED = REPO / "build" / "tmp" / "cd-sol-c"
C_SOURCES = {"Phase2CD.lean", "Trace.lean", "Memory.lean", "Policy.lean", "Joint.lean"}
DECL = re.compile(
    r"^((?:(?:private|protected|noncomputable|partial|unsafe)\s+)*)"
    r"(?:def|theorem|lemma|structure|inductive|class|abbrev|instance|opaque)\s+([\w.']+)"
)
SHARED = runpy.run_path(str(FORMAL / "scripts" / "verify_lean.py"))
AUDIT = (
    ["lake", "clean"], ["lake", "build"],
    ["lake", "env", "lean", "-DwarningAsError=true", "AuditC.lean"],
)


def dump(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n",
                    encoding="utf-8", newline="\n")


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def c_declarations():
    names = []
    for file in sorted(SOURCE.rglob("*.lean")):
        if file.name not in C_SOURCES or ".lake" in file.parts:
            continue
        scopes = []
        source = SHARED["strip_lean_comments_and_strings"](file.read_text(encoding="utf-8"))
        for line in source.splitlines():
            if m := SHARED["NS_PUSH_RE"].match(line):
                scopes.append(m.group(1))
            elif SHARED["SECTION_PUSH_RE"].match(line):
                scopes.append(None)
            elif SHARED["END_RE"].match(line):
                scopes.pop()
            elif (m := DECL.match(line)) and "private" not in m.group(1).split():
                names.append(".".join([*[s for s in scopes if s], m.group(2)]))
    if sorted(names) != sorted(set(names)):
        raise ValueError("repeated source declaration")
    return sorted(names)


def build_clean(tag, audit_source):
    def command(args):
        exe = shutil.which(args[0], path=env["PATH"])
        if exe is None:
            raise RuntimeError(f"missing executable {args[0]}")
        result = subprocess.run([exe, *args[1:]], cwd=ISOLATED, env=env, encoding="utf-8",
                                capture_output=True, check=False)
        return {"command": args, "exit_code": result.returncode, "stdout": result.stdout,
                "stderr": result.stderr}

    env = dict(os.environ, PATH=str(Path.home() / ".elan" / "bin") + os.pathsep + os.environ["PATH"])
    commands = []
    temporary = ISOLATED / "AuditC.lean"
    with temporary.open("x", encoding="utf-8", newline="\n") as handle:
        handle.write(audit_source)
    try:
        for args in (["lean", "--version"], ["lake", "--version"], *AUDIT):
            result = command(args)
            commands.append(result)
            if result["exit_code"]:
                break
    finally:
        temporary.unlink()
    for result in commands:
        if result["command"] in AUDIT:
            label = {tuple(AUDIT[0]): "clean", tuple(AUDIT[1]): "build",
                     tuple(AUDIT[2]): "axioms"}[tuple(result["command"])]
            (EVIDENCE / f"{tag}-{label}.log").write_text(
                result["stdout"] + result["stderr"], encoding="utf-8", newline="\n")
    return commands


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write-manifest", action="store_true",
                        help="refresh only the C manifest, then exit")
    options = parser.parse_args()
    public = c_declarations()
    manifest = TRACK / "declarations-c.json"
    if options.write_manifest:
        dump(manifest, {"declarations": public})
        print(f"C declaration manifest: {len(public)} entries.")
        return 0
    listed = json.loads(manifest.read_bytes())["declarations"]
    if listed != public:
        raise ValueError(f"declaration coverage: missing={set(public) - set(listed)}, "
                         f"extra={set(listed) - set(public)}")
    refs = set()
    submission = TRACK / "propositions-submission-c.json"
    if submission.is_file():
        for item in json.loads(submission.read_bytes())["propositions"]:
            refs.update(re.findall(r"\bPhase2CD\.[\w.]+", item["formal_statement"]))
        unlisted = refs - set(listed)
        if unlisted:
            raise ValueError(f"submission references unlisted declarations: {sorted(unlisted)}")
    sources = SHARED["compute_source_fingerprint"](SOURCE)
    forbidden_source = SHARED["scan_forbidden_source_tokens"](SOURCE)
    if forbidden_source:
        raise ValueError(forbidden_source)
    config = tomllib.loads((SOURCE / "lakefile.toml").read_text(encoding="utf-8"))
    if not config["lean_lib"][0]["leanOptions"]["warningAsError"]:
        raise ValueError("missing warningAsError")
    ISOLATED.mkdir(parents=True, exist_ok=True)
    shutil.copytree(SOURCE, ISOLATED, dirs_exist_ok=True, ignore=shutil.ignore_patterns(".lake"))
    if sources != SHARED["compute_source_fingerprint"](ISOLATED):
        raise ValueError("isolated input fingerprint differs")
    audit_module = "import Phase2CD\nset_option warningAsError true\n" + "\n".join(
        f"#check {name}\n#print {name}\n#print axioms {name}" for name in public) + "\n"
    (EVIDENCE / "audit-module.txt").write_text(audit_module, encoding="utf-8", newline="\n")
    first = build_clean("first", audit_module)
    first_axioms = SHARED["parse_axioms_output"](first[-1]["stdout"])
    payload = {
        "track": "track-cd-c",
        "source_fingerprint": sources[0],
        "source_files": sources[1],
        "warning_as_error": True,
        "cwd": ISOLATED.relative_to(REPO).as_posix(),
        "python": sys.version,
        "verifier_sha256": sha(Path(__file__)),
        "manifest_sha256": sha(manifest),
        "forbidden_source_tokens": forbidden_source,
        "declared": public,
        "referenced": sorted(refs),
        "first": first,
        "axioms_by_declaration": first_axioms,
    }
    if any(row["exit_code"] for row in first):
        dump(EVIDENCE / "audit-failed.json", payload)
        raise ValueError("isolated build or audit failed; see audit-failed.json")
    missing = set(public) - set(first_axioms)
    unexpected = set(first_axioms) - set(public)
    forbidden = {k: sorted(set(v) - SHARED["ALLOWED_AXIOMS"])
                 for k, v in first_axioms.items() if set(v) - SHARED["ALLOWED_AXIOMS"]}
    if missing or unexpected or forbidden:
        raise ValueError(f"missing={missing}; unexpected={unexpected}; forbidden={forbidden}")
    second = build_clean("second", audit_module)
    second_axioms = SHARED["parse_axioms_output"](second[-1]["stdout"])
    if any(row["exit_code"] for row in second) or first_axioms != second_axioms:
        raise ValueError("clean rebuild did not reproduce the axiom map")
    if (SHARED["compute_source_fingerprint"](SOURCE) != sources or
            SHARED["compute_source_fingerprint"](ISOLATED) != sources):
        raise ValueError("source drift during audit")
    payload["second"] = second
    payload["forbidden_axioms"] = forbidden
    payload["missing_axiom_reports"] = sorted(missing)
    published = EVIDENCE / "lean-audit.json"
    dump(published, payload)
    summary = {key: payload[key] for key in ("track", "source_fingerprint", "cwd",
                                             "warning_as_error", "forbidden_source_tokens",
                                             "forbidden_axioms", "missing_axiom_reports")}
    summary.update({
        "clean_builds": 2,
        "exit_codes_by_run": [[r["exit_code"] for r in run] for run in (first, second)],
        "toolchain": first[0]["stdout"].strip(),
        "lake": first[1]["stdout"].strip(),
        "audit_log_sha256": sha(published),
        "declarations": len(public),
        "axiom_free": sum(not deps for deps in first_axioms.values()),
        "foundational_axioms": {k: deps for k, deps in first_axioms.items() if deps},
        "submission_references": len(refs),
    })
    dump(EVIDENCE / "audit-summary.json", summary)
    print(f"C audit passed: {len(public)} declarations, two isolated clean builds.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
