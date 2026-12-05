#!/usr/bin/env python3
"""Run the shared clean verifier with all generated files inside Track C."""

import hashlib
import json
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory


TRACK = Path(__file__).resolve().parent
VERIFIER = Path("research/nature-god-anomaly/formal-logic/scripts/verify_lean.py")
MIRROR_TRACK = VERIFIER.parent.parent / "tracks" / "track-c"
COMMAND = ["python", VERIFIER.as_posix(), "--track", "track-c", "--clean"]
DECL_HEADER = re.compile(
    r"^((?:(?:private|protected|noncomputable|partial|unsafe)\s+)*)"
    r"(?:def|theorem|lemma|structure|inductive|class|abbrev|instance|opaque)\s+([\w.']+)"
)
DECL_MENTION = re.compile(r"\bTrackC\.(?:[\w']+\.)*[\w']+")
CLASSICAL = {
    "TrackC.thmPolicyReachableClassical",
    "TrackC.thmPolicyClassicalWithDefault",
    "TrackC.thmPolicyClassical",
    "TrackC.thmPolicyClassicalExact",
}


def public_lean_declarations(lean_dir, strip_comments_and_strings):
    names = set()
    for file in sorted(lean_dir.rglob("*.lean")):
        if ".lake" in file.parts:
            continue
        scopes = []
        source = strip_comments_and_strings(file.read_text(encoding="utf-8"))
        for line in source.splitlines():
            if match := re.fullmatch(r"namespace ([\w.']+)\s*", line):
                scopes.append(match[1])
            elif re.fullmatch(r"section(?: [\w']+)?\s*", line):
                scopes.append(None)
            elif re.fullmatch(r"end(?: [\w.']+)?\s*", line) and scopes:
                scopes.pop()
            elif match := DECL_HEADER.match(line):
                if "private" not in match[1].split():
                    namespace = [scope for scope in scopes if scope is not None]
                    names.add(".".join([*namespace, match[2]]))
    return names


def declaration_coverage_errors(listed, public, referenced):
    return {
        "unlisted_public_declarations": sorted(public - set(listed)),
        "unexpected_manifest_entries": sorted(set(listed) - public),
        "unlisted_submission_references": sorted(referenced - set(listed)),
        "not_unique_and_sorted": listed != sorted(set(listed)),
    }


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
    evidence = TRACK / "evidence"
    evidence.mkdir(exist_ok=True)
    shared_verifier = TRACK.parents[4] / VERIFIER
    verifier_bytes = shared_verifier.read_bytes()
    strip = runpy.run_path(str(shared_verifier))["strip_lean_comments_and_strings"]
    public = public_lean_declarations(TRACK / "lean", strip)
    listed = json.loads((TRACK / "declarations.json").read_bytes())["declarations"]
    submission = json.loads((TRACK / "propositions-submission.json").read_bytes())
    referenced = set()
    for item in submission["propositions"]:
        referenced.update(DECL_MENTION.findall(item["formal_statement"]))
        if primary := (item["verification"] or {}).get("lean_decl"):
            referenced.add(primary)
    coverage = declaration_coverage_errors(listed, public, referenced)
    if any(coverage.values()):
        print(json.dumps(coverage, indent=2), file=sys.stderr)
        return 1
    with TemporaryDirectory(prefix="_v-", dir=TRACK) as temporary:
        root = Path(temporary).resolve()
        assert root.parent == TRACK
        script = root / VERIFIER
        script.parent.mkdir(parents=True)
        script.write_bytes(verifier_bytes)
        target = root / MIRROR_TRACK
        target.mkdir(parents=True)
        shutil.copytree(TRACK / "lean", target / "lean", ignore=shutil.ignore_patterns(".lake"))
        shutil.copyfile(TRACK / "declarations.json", target / "declarations.json")
        env = dict(os.environ, PYTHONUTF8="1", PYTHONDONTWRITEBYTECODE="1", TEMP=str(root), TMP=str(root))
        result = subprocess.run([sys.executable, *COMMAND[1:]], cwd=root, env=env, capture_output=True,
                                encoding="utf-8", errors="replace")
        transcript = result.stdout + result.stderr
        (evidence / "verify-lean.log").write_text(transcript, encoding="utf-8", newline="\n")
        print(transcript, end="")
        audit = root / "build/formal-logic/verify-logs/latest-track-c.json"
        if not audit.is_file():
            return result.returncode or 1
        shutil.copyfile(audit, evidence / "lean-verification.json")
        record = json.loads(audit.read_bytes())
        for source in record["source_files"]:
            assert hashlib.sha256((TRACK / "lean" / source["path"]).read_bytes()).hexdigest() == source["sha256"]
        whitelist = record["axioms_by_declaration"]
        unexpected = {name: deps for name, deps in whitelist.items() if deps and name not in CLASSICAL}
        summary = {
            "command": " ".join(COMMAND),
            "exit_code": result.returncode,
            "source_fingerprint": record["source_fingerprint"],
            "verifier_sha256": hashlib.sha256(verifier_bytes).hexdigest(),
            "declarations_sha256": hashlib.sha256((TRACK / "declarations.json").read_bytes()).hexdigest(),
            "audit_log_sha256": hashlib.sha256(audit.read_bytes()).hexdigest(),
            "declarations": len(whitelist),
            "public_source_declarations": len(public),
            "submission_declaration_references": len(referenced),
            "coverage_errors": coverage,
            "axiom_free": sum(not deps for deps in whitelist.values()),
            "foundational_axioms_by_declaration": {name: deps for name, deps in whitelist.items() if deps},
            "unexpected_outside_classical": unexpected,
        }
        (evidence / "verification-summary.json").write_text(
            json.dumps(summary, indent=2) + "\n", encoding="utf-8", newline="\n")
        if unexpected:
            print(json.dumps(unexpected, indent=2), file=sys.stderr)
        return result.returncode or int(bool(unexpected))


if __name__ == "__main__":
    sys.exit(main())
