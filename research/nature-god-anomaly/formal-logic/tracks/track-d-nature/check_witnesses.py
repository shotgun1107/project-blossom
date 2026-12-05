#!/usr/bin/env python3
"""Read raw gate and correspondence inputs. Exhaust finite two-edge contrasts."""

import hashlib
import itertools
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def gate_trial(raw):
    visits, edges = raw["visits"], raw["edges"]
    if len(edges) != 2:
        raise ValueError("The trial requires exactly two edges.")

    start, end = 0, 2
    if edges[0][0] != start or edges[-1][1] != end:
        raise ValueError("The trial path must start at visit 0 and end at visit 2.")
    path = [start]
    for source, destination in edges:
        if source != path[-1] or destination != source + 1:
            raise ValueError("The trial edges must connect consecutive visits in forward order.")
        path.append(destination)

    path_visits = [visits[index] for index in path]
    assert len(visits) == len(path_visits)
    assert [v["stage"] for v in path_visits] == ["initial", "revised", "restored"]
    serials = set(raw["includedSerials"])

    def eligible(a, b):
        return (a["serial"] == b["serial"] and a["serial"] in serials
                and b["serial"] in serials and a["label"] != b["label"])

    def observe(case, at):
        gate = (at["authorization"] if case["followAuthorization"] else case["presetGate"]) & raw["signal"]
        harmed = gate & int(raw["site"] != "screened rig")
        flip = case["meterFlipOnRevised"] and at["stage"] == "revised"
        return (gate, harmed), harmed ^ int(flip)

    for before, after in itertools.pairwise(path_visits):
        assert eligible(before, after)
        assert before["authorization"] != after["authorization"]
    assert raw["transport"]["fieldOrder"] == ["gateOpen", "harmed"] and raw["transport"]["map"] == [0, 1]
    traces = {name: [observe(case, visit) for visit in path_visits] for name, case in raw["cases"].items()}
    fixed, responsive, reclassified = (traces[k] for k in ("fixed", "responsive", "reclassified"))
    assert fixed[0] == fixed[1] == fixed[2]
    assert responsive[0][0] != responsive[1][0] and responsive[0][1] == responsive[1][1]
    assert responsive[0] == responsive[2]
    assert reclassified[0][0] == reclassified[1][0] and reclassified[0][1] != reclassified[1][1]
    initial, revised, _ = path_visits
    rename_only = initial | {"label": 1}
    assert eligible(initial, rename_only)
    assert observe(raw["cases"]["responsive"], rename_only) == responsive[0]
    replacement = raw["replacement"]
    assert not eligible(initial, replacement)
    assert replacement["label"] == revised["label"] and replacement["serial"] != revised["serial"]
    other_case = raw["cases"]["fixed"] | {"presetGate": replacement["presetGate"]}
    assert observe(other_case, replacement)[0] != fixed[0][0]
    return traces


def invalid_path_checks(raw):
    mutations = {
        "empty": [],
        "truncated": [[0, 1]],
        "reversed": [[2, 1], [1, 0]],
        "disconnected": [[0, 1], [0, 2]],
    }
    rejected = {}
    for name, edges in mutations.items():
        try:
            gate_trial(raw | {"edges": edges})
        except ValueError as error:
            rejected[name] = {"edges": edges, "error": str(error)}
        else:
            raise AssertionError(f"Invalid trial path accepted: {name} {edges}")
    return rejected


def finite_attacks():
    carrier = (0, 1)
    supports = ({0}, {1}, {0, 1})
    maps = tuple(itertools.product(carrier, repeat=2))
    sent = lambda values, mapping: {mapping[y] for y in values}
    count = 0
    omitted = {1: 0, 2: 0}
    incoherent = 0
    cancellation = 0
    for a, b, c, f, g in itertools.product(supports, supports, supports, maps, maps):
        step1, step2 = sent(a, f) == b, sent(b, g) == c
        coherent = sent(sent(a, f), g) == c
        if step1 and step2:
            count += 1
            assert coherent
            incoherent += sent(sent(a, g), f) != c
        omitted[1] += not step1 and step2 and not coherent
        omitted[2] += step1 and not step2 and not coherent
        cancellation += coherent and not step1 and not step2
    assert count and all(omitted.values()) and incoherent and cancellation

    def comparison(raw):
        a, b = raw["objects"]
        return {"target_map": raw["tracking"].get(a) == b,
                "identity": raw["serials"][a] == raw["serials"][b],
                "source_included": a in raw["source_sample"],
                "target_included": b in raw["target_sample"],
                "source_result": bool(raw["source_outputs"].get(a)),
                "target_result": bool(raw["target_outputs"].get(b))}

    fixture = dict(objects=("a", "b"), tracking={"a": "b"}, serials={"a": 7, "b": 7},
                   source_sample={"a"}, target_sample={"b"}, source_outputs={"a": {0}}, target_outputs={"b": {0}})
    removals = {"target_map": {"tracking": {}}, "identity": {"serials": {"a": 7, "b": 8}},
                "source_included": {"source_sample": set()}, "target_included": {"target_sample": set()},
                "source_result": {"source_outputs": {}}, "target_result": {"target_outputs": {}}}
    assert all(comparison(fixture).values())
    for missing, mutation in removals.items():
        assert [key for key, ok in comparison(fixture | mutation).items() if not ok] == [missing]
    return {"candidates": len(supports) ** 3 * len(maps) ** 2, "passing_edges": count,
            "one_omission_counterexamples": omitted, "reversed_transport_counterexamples": incoherent,
            "cancellation_examples": cancellation, "comparability_omissions": list(removals)}


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Witness checks require Python assertions.")
    path = HERE / "witnesses" / "gate.json"
    raw = json.loads(path.read_text(encoding="utf-8"))
    result = {"trial": gate_trial(raw), "trial_edges": raw["edges"],
              "invalid_paths_rejected": invalid_path_checks(raw),
              "finite": finite_attacks(), "python": sys.version,
              "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
    print(json.dumps(result, indent=2, ensure_ascii=False))
