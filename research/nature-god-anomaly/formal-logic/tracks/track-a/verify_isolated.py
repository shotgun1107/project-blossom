"""Run the unchanged shared verifier with all generated files inside Track A."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

TRACK = Path(__file__).resolve().parent
FORMAL = TRACK.parents[1]
SCRIPT = Path("research/nature-god-anomaly/formal-logic/scripts/verify_lean.py")
PACKAGE = SCRIPT.parents[1] / "tracks" / "track-a"
ARGS = ["--track", "track-a", "--clean"]
EVIDENCE = TRACK / "evidence"


def write(path: Path, value: str) -> None:
    path.write_text(value, encoding="utf-8", newline="\n")


def main() -> int:
    EVIDENCE.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=EVIDENCE, prefix="run-") as temporary:
        mirror = Path(temporary).resolve()
        if not mirror.is_relative_to(EVIDENCE.resolve()):
            raise RuntimeError("Verification directory escaped Track A")
        (mirror / SCRIPT.parent).mkdir(parents=True)
        (mirror / PACKAGE).mkdir(parents=True)
        shutil.copyfile(FORMAL / "scripts" / SCRIPT.name, mirror / SCRIPT)
        shutil.copyfile(TRACK / "declarations.json", mirror / PACKAGE / "declarations.json")
        shutil.copytree(
            TRACK / "lean", mirror / PACKAGE / "lean",
            ignore=shutil.ignore_patterns(".lake", "build"),
        )
        for key in ("TMP", "TEMP", "TMPDIR"):
            os.environ[key] = str(mirror)
        command = ["python", SCRIPT.as_posix(), *ARGS]
        result = subprocess.run(command, cwd=mirror, check=False, capture_output=True,
                                text=True, encoding="utf-8", errors="replace")
        evidence = mirror / "build/formal-logic"
        log = evidence / "verify-logs/latest-track-a.json"
        if log.is_file():
            record = json.loads(log.read_text(encoding="utf-8"))
            for source in record["source_files"]:
                data = (TRACK / "lean" / source["path"]).read_bytes()
                if hashlib.sha256(data).hexdigest() != source["sha256"]:
                    raise RuntimeError(f"Source fingerprint mismatch: {source['path']}")
            shutil.copyfile(log, EVIDENCE / "lean-verification.json")
        audit = evidence / "audit_track-a.lean"
        if audit.is_file():
            shutil.copyfile(audit, EVIDENCE / audit.name)
        write(EVIDENCE / "verification.log", result.stdout + result.stderr)
        provenance = {
            "command": command,
            "cwd": str(mirror),
            "source_package": str(TRACK / "lean"),
            "verifier_sha256": hashlib.sha256((mirror / SCRIPT).read_bytes()).hexdigest(),
            "source_files_rechecked": log.is_file(),
            "verification_json_sha256": hashlib.sha256(log.read_bytes()).hexdigest() if log.is_file() else None,
            "exit_code": result.returncode,
        }
        write(EVIDENCE / "verification-run.json", json.dumps(provenance, ensure_ascii=False, indent=2) + "\n")
        print(result.stdout, end="")
        print(result.stderr, file=sys.stderr, end="")
        return result.returncode


if __name__ == "__main__":
    sys.exit(main())
