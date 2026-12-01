"""Adapt the existing game runner to the quality report and artifact contract."""
import json
import os
from pathlib import Path
import platform
import sys
import tempfile
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import check_game


def main():
    # Pi and CI capture these streams as UTF-8, including on Western Windows runners.
    for stream in (sys.stdout, sys.stderr):
        if not stream.isatty():
            stream.reconfigure(encoding="utf-8")
    out = Path(os.environ["QUALITY_RUN_DIR"])
    os.environ.setdefault("BLOSSOM_TOOLCHAIN_DIR", str(Path(os.environ["QUALITY_PROJECT_ROOT"]) / "build/toolchain"))
    tmp = check_game.BUILD / "tmp"
    tmp.mkdir(parents=True, exist_ok=True)
    system = platform.system()
    logic_only = (system == "Linux" and not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY"))) or os.environ.get("BLOSSOM_LOGIC_ONLY") == "1"
    state, detail = "pass", ""
    try:
        with tempfile.TemporaryDirectory(dir=tmp) as work:
            check_game.check(Path(work), out, system, logic_only=logic_only)
        if logic_only:
            state, detail = "error", "Logic passed; renderer unavailable. Run the full check on the Windows runner or in a display session."
    except check_game.GameValidationError as exc:
        state, detail = "fail", str(exc).splitlines()[0]
    except Exception as exc:
        state, detail = "error", str(exc).splitlines()[0]
    junit = out / "results.xml"
    cases = ET.parse(junit).findall(".//testcase") if junit.is_file() else []
    executed = [c for c in cases if c.find("skipped") is None]
    findings = []
    for case in executed:
        errors = case.findall("failure") + case.findall("error")
        if errors:
            state = "fail"
            ident = case.get("classname", "") + "." + case.get("name", "")
            findings.append(dict(rule="gdunit", fingerprint=ident, reason=ident + ": " + errors[0].get("message","Test failed")[:350],
                                 fix="Run the failing scene test and compare the recorded behavior."))
    if state != "pass" and not findings:
        findings.append(dict(rule="game-smoke", fingerprint=detail, reason=detail, fix="Read check.log, then rerun the game check."))
    report = dict(version=1, status=state, tests_run=len(executed), violations=findings)
    (out / "report.json").write_text(json.dumps(report, ensure_ascii=False), encoding="utf-8")
    return {"pass": 0, "fail": 1, "error": 2}[state]


if __name__ == "__main__":
    sys.exit(main())
