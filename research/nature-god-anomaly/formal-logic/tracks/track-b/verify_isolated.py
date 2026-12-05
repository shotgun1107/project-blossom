"""Run the common verifier without letting its build and logs cross the Track B boundary."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


TRACK = Path(__file__).resolve().parent
FORMAL = TRACK.parents[1]
VERIFIER = Path("research/nature-god-anomaly/formal-logic/scripts/verify_lean.py")
TRACK_RELATIVE = VERIFIER.parent.parent / "tracks" / "track-b"
EVIDENCE = TRACK / "verification"


def main() -> int:
    # A submission pins the original audit digest. Reproduction keeps that evidence intact.
    evidence = EVIDENCE / "recheck" if (TRACK / "propositions-submission.json").is_file() else EVIDENCE
    evidence.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".v-", dir=TRACK) as scratch:
        replica = Path(scratch).resolve()
        replica.relative_to(TRACK)
        staged_script = replica / VERIFIER
        staged_script.parent.mkdir(parents=True)
        shutil.copyfile(FORMAL / "scripts" / VERIFIER.name, staged_script)

        staged_track = replica / TRACK_RELATIVE
        staged_lean = staged_track / "lean"
        shutil.copytree(TRACK / "lean", staged_lean, ignore=shutil.ignore_patterns(".lake"))
        shutil.copyfile(TRACK / "declarations.json", staged_track / "declarations.json")
        runtime_temp = replica / "temp"
        runtime_temp.mkdir()
        env = os.environ | {
            "TMP": str(runtime_temp),
            "TEMP": str(runtime_temp),
            "TMPDIR": str(runtime_temp),
            "PYTHONDONTWRITEBYTECODE": "1",
            "PYTHONIOENCODING": "utf-8",
        }

        args = [VERIFIER.as_posix(), "--track", "track-b", "--clean"]
        result = subprocess.run([sys.executable, *args], cwd=replica, env=env,
                                capture_output=True, encoding="utf-8", check=False)
        (evidence / "verify.log").write_text(result.stdout + result.stderr, encoding="utf-8", newline="\n")
        print(result.stdout, end="")
        print(result.stderr, end="", file=sys.stderr)

        staged_build = replica / "build" / "formal-logic"
        latest = staged_build / "verify-logs" / "latest-track-b.json"
        if latest.is_file():
            shutil.copyfile(latest, evidence / "lean-audit.json")
            shutil.copyfile(staged_build / "audit_track-b.lean", evidence / "audit-input.lean")
            audit = json.loads(latest.read_text(encoding="utf-8"))
            for entry in audit["source_files"]:
                original = TRACK / "lean" / entry["path"]
                if hashlib.sha256(original.read_bytes()).hexdigest() != entry["sha256"]:
                    raise SystemExit(f"Staged input differs from submitted source: {original}")
        else:
            raise SystemExit("The common verifier produced no audit JSON.")

        invocation = {
            "command": "python " + " ".join(args),
            "cwd": str(replica),
            "exit_code": result.returncode,
            "verifier_sha256": hashlib.sha256(staged_script.read_bytes()).hexdigest(),
            "declarations_sha256": hashlib.sha256((staged_track / "declarations.json").read_bytes()).hexdigest(),
            "audit_sha256": hashlib.sha256(latest.read_bytes()).hexdigest(),
            "stdout_sha256": hashlib.sha256(result.stdout.encode()).hexdigest(),
            "stderr_sha256": hashlib.sha256(result.stderr.encode()).hexdigest(),
        }
        (evidence / "invocation.json").write_text(
            json.dumps(invocation, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n"
        )
        if evidence != EVIDENCE:
            print(f"Recheck evidence: {evidence.relative_to(TRACK)}")
        return result.returncode


if __name__ == "__main__":
    sys.exit(main())
