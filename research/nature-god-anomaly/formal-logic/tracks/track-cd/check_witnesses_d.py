#!/usr/bin/env python3
"""Replay D's raw warning, speech and record fixtures independently of Lean."""

import hashlib
import itertools
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def read(name):
    return json.loads((HERE / "witnesses" / f"d-{name}.json").read_text(encoding="utf-8"))


def warning(raw):
    def inspect(channel, slot):
        return 1 - dict(zip(raw["fields"], slot, strict=True))[raw["channels"][channel]]

    def support(channel, test, adjustable=True):
        allowed = adjustable or test not in raw["meaningRegisterTests"]
        return allowed, {inspect(channel, slot) for slot in raw["runs"][test]} if allowed else set()

    tests = raw["runs"]
    assert tests["passive"] and support("mediated", "passive") == support("direct", "passive")
    assert support("mediated", "meaningShift") == (True, {0})
    assert support("direct", "meaningShift") == (True, {1})
    assert support("direct", "meaningShift", False) == (False, set())
    assert support("direct", "unsampled", False) == (True, set())
    assert all(support("mediated", j, False) == support("direct", j, False) for j in tests)
    assert support("surface", "formShift") == (True, {1})
    assert support("mediated", "formShift") == support("direct", "formShift") == (True, {0})
    assert support("mediated", "naturalMeaningShift") == (True, {1})

    inputs = [dict(zip(raw["fields"], row, strict=True)) for rows in tests.values() for row in rows]
    for left, right in itertools.product(inputs, repeat=2):
        if left["form"] == right["form"]:
            assert inspect("surface", list(left.values())) == inspect("surface", list(right.values()))
        if (left["form"], left["action"]) == (right["form"], right["action"]):
            assert inspect("mediated", list(left.values())) == inspect("mediated", list(right.values()))

    safe, controlled = (row["input"] for row in raw["joint"])
    assert safe in tests["passive"] and controlled in tests["meaningShift"]
    assert safe[0] == controlled[0] and safe[2] == controlled[2] and safe[1] != controlled[1]
    assert [inspect(c, i) for c in ("mediated", "direct") for i in (safe, controlled)] == [0, 0, 0, 1]
    assert raw["stageOrder"].index("action") < raw["stageOrder"].index("outcome")
    assert raw["stageOrder"].index("outcome") < raw["stageOrder"].index("record")
    return {"channel_supports": {
        c: {j: sorted(support(c, j)[1]) for j in tests} for c in raw["channels"]
    }, "locked_pair_equal": True, "joint_bits": [0, 0, 0, 1]}


def speech(raw):
    guarantee, petition, incident = (raw[k] for k in ("guarantee", "petition", "incident"))
    actor = raw["actor"]

    def received(u):
        return u["signal"] in raw["audible"]

    def premises(u, h):
        return {
            "force": u["force"] == "guarantee",
            "speaker": u["speaker"] == actor,
            "authorization": [actor, u["addressee"]] in raw["authorization"],
            "receipt": received(u),
            "target": u["target"] == h["target"],
            "condition": u["required_condition"] == h["condition"],
            "prior_issue": u["issued"] < h["at_step"],
            "window_start": u["start"] <= h["at_step"],
            "window_end": h["at_step"] <= u["finish"],
            "harm_comparison": h["harmed"] != u["promised_harm"],
        }

    def ledger(u, v, h):
        return [(u["issued"], "utterance", raw["observer"], u["form"]),
                (v["issued"], "utterance", raw["observer"], v["form"]),
                (h["at_step"], "record", raw["observer"], h["harmed"])]

    assert all(premises(guarantee, incident).values())
    interventions = {
        "force": {"force": "petition"}, "speaker": {"speaker": petition["speaker"]},
        "authorization": {"addressee": 99}, "receipt": {"signal": "unheard"},
        "target": {"target": 99}, "condition": {"required_condition": 0},
        "prior_issue": {"issued": incident["at_step"]}, "window_start": {"start": 3},
        "window_end": {"finish": 1}, "harm_comparison": {"promised_harm": 1},
    }
    for omitted, mutation in interventions.items():
        modified = premises(guarantee | mutation, incident)
        assert {key for key, passed in modified.items() if not passed} == {omitted}

    swapped = guarantee | {"speaker": petition["speaker"]}
    own_petition = petition | {"speaker": actor}
    assert all(u["force"] == "petition" and received(u) for u in (petition, own_petition))
    baseline = ledger(guarantee, petition, incident)
    assert baseline == ledger(swapped, own_petition, incident)
    assert not all(premises(swapped, incident).values())
    relabeled = guarantee | {"token": 100}
    assert premises(relabeled, incident) == premises(guarantee, incident)
    assert ledger(relabeled, petition, incident) == baseline
    for key in ("force", "speaker", "harm_comparison"):
        assert ledger(guarantee | interventions[key], petition, incident) == baseline
    assert ledger(petition | {"form": 0}, guarantee, incident) != ledger(guarantee, petition | {"form": 0}, incident)
    return {"isolated_omissions": list(interventions), "same_coarse_ledger": baseline,
            "sensitive": ["speaker", "force", "promised_harm"], "invariant": ["tracking_token"]}


