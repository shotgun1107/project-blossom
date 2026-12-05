"""Check the proposed registration and the original and replayed evidence."""

import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import sys

import jsonschema

from audit import BUILD, EVIDENCE, LEAN, ROOT, TRACK, shared, source_inventory


FORMAL = TRACK.parents[1]
SUBMISSION = TRACK / "propositions-submission.json"


def require(condition, why):
    if not condition:
        raise ValueError(why)


def read(path):
    data = path.read_bytes()
    require(not data.startswith(b"\xef\xbb\xbf") and b"\r" not in data, f"UTF-8 LF: {path}")
    return json.loads(data.decode("utf-8"))


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def key(row):
    return f"{row['id']}@{row['revision']}"


def verify_log(location, expected_hash):
    path = (ROOT / location).resolve()
    require(path.parent == EVIDENCE and path.is_file(), "track-only log evidence")
    require(digest(path) == expected_hash, f"log hash mismatch {path.name}")
    log = read(path)
    require(path.name == f"track-e-{log['source_fingerprint'][:12]}-{expected_hash}.json",
            "invalid log address")
    fp, files = shared.compute_source_fingerprint(LEAN)
    require(log["source_fingerprint"] == log["copy_source_fingerprint"] == fp and
            log["source_files"] == files, "current/replayed build input fingerprint")
    require(log["exit_code"] == 0 and log["clean_build"] and log["warning_as_error"] and
            all(cmd["exit_code"] == 0 for cmd in log["commands"].values()), "clean kernel success")
    for field in ("static_errors", "missing_declarations", "unexpected_declarations",
                  "forbidden_axioms_by_declaration", "nonempty_axioms_by_declaration"):
        require(not log[field], field)
    registered = read(TRACK / "declarations.json")["declarations"]
    names, imports, static_errors = source_inventory()
    require(set(registered) == set(names) == set(log["axioms_by_declaration"]) and
            registered == log["target_declarations"] and imports == log["lean_imports"] and
            not static_errors, "source, current inventory and audit transcript differ")
    require(log["inventory_sha256"] == digest(TRACK / "declarations.json") and
            log["audit_script_sha256"] == digest(EVIDENCE / "audit.py") and
            log["scanner_sha256"] == digest(FORMAL / "scripts/verify_lean.py"), "audit code input")
    ran = log["commands"]["declaration_audit"]
    require(shared.parse_axioms_output(ran["stdout"] + "\n" + ran["stderr"]) ==
            log["axioms_by_declaration"], "axiom map differs from command output")
    for name in registered:
        require(all(f"{cmd} {decl}\n" in log["audit_input"] for cmd, decl in
                    (("#check", f"@{name}"), ("#print", name), ("#print axioms", name))),
                f"incomplete audit input for {name}")
    require(all(log["publication_trials"].values()), "content-address publication trials")
    return log


def check_edges(rows):
    lookup = {key(row): row for row in rows}
    require(len(lookup) == len(rows), "duplicate proposition revision")
    for row in rows:
        for target in row["uses"]:
            require(target in lookup, f"{key(row)} uses missing {target}")
        for links in row["relations"].values():
            for link in links:
                require(link["target"] in lookup, f"{key(row)} links to missing {link['target']}")
    visited = set()

    def walk(ref, stack):
        if ref in visited:
            return
        require(ref not in stack, f"uses cycle at {ref}")
        for target in lookup[ref]["uses"]:
            walk(target, stack | {ref})
        visited.add(ref)

    for ref in lookup:
        walk(ref, set())


