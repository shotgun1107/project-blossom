#!/usr/bin/env python3
"""Check both D proposals and their evidence without writing the shared registry."""

import json
import re
from graphlib import TopologicalSorter

import jsonschema

from replay import FORMAL, ROOT, TRACKS, compute_source_fingerprint, digest


def load(path):
    data = path.read_bytes()
    assert not data.startswith(b"\xef\xbb\xbf") and b"\r" not in data, path
    return json.loads(data)


def key(row):
    return f"{row['id']}@{row['revision']}"


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Submission checks require Python assertions.")
    schema = load(FORMAL / "registry/schema.json")
    validator = jsonschema.Draft202012Validator(schema)
    baseline = json.loads((FORMAL / "registry/propositions.json").read_text(encoding="utf-8"))["propositions"]
    raw_plan = (FORMAL / "pi/phase2-plan.md").read_text(encoding="utf-8")
    seeds = json.loads(raw_plan.split("```json\n", 1)[1].split("```", 1)[0])
    combined = {key(p): p for p in seeds + baseline}
    seed_keys = {key(p) for p in seeds}
    protected_keys = {key(p) for p in baseline if key(p) not in seed_keys}
    totals = {}
    cd = FORMAL / "tracks/track-cd"
    other = json.loads((cd / "propositions-submission-c.json").read_text(encoding="utf-8"))
    shared_open = next(p for p in other["propositions"] if key(p) == "OPEN-CD-revision@1")
    for track, (lib, _, _, evidence, suffix) in TRACKS.items():
        dirpath = FORMAL / "tracks" / track
        path = dirpath / f"propositions-submission{suffix}.json"
        proposal = load(path)
        validator.validate(proposal)
        names = set(load(dirpath / f"declarations{suffix}.json")["declarations"])
        current_fingerprint, _ = compute_source_fingerprint(dirpath / "lean")
        seen = set()
        kern = 0
        for entry in proposal["propositions"]:
            identifier = key(entry)
            assert identifier not in seen | protected_keys, identifier
            seen.add(identifier)
            combined[identifier] = entry
            assert entry["review_status"] == "unreviewed"
            assert (ROOT / entry["realization_witness"]).is_file(), identifier
            ver = entry["verification"]
            if entry["kind"] == "OPEN":
                assert ver is None and entry["epistemic_class"] == "open_question"
                assert entry["non_triviality_tag"] == "open_item"
                if identifier == "OPEN-CD-revision@1":
                    assert entry == shared_open
                continue
            assert entry["formal_status"] == "kernel_verified" and ver["exit_code"] == 0
            reference = ROOT / ver["log_path"]
            assert reference.parent == dirpath / evidence
            assert digest(reference.read_bytes()) == ver["log_sha256"]
            log = load(reference)
            assert ver["source_fingerprint"] == log["source_fingerprint"] == current_fingerprint
            assert log["exit_code"] == 0 and not log["forbidden_tokens"]
            assert set(log["declarations"]) == names and not any(log["declarations"].values())
            dotted = set(re.findall(rf"\b{lib}\.[A-Za-z0-9_]+(?:\.[A-Za-z0-9_]+)*", entry["formal_statement"]))
            assert ver["lean_decl"] in dotted <= names, (identifier, dotted)
            assert log["declarations"][ver["lean_decl"]] == ver["transitive_axioms"] == []
            assert ver["uses_classical"] is False
            checker = "check_witnesses_d.py" if suffix else "check_witnesses.py"
            assert digest((dirpath / checker).read_bytes()) == log["witness_checker_sha256"]
            for witness in ver["witness_files"]:
                witness_path = ROOT / witness
                hashes = log["witness_replay"]["sha256"]
                expected = hashes[witness_path.name] if isinstance(hashes, dict) else hashes
                assert digest(witness_path.read_bytes()) == expected
            kern += 1
        totals[track] = {"proposals": len(seen), "kernel_evidence": kern, "declared": len(names)}

    graph = {}
    for identifier, row in combined.items():
        refs = set(row["uses"])
        assert refs <= combined.keys(), (identifier, refs - combined.keys())
        for links in row["relations"].values():
            assert all(link["target"] in combined for link in links), identifier
        graph[identifier] = refs
    tuple(TopologicalSorter(graph).static_order())
    print(json.dumps({"checks": totals, "shared_open_identical": True,
                      "registry_rows_read_only": len(baseline), "merged_memory_rows": len(combined)},
                     ensure_ascii=False, indent=2))