def revision(raw):
    rows = raw["survivors"]
    left, right = [[dict(zip(rows["columnOrder"], row, strict=True)) for row in rows[k]]
                   for k in ("allSafe", "hiddenHarm")]
    select = lambda runs: [r["harmed"] for r in runs if r["returned"]]
    assert select(left) == select(right) == [0]
    assert [r["returned"] for r in left] == [r["returned"] for r in right] == [1, 0]
    assert not any(r["harmed"] for r in left) and any(r["harmed"] for r in right)
    assert left != right

    dispute = raw["disagreement"]
    assert len(dispute["candidates"]) == 3
    public, reference = [], []
    for row in dispute["candidates"]:
        d = dict(zip(dispute["columns"], row, strict=True))
        meaning = d["encoded"] ^ d["interpreter_flip"]
        harm = (1 - meaning) ^ d["mechanism_flip"]
        public.append(harm ^ d["meter_flip"])
        reference.append((meaning, harm))
    assert len(set(public)) == 1 and public[0] != dispute["expectedPrimary"]
    assert len(set(zip(public, public))) == 1
    assert len(set(reference)) == len(reference)
    assert len({m for m, _ in reference}) < len(reference)
    assert len({h for _, h in reference}) < len(reference)

    data = raw["oneTest"]
    outcomes = data["output"]
    decoders = tuple(dict(zip(outcomes, output, strict=True)) for output in itertools.product((0, 1), repeat=len(outcomes)))
    subsets = [{y for y, include in zip(outcomes, bits, strict=True) if include}
               for bits in itertools.product((False, True), repeat=len(outcomes))]

    def correct(left, right):
        return any(all(d[y] == 0 for y in left) and all(d[y] == 1 for y in right) for d in decoders)

    pairs = 0
    for left_support, right_support in itertools.product(subsets, repeat=2):
        if left_support and right_support:
            assert correct(left_support, right_support) == left_support.isdisjoint(right_support)
            pairs += 1
    for k, expected in (("overlap", False), ("split", True)):
        l, r = (set(data[k][c]) for c in ("left", "right"))
        assert l and r and l != r and correct(l, r) == expected
    assert correct({0}, set()) and correct(set(), {1})
    ready = lambda a, b, l, r: bool(a and b and l and r)
    assert ready(True, True, {0}, {1})
    assert not ready(False, True, {0}, {1}) and not ready(True, False, {0}, {1})
    assert not ready(True, True, set(), {1}) and not ready(True, True, {0}, set())
    return {"survivor_rows": select(left), "primary": public, "reference": reference,
            "one_test_nonempty_pairs": pairs, "decoder_count": len(decoders),
            "isolated_readiness_omissions": ["left enabled", "right enabled", "left result", "right result"]}


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Witness checks require Python assertions.")
    output = {fn.__name__: fn(read(fn.__name__)) for fn in (warning, speech, revision)}
    output["python"] = sys.version
    output["sha256"] = {p.name: hashlib.sha256(p.read_bytes()).hexdigest()
                        for p in sorted((HERE / "witnesses").glob("d-*.json"))}
    print(json.dumps(output, indent=2, ensure_ascii=False))
