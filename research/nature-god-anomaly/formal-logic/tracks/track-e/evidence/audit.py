"""Build a clean copy, check the source inventory and bind the kernel transcript."""

from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from hashlib import sha256
from importlib.util import module_from_spec, spec_from_file_location
import json
import os
from pathlib import Path
import re
import shutil
import sys
from tempfile import TemporaryDirectory
import tomllib


TRACK = Path(__file__).resolve().parents[1]
ROOT = TRACK.parents[4]
BUILD = ROOT / "build/tmp/e-sol"
LEAN = TRACK / "lean"
EVIDENCE = TRACK / "evidence"
SHARED = TRACK.parents[1] / "scripts/verify_lean.py"
COMMAND = f"python -B {Path(__file__).relative_to(ROOT).as_posix()}"

spec = spec_from_file_location("formal_lean_checks", SHARED)
shared = module_from_spec(spec)
spec.loader.exec_module(shared)


def require(condition, why):
    if not condition:
        raise ValueError(why)


def encode(record):
    return (json.dumps(record, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def source_inventory():
    names = []
    imports = {}
    violations = shared.scan_forbidden_source_tokens(LEAN)
    kinds = r"abbrev|def|theorem|lemma|structure|inductive|class|instance|opaque"
    head = re.compile(rf"^(?P<modifiers>(?:(?:private|protected|noncomputable) )*)"
                      rf"(?:{kinds}) (?P<name>[A-Za-z_][A-Za-z0-9_'.]*)\b")
    for path in sorted(LEAN.rglob("*.lean")):
        relpath = path.relative_to(LEAN)
        if ".lake" in relpath.parts:
            continue
        raw = path.read_bytes()
        require(not raw.startswith(b"\xef\xbb\xbf") and b"\r" not in raw, f"UTF-8 LF: {relpath}")
        clean = shared.strip_lean_comments_and_strings(raw.decode("utf-8"))
        imports[relpath.as_posix()] = re.findall(r"^import\s+(\S+)", clean, re.MULTILINE)
        namespaces = []
        for line in clean.splitlines():
            if not line or line[0].isspace():
                continue
            if line.startswith("namespace "):
                namespaces.append(line.split()[1])
            elif line.startswith("end "):
                require(namespaces and namespaces.pop() == line.split()[1], f"namespace: {relpath}")
            else:
                match = head.match(line)
                if match and "private" not in match["modifiers"].split():
                    names.append(".".join([*namespaces, match["name"]]))
                elif not (match or line.startswith(("variable ", "import "))):
                    violations.append(f"{relpath.as_posix()}: unmatched top-level syntax {line}")
        require(not namespaces, f"open namespace: {relpath}")
    require(len(names) == len(set(names)), "duplicate explicit declarations")
    require(all(name.startswith("Phase2E.") for name in names), "declaration namespace")
    require(all(imp.startswith("Phase2E.") for deps in imports.values() for imp in deps),
            "only own modules plus implicit Lean Core")
    return names, imports, violations


def publish(payload, destination, staged):
    fragment = sha256(payload).hexdigest()
    require(fragment in destination.name, "content address does not match bytes")
    staged.write_bytes(payload)
    try:
        os.link(staged, destination)
    except FileExistsError:
        require(destination.read_bytes() == payload, "occupied content address differs")
    finally:
        staged.unlink(missing_ok=True)


def attack_log_publishing(temp):
    sample = b"same time, different payload A\n"
    other = b"same time, different payload B\n"
    first = temp / f"test-{sha256(sample).hexdigest()}.json"
    second = temp / f"test-{sha256(other).hexdigest()}.json"
    with ThreadPoolExecutor(max_workers=3) as pool:
        trials = [pool.submit(publish, value, target, temp / f"stage-{i}")
                  for i, (value, target) in enumerate(((sample, first), (sample, first), (other, second)))]
        for trial in trials:
            trial.result()
    require(first.read_bytes() == sample and second.read_bytes() == other, "concurrent publication")
    occupied = temp / "occupied" / first.name
    occupied.parent.mkdir()
    occupied.write_bytes(other)
    try:
        publish(sample, occupied, temp / "stage-collision")
    except ValueError:
        require(occupied.read_bytes() == other, "preserve occupied content address")
    else:
        raise ValueError("occupied address must fail")
    return {"concurrent_same_payload": True, "same_time_different_payload": True,
            "occupied_hash_mismatch_preserved": True}


def main():
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    BUILD.mkdir(parents=True, exist_ok=True)
    names, imports, static_errors = source_inventory()
    registered = json.loads((TRACK / "declarations.json").read_bytes())["declarations"]
    missing = sorted(set(names) - set(registered))
    extraneous = sorted(set(registered) - set(names))
    require(not missing and not extraneous and len(registered) == len(names),
            f"inventory mismatch: missing {missing}, extraneous {extraneous}")
    lakefile = tomllib.loads((LEAN / "lakefile.toml").read_text(encoding="utf-8"))
    require(lakefile["lean_lib"][0]["leanOptions"]["warningAsError"] is True, "warningAsError")
    require(not json.loads((LEAN / "lake-manifest.json").read_bytes())["packages"],
            "empty external package lock")

    original_fp, source_files = shared.compute_source_fingerprint(LEAN)
    with TemporaryDirectory(prefix="clean-", dir=BUILD) as scratch:
        temp = Path(scratch)
        work = temp / "lean"
        shutil.copytree(LEAN, work, ignore=shutil.ignore_patterns(".lake"))
        copy_fp, copy_files = shared.compute_source_fingerprint(work)
        require(original_fp == copy_fp and source_files == copy_files, "copy changed input")
        require(all((work / item["path"]).read_bytes() == (LEAN / item["path"]).read_bytes()
                    for item in source_files), "source/copy byte mismatch")
        require(not (work / ".lake").exists(), "copy must be clean")
        env = shared.resolve_elan_env()
        commands = {}

        def run(label, argv):
            completed = shared.run_cmd(argv, work, env)
            commands[label] = {"argv": argv, "exit_code": completed.returncode,
                               "stdout": completed.stdout, "stderr": completed.stderr}
            return completed

        lean = run("lean_version", ["lean", "--version"])
        lake = run("lake_version", ["lake", "--version"])
        build = run("clean_build", ["lake", "build"])
        audit_input = "import Phase2E\nset_option warningAsError true\n" + "".join(
            f"\n#check @{name}\n#print {name}\n#print axioms {name}\n" for name in registered)
        module = temp / "Audit.lean"
        module.write_bytes(audit_input.encode("utf-8"))
        audited = run("declaration_audit", ["lake", "env", "lean", str(module)])
        parsed = shared.parse_axioms_output(audited.stdout + "\n" + audited.stderr)
        missing_rows = sorted(set(registered) - set(parsed))
        extra_rows = sorted(set(parsed) - set(registered))
        forbidden = {name: sorted(set(axioms) - shared.ALLOWED_AXIOMS)
                     for name, axioms in parsed.items() if set(axioms) - shared.ALLOWED_AXIOMS}
        # This library makes no use of even the allowed Core axioms.
        nonempty_axioms = {name: axioms for name, axioms in parsed.items() if axioms}
        ok = not (any(cmd["exit_code"] for cmd in commands.values()) or static_errors or
                  missing_rows or extra_rows or forbidden or nonempty_axioms)
        final_fp, _ = shared.compute_source_fingerprint(LEAN)
        built_fp, _ = shared.compute_source_fingerprint(work)
        require(final_fp == built_fp == original_fp, "source fingerprint changed during audit")
        record = {
            "track": "track-e", "library": "Phase2E", "verified_by": "Phase 2 Sol E",
            "verified_at": datetime.now().astimezone().isoformat(timespec="seconds"),
            "command": COMMAND, "cwd": str(work), "clean_build": True,
            "warning_as_error": True, "source_fingerprint": original_fp,
            "copy_source_fingerprint": copy_fp, "source_files": source_files,
            "lean_imports": imports, "implicit_import": "Init (Lean Core)",
            "toolchain": f"{lean.stdout.strip()}; {lake.stdout.strip()}",
            "scanner_sha256": sha256(SHARED.read_bytes()).hexdigest(),
            "audit_script_sha256": sha256(Path(__file__).read_bytes()).hexdigest(),
            "inventory_sha256": sha256((TRACK / "declarations.json").read_bytes()).hexdigest(),
            "commands": commands, "audit_input": audit_input,
            "target_declarations": registered, "axioms_by_declaration": parsed,
            "static_errors": static_errors, "forbidden_axioms_by_declaration": forbidden,
            "missing_declarations": missing_rows, "unexpected_declarations": extra_rows,
            "nonempty_axioms_by_declaration": nonempty_axioms,
            "publication_trials": attack_log_publishing(temp), "exit_code": 0 if ok else 1,
        }
        payload = encode(record)
        digest = sha256(payload).hexdigest()
        destination = EVIDENCE / f"track-e-{original_fp[:12]}-{digest}.json" if ok else BUILD / "audit-failure.json"
        if ok:
            publish(payload, destination, temp / "stage-evidence")
        else:
            destination.write_bytes(payload)
        print(json.dumps({"log_path": destination.relative_to(ROOT).as_posix(),
                          "log_sha256": digest, "declarations": len(registered),
                          "source_fingerprint": original_fp, "exit_code": record["exit_code"]}))
        return record["exit_code"]


if __name__ == "__main__":
    raise SystemExit(main())
