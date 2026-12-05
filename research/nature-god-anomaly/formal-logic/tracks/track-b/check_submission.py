"""Check the Track B submission against the shared schema using an in-memory merge."""

import hashlib
import json
from pathlib import Path
import re
import sys

from jsonschema import Draft202012Validator


TRACK = Path(__file__).resolve().parent
FORMAL = TRACK.parents[1]
ROOT = FORMAL.parents[2]
LEAN_REFERENCE = re.compile(r"\bTrackB(?:\.[A-Za-z_][A-Za-z0-9_']*)+")


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def by_revision(data):
    entries = {f"{p['id']}@{p['revision']}": p for p in data["propositions"]}
    assert len(entries) == len(data["propositions"])
    return entries


def check_evidence(submission):
    evidence = TRACK / "verification"
    audit_file = evidence / "lean-audit.json"
    audit = load(audit_file)
    invocation = load(evidence / "invocation.json")
    declaration_file = TRACK / "declarations.json"
    targets = load(declaration_file)["declarations"]
    shared_verifier = FORMAL / "scripts" / "verify_lean.py"
    assert invocation["audit_sha256"] == sha256(audit_file)
    assert invocation["verifier_sha256"] == sha256(shared_verifier)
    assert invocation["declarations_sha256"] == sha256(declaration_file)
    assert audit["clean_build"] and audit["track"] == "track-b"
    assert invocation["exit_code"] == audit["exit_code"] == audit["build_exit_code"] == audit["audit_exit_code"] == 0
    assert not audit["forbidden_axioms_by_declaration"] and not audit["static_errors"] and not audit["missing_declarations"]
    assert targets == audit["target_declarations"]
    axioms = audit["axioms_by_declaration"]
    assert len(set(targets)) == len(targets) and set(targets) == axioms.keys()
    for entry in audit["source_files"]:
        assert sha256(TRACK / "lean" / entry["path"]) == entry["sha256"]
    formal_references = set()
    for row in submission["propositions"]:
        references = set(LEAN_REFERENCE.findall(row["formal_statement"]))
        missing = sorted(references - axioms.keys())
        assert not missing, f"{row['id']}@{row['revision']}: missing Lean declarations {missing}"
        formal_references.update(references)
        proof = row["verification"]
        assert row["review_status"] == "unreviewed"
        assert proof["command"] == invocation["command"] and proof["source_fingerprint"] == audit["source_fingerprint"]
        assert proof["exit_code"] == audit["exit_code"]
        assert proof["transitive_axioms"] == axioms[proof["lean_decl"]]
        assert proof["uses_classical"] == ("Classical.choice" in proof["transitive_axioms"])
        assert (ROOT / proof["log_path"]).resolve() == audit_file
        assert proof["log_sha256"] == invocation["audit_sha256"]
        assert all((ROOT / witness).is_file() for witness in proof["witness_files"])
    return {
        "decls": len(targets),
        "formal_statement_references": len(formal_references),
        "nonempty_axioms": {name: a for name, a in axioms.items() if a},
    }


def check_links(nodes):
    done, visiting = set(), set()

    def visit(key):
        assert key not in visiting, f"Dependency cycle at {key}"
        if key not in done:
            visiting.add(key)
            for dep in nodes[key]["uses"]:
                visit(dep)
            visiting.remove(key)
            done.add(key)

    for key, row in nodes.items():
        assert row["id"].split("-", 1)[0] == row["kind"], key
        for links in row["relations"].values():
            assert all(link["target"] in nodes for link in links), key
        visit(key)


def check_encoding():
    suffixes = {".lean", ".json", ".md", ".py", ".toml", ".log", ""}
    paths = [p for p in TRACK.rglob("*")
             if p.is_file() and p.suffix in suffixes and ".lake" not in p.parts
             and not any(part.startswith(".v-") for part in p.parts)]
    for path in paths:
        data = path.read_bytes()
        assert not data.startswith(b"\xef\xbb\xbf"), path
        assert b"\r" not in data, path
        data.decode("utf-8")


def main():
    registry = load(FORMAL / "registry" / "propositions.json")
    submission = load(TRACK / "propositions-submission.json")
    schema = load(FORMAL / "registry" / "schema.json")
    validator = Draft202012Validator(schema)
    validator.validate(submission)
    original, incoming = by_revision(registry), by_revision(submission)
    nodes = original | incoming
    validator.validate(registry | {"propositions": list(nodes.values())})
    check_links(nodes)
    evidence = check_evidence(submission)
    check_encoding()
    result = {"submitted": len(incoming), "merged_in_memory": len(nodes), "exit_code": 0, **evidence}
    (TRACK / "verification" / "submission-audit.json").write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print(f"PASS: {len(incoming)} submitted revisions, {len(nodes)} revisions in the in-memory merge")


if __name__ == "__main__":
    if not __debug__:
        sys.exit("Run without -O so that assertions are checked.")
    main()
