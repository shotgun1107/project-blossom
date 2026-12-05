"""Validate the C submission and prepare the local evidence-to-proposition index."""
import hashlib
import json
from pathlib import Path
import re
import runpy

from jsonschema import Draft202012Validator

EVIDENCE = Path(__file__).resolve().parent
TRACK = EVIDENCE.parent
FORMAL = TRACK.parents[1]
REPO = TRACK.parents[4]
RESEARCH_KEYS = {
    "THM-C-key-compression@1",
    "CE-C-hidden-clock@1",
    "CE-CD-shared-diagnosis@1",
}


def load(path):
    return json.loads(path.read_bytes())


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def key(row):
    return f"{row['id']}@{row['revision']}"


def write(name, data):
    (EVIDENCE / name).write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n",
                                 encoding="utf-8", newline="\n")


def primary_reason(decl, axiom):
    if axiom == "Classical.choice":
        return "Chooses one viable action witness per public depth and key without finite listings."
    if decl.startswith("Phase2CD.Arena.findTable") and axiom == "Quot.sound":
        return "The completeness proof uses function extensionality to identify the enumerated table."
    if axiom == "Quot.sound":
        return "Inherited from Core support for list predicates, extensional rewriting, or the called table lemma."
    return "Inherited from elaborated decision cases or propositional rewriting by the cited Core lemmas."


def main():
    submission = load(TRACK / "propositions-submission-c.json")
    validator = Draft202012Validator(load(FORMAL / "registry" / "schema.json"))
    validator.validate(submission)
    base = load(FORMAL / "registry" / "propositions.json")
    rows = submission["propositions"]
    selected = {key(row): row for row in rows}
    require(len(selected) == len(rows), "duplicate submission key")
    original = {key(row): row for row in base["propositions"]}
    new_ids = set(selected) - set(original)
    require(RESEARCH_KEYS <= selected.keys() and new_ids <= RESEARCH_KEYS,
            "missing research keys or unregistered seed keys")
    for registered in selected.keys() & original.keys():
        require(all(selected[registered][field] == original[registered][field]
                    for field in ("kind", "owner", "attribution", "source_anchor")),
                f"{registered} conflicts with its registered identity")
    nodes = original | selected
    validator.validate(dict(base, propositions=list(nodes.values())))
    check_dag = runpy.run_path(str(FORMAL / "scripts" / "validate_registry.py"))["check_dag"]
    for row in rows:
        require(row["id"].startswith(row["kind"] + "-"), f"invalid kind in {key(row)}")
        for ref in row["uses"] + [link["target"] for values in row["relations"].values()
                                  for link in values]:
            require(ref in nodes, f"{key(row)} has unresolved reference {ref}")
        if witness := row["realization_witness"]:
            require((REPO / witness).is_file(), f"{key(row)} has missing witness {witness}")
    require(not check_dag(nodes), "registry uses contains a cycle")

    audit_file = EVIDENCE / "lean-audit.json"
    audit = load(audit_file)
    summary = load(EVIDENCE / "audit-summary.json")
    manifest = load(TRACK / "declarations-c.json")
    witness_report = load(EVIDENCE / "witness-recheck.json")
    for name, digest in witness_report["inputs_sha256"].items():
        require(hashlib.sha256((TRACK / "witnesses" / name).read_bytes()).hexdigest() == digest,
                f"witness evidence is stale: {name}")
    digest = hashlib.sha256(audit_file.read_bytes()).hexdigest()
    require(digest == summary["audit_log_sha256"], "audit hash mismatch")
    axioms = audit["axioms_by_declaration"]
    require(set(axioms) == set(manifest["declarations"]), "manifest/audit mismatch")
    require({decl for decl, dependencies in axioms.items() if "Classical.choice" in dependencies}
            == {"Phase2CD.Compression.clock_policy", "Phase2CD.Compression.policy_iff"},
            "unexpected classical choice basis")
    foundation = {decl: {ax: primary_reason(decl, ax) for ax in deps}
                  for decl, deps in axioms.items() if deps}
    proposer_bindings = {}
    for row in rows:
        refs = re.findall(r"\bPhase2CD\.[\w.]+", row["formal_statement"])
        if not refs:
            continue
        representative, *support = refs
        require(all(name in axioms for name in refs), f"{key(row)} has unverified declaration")
        proposer_bindings[key(row)] = {
            "representative": representative,
            "representative_axioms": axioms[representative],
            "support_declarations": support,
            "all_referenced_axioms": sorted({a for ref in refs for a in axioms[ref]}),
        }
    write("axiom-reasons.json", foundation)
    write("registry-check.json", {
        "schema_valid": True,
        "proposition_count": len(rows),
        "registered_proposition_keys": sorted(set(selected) & set(original)),
        "new_proposition_keys": sorted(new_ids),
        "references_resolve_in_memory": True,
        "acyclic_uses_in_memory": True,
        "source_fingerprint": audit["source_fingerprint"],
        "local_audit_log": audit_file.relative_to(REPO).as_posix(),
        "local_audit_sha256": digest,
        "canonical_archive_written_by_c": False,
        "bindings": proposer_bindings,
    })
    lean = TRACK / "lean"
    owned_files = [TRACK / "checkpoint-c.md", TRACK / "check_witnesses_c.py",
                   TRACK / "report-c.md", TRACK / "declarations-c.json",
                   TRACK / "propositions-submission-c.json", lean / "Phase2CD.lean"]
    owned_files += [lean / "Phase2CD" / name for name in
                    ("Trace.lean", "Memory.lean", "Policy.lean", "Joint.lean")]
    owned_files += list((TRACK / "witnesses").glob("c-*.json"))
    owned_files += list((TRACK / "exchange" / "c-to-d").glob("*"))
    owned_files += list(EVIDENCE.glob("*"))
    for path in owned_files:
        raw = path.read_bytes()
        require(not raw.startswith(b"\xef\xbb\xbf") and b"\r" not in raw and
                b"\x00" not in raw, f"expected UTF-8 without BOM and LF: {path}")
        raw.decode("utf-8")
    print(f"Submission schema and references passed: {len(rows)} rows, "
          f"{len(proposer_bindings)} local Lean bindings.")


if __name__ == "__main__":
    main()
