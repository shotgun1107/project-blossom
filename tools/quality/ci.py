"""Run the same product CLI as Pi and expose evidence to Actions."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys


def main():
    root = Path(__file__).resolve().parents[2]
    cli = root / "tools/quality/node_modules/@pi-quality/core/dist/cli.js"
    base = os.environ["QUALITY_BASE_SHA"]
    exists = subprocess.run(["git", "cat-file", "-e", base + ":quality.json"], capture_output=True).returncode == 0
    start = ["node", str(cli), "start", "--ref", base]
    if not exists:
        start.append("--adopt-policy")
    session = subprocess.check_output(start, text=True).strip()
    cmd = ["node", str(cli), "check", "finish", "--session", session]

    def verify():
        proc = subprocess.run(cmd, capture_output=True, encoding="utf-8")
        if not proc.stdout.strip():
            raise RuntimeError(proc.stderr)
        return json.loads(proc.stdout)

    verdict = verify()
    if verdict["status"] == "review" and exists and os.environ.get("QUALITY_PR"):
        args = ["node", str(cli), "approve", "--session", session, "--run",
                Path(verdict["directory"]).name, "--pr", os.environ["QUALITY_PR"]]
        if subprocess.run(args).returncode == 0:
            verdict = verify()
    dest = root / "build/quality-ci"
    shutil.copytree(verdict["directory"], dest / Path(verdict["directory"]).name)
    print(verdict["status"], verdict["reasons"])
    for result in verdict["outcomes"]:
        print(result["id"], result["status"], result["message"])
    return int(verdict["status"] != "pass")


if __name__ == "__main__":
    sys.exit(main())