def main():
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    parser = argparse.ArgumentParser()
    parser.add_argument("--replay-receipt", type=Path)
    args = parser.parse_args()
    schema = read(FORMAL / "registry/schema.json")
    registry_file = FORMAL / "registry/propositions.json"
    original_hash = digest(registry_file)
    registry = read(registry_file)
    sub = read(SUBMISSION)
    sub_hash = digest(SUBMISSION)
    metadata = read(EVIDENCE / "bindings.json")
    primary = verify_log(metadata["primary_audit"], metadata["primary_audit_sha256"])
    jsonschema.Draft202012Validator(schema).validate(sub)
    proposed = {key(row): row for row in sub["propositions"]}
    base = {key(row): row for row in registry["propositions"]}
    seeds = {ref for ref, row in base.items() if row["owner"] == "Sol E" and ref.endswith("@1")}
    require(len(seeds) == 7 and seeds <= proposed.keys(), "seven original Seeds retained")
    require(set(base) & set(proposed) == seeds, "work must replace only the seven Seed rows in memory")
    for ref in seeds:
        old, new = base[ref], proposed[ref]
        for field in ("id", "revision", "kind", "statement_ko", "source_anchor", "uses"):
            require(old[field] == new[field], f"changed Seed field {ref} {field}")
        require(new["history"][:-1] == old["history"] and
                new["formal_statement"].startswith(old["formal_statement"]), f"Seed trace {ref}")
    merged = {**base, **proposed}
    unchanged = {ref for ref in base if ref not in seeds}
    require(all(merged[ref] == base[ref] for ref in unchanged), "original rows changed")
    check_edges(list(merged.values()))

    wlog = EVIDENCE / "witness-audit.json"
    require(digest(wlog) == metadata["witness_audit_sha256"], "witness log hash")
    evidence = read(wlog)
    witness_replay = subprocess.run([sys.executable, "-B", str(TRACK / "check_witnesses.py")],
                                    cwd=TRACK, check=True, capture_output=True, encoding="utf-8")
    require(json.loads(witness_replay.stdout) == evidence, "raw witness replay differs")
    for name, expected in evidence["witness_sha256"].items():
        require(digest(TRACK / "witnesses" / name) == expected, f"raw witness hash {name}")

    bindings = metadata["bindings"]
    require(bindings.keys() == {ref for ref, row in proposed.items() if row["verification"]},
            "one bundle per verified proposition")
    for ref, row in proposed.items():
        require(row["review_status"] == "unreviewed", f"premature independent verdict {ref}")
        verification = row["verification"]
        if verification is None:
            require(row["kind"] == "OPEN" and row["epistemic_class"] == "open_question" and
                    row["non_triviality_tag"] == "open_item", f"unverified proposition {ref}")
            continue
        binding = bindings[ref]
        axioms = primary["axioms_by_declaration"]
        declarations = binding["declarations"]
        require(set(declarations) <= set(axioms), f"missing Lean references {ref}")
        formal_references = {f"Phase2E.{name}" for name in
                             re.findall(r"\bPhase2E\.([A-Za-z_][A-Za-z0-9_']*)\b",
                                        row["formal_statement"])}
        require(set(declarations) == formal_references, f"undeclared evidence {ref}")
        require(verification["lean_decl"] == binding["representative"] == declarations[0] and
                verification["transitive_axioms"] == axioms[declarations[0]] ==
                binding["representative_axioms"] and
                binding["bundle_axioms"] == sorted({ax for decl in declarations for ax in axioms[decl]}),
                f"wrong representative or bundle axioms {ref}")
        for field in ("source_fingerprint", "toolchain", "command", "cwd", "exit_code"):
            require(verification[field] == primary[field], f"log binding {ref} {field}")
        require(verification["log_path"] == metadata["primary_audit"] and
                verification["log_sha256"] == metadata["primary_audit_sha256"] and
                verification["uses_classical"] is ("Classical.choice" in axioms[declarations[0]]),
                f"verification record {ref}")
        require(row["formal_status"] == "kernel_verified" and row["realization_witness"] in
                verification["witness_files"] and binding["raw_witness_audit"] ==
                wlog.relative_to(ROOT).as_posix(), f"witness link {ref}")
        for witness in verification["witness_files"]:
            path = (ROOT / witness).resolve()
            require(path.parent == TRACK / "witnesses" and digest(path) ==
                    evidence["witness_sha256"][path.name], f"unhashed witness {ref}")

    require(proposed["HYP-E-suff@1"]["epistemic_class"] == "refuted_universal_claim" and
            proposed["CE-E-fork@1"]["epistemic_class"] == "relatively_possible_model" and
            proposed["CE-E-fork@1"]["relations"]["refutes"][0]["target"] == "HYP-E-suff@1" and
            proposed["CE-E-fork@1"]["verification"]["local_hypotheses"] == [], "HYP/CE distinction")
    require(digest(registry_file) == original_hash and digest(SUBMISSION) == sub_hash,
            "validation changed the registration inputs")
    for path in TRACK.rglob("*"):
        if not path.is_file() or ".lake" in path.relative_to(TRACK).parts:
            continue
        raw = path.read_bytes()
        raw.decode("utf-8")
        require(not raw.startswith(b"\xef\xbb\xbf") and b"\r" not in raw, f"encoding {path}")
    repeat_path = None
    if args.replay_receipt:
        replay_receipt = read(args.replay_receipt)
        repeat_path = replay_receipt["log_path"]
        repeat = verify_log(repeat_path, replay_receipt["log_sha256"])
        require(repeat_path != metadata["primary_audit"] and repeat["cwd"] != primary["cwd"] and
                repeat["toolchain"] == primary["toolchain"] and
                repeat["axioms_by_declaration"] == primary["axioms_by_declaration"],
                "independent clean-copy replay matches original technical input")
        require(digest(SUBMISSION) == sub_hash and digest(registry_file) == original_hash,
                "same registered input after clean replay")
    print(json.dumps({
        "status": "passed",
        "seed_rows": len(seeds), "new_rows": len(proposed) - len(seeds),
        "unchanged_rows": len(unchanged), "in_memory_rows": len(merged),
        "kernel_verified_rows": len(bindings), "submission_sha256": sub_hash,
        "registry_sha256": original_hash, "primary_log": metadata["primary_audit"],
        "repeat_log": repeat_path, "declarations": len(primary["target_declarations"]),
        "witness_replay": "passed", "utf8_lf": "passed",
    }, indent=2))


if __name__ == "__main__":
    main()
