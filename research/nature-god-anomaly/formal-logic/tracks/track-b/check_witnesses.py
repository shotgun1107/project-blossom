"""Recalculate the Track B JSON witnesses independently of the Lean source."""

from itertools import combinations, product
import json
from pathlib import Path
import sys


TRACK = Path(__file__).resolve().parent


def powerset(items):
    return [set(group) for size in range(len(items) + 1) for group in combinations(items, size)]


def check_foundation_fit(w):
    d = set(w["comparison_domain"])
    actual = set(w["actual"])
    positive, excluded = set(w["positive"]), set(w["excluded"])
    allow = set(w["allow"]["L_compatible"])
    rejecting = set(w["allow"]["L_rejecting"])
    assert actual == {w["event_location"][e] for e in w["occurring_tokens"]}
    assert not w["manifests"] and not w["denotes"] and not w["sorts"]["entity"]
    assert actual - set(w["lost_record_positive"])
    assert set(w["uncalibrated_positive"]) - actual
    assert positive <= actual <= allow and actual - rejecting == {w["claims"]["compatibility_failure"]}
    for rule, cells in w["predict"].items():
        pred = set(cells)
        got = [positive <= pred and not excluded & pred, pred & d <= allow & d, allow & d <= pred & d]
        assert got == w["expected_fit_sound_complete"][rule]
    a_only, ac = (set(w["predict"][name]) for name in ("aOnly", "ac"))
    assert ac - a_only == {w["claims"]["prediction_distinction"]}
    assert ac - allow == {w["claims"]["soundness_failure"]}
    assert allow - ac == {w["claims"]["completeness_failure"]}
    assert ac & set(w["alternate_explicit_exclusion"])
    counts = {}
    for size in range(4):
        subsets = powerset(range(size))
        counts[size] = sum(bool(e and e <= law & pred and pred - law and law - pred)
                            for e, law, pred in product(subsets, repeat=3))
    assert [counts[i] for i in range(3)] == [0, 0, 0] and counts[3] > 0
    return {"all_subset_triples_by_domain_size": {n: 8**n for n in counts},
            "record_fit_with_two_errors_by_domain_size": counts}


def cells(rows):
    return set(map(tuple, rows))


def check_scope(w):
    actual, total = cells(w["actual"]), cells(w["total_allow"])
    assert actual <= total
    violations = {}
    for law, partial in w["partial"].items():
        applies, permits = set(partial["applies"]), cells(partial["permits"])
        violates = {p for p in actual if p[0] in applies and p not in permits}
        assert violates == cells(w["expected_violations"][law])
        assert all(p[0] not in applies or p in permits for p in total) == w["expected_total_entailment"][law]
        violations[law] = violates
    for row in w["quantified_law_families"]:
        groups = [violations[law] for law in row["laws"]]
        assert [any(groups), all(groups), bool(set.intersection(*groups))] == [
            row["some"], row["every"], row["one_event_all"]
        ]
    return {"partial_laws": len(violations), "law_families": len(w["quantified_law_families"])}


def check_extension(w):
    assert len(w["sorts"]["syntax"]) == 2
    assert set(w["syntax_allow"]["true"]) == set(w["syntax_allow"]["false"])
    support = {}
    for model, y_source in w["Y"].items():
        support[model] = {}
        for regime, x_source in w["X"].items():
            pairs = set()
            for u in w["sorts"]["latent_U"]:
                x = u if x_source == "U" else x_source
                pairs.add((x, x if y_source == "X" else u))
            assert pairs == cells(w["expected_support"][model][regime])
            support[model][regime] = pairs
    for regime in w["quotient_domain"]:
        assert support["copiesX"][regime] == support["readsU"][regime]
    regime, row = w["distinguishing_cell"]
    assert regime not in w["acquired_regimes"]
    assert tuple(row) in support["readsU"][regime] - support["copiesX"][regime]
    return {"evaluated_structural_responses": len(w["Y"]) * len(w["X"]) * len(w["sorts"]["latent_U"])}


def check_history(w):
    worlds = w["models"]
    for model in worlds.values():
        state = model["history"]["constant"]
        assert (state, state) in cells(model["next"])  # Exact adjacent-pair image of a constant trace.
    for name in w["selector"]["samples"]:
        model = worlds[name]
        state = model["history"]["constant"]
        target = "t" if model["criterion"] else "s"
        loops = {(s, s) for s in w["sorts"]["state"]}
        assert cells(model["next"]) == loops | {(state, target)}
    for row in w["contrasts"]:
        a, b = map(worlds.__getitem__, row["models"])
        assert (a["history"] == b["history"]) == row["same_entire_actual"]
        assert (a["criterion"] == b["criterion"]) == row["same_criterion"]
        assert [all(edge in cells(m["next"]) for edge in zip(row["path"], row["path"][1:]))
                for m in (a, b)] == row["path_allowed"]
        assert row["actual_source"] == (row["path"][0] == a["history"]["constant"])
    for model in map(worlds.__getitem__, ("stayed", "reset")):
        assert all(sum(a == s for a, _ in model["next"]) == 1 for s in w["sorts"]["state"])
    row = w["nonunique_realized_start"]
    world = worlds[row["model"]]
    assert sorted(b for a, b in world["next"] if a == world["history"]["constant"]) == row["successors"]
    runs = w["infinite_runs"]
    actual = runs["actual"]["constant"]
    first, rest = (runs["alternative"][key] for key in ("time0", "from_time1"))
    assert first == actual != rest
    assert {(actual, actual), (first, rest), (rest, rest)} <= cells(worlds[runs["model"]]["next"])
    return {"models": len(worlds), "time": "exact constant functions over Nat", "contrasts": len(w["contrasts"])}


def check_revision(w):
    worlds = list(w["models"].values())
    observations = {}
    readings = {"shared": [], "trusted": []}
    for name, m in w["models"].items():
        truth, forecast, meter = m["truth"], m["forecast"], m["meter"]
        output = meter[truth]
        assert [output, forecast] == w["expected_primary_record"]
        faults = [key for key, actual in (("meter", output), ("forecast", forecast)) if actual != truth]
        assert faults == w["expected_faults"][name]
        observations[name] = (truth, forecast, tuple(meter))
        readings["shared"].append(output)
        readings["trusted"].append(truth)
    assert [m["meter"][w["reference_input"]] for m in worlds] == w["expected_reference_meter_outputs"]
    assert readings["shared"] == w["expected_shared_readings"]
    assert readings["trusted"] == w["expected_trusted_readings"]
    feasible = {(truth, forecast, meter) for truth, forecast, meter in product(range(2), range(2), [(0, 1), (1, 0)])
                if [meter[truth], forecast] == w["expected_primary_record"]}
    assert feasible == set(observations.values())
    separations = {test for test, results in readings.items() if len(set(results)) > 1}
    no_test, missing = (w["test_regimes"][key] for key in ("no_permitted_discriminator", "data_missing"))
    assert not separations & set(no_test["allowed"])
    assert separations & set(missing["allowed"]) and not separations & set(missing["acquired"])
    assert any(m["meter"][m["truth"]] != m["forecast"] == m["truth"] for m in worlds)
    return {"meter_worlds_enumerated": 8, "compatible_worlds": len(feasible), "separating_tests": sorted(separations)}


def check_transfer(w):
    cases = w["sorts"]["case"]
    old, patch, revised = (dict(zip(cases, w["predictions"][key], strict=True))
                           for key in ("old", "case_exception", "wet_condition"))
    no_transfer, transfer = (dict(zip(cases, w["candidate_truths"][key], strict=True))
                             for key in ("no_transfer", "transfer"))
    assert revised == w["feature_wet"]
    assert all(patch[q] == revised[q] == no_transfer[q] == transfer[q] for q in w["training"])
    assert old["incident"] != no_transfer["incident"] == transfer["incident"]
    assert {q for q in cases if patch[q] != revised[q]} == {w["expected_separating_case"]}
    assert revised == transfer and patch == no_transfer
    return {"training_rows": len(w["training"]), "holdout_rows": len(w["holdout"])}


def check_path(w):
    for paths in w["allowed_paths"].values():
        rows = cells(paths)
        x_values, y_values = map(set, zip(*rows))
        assert sorted(x_values) == w["expected_marginals"]["time0"]
        assert sorted(y_values) == w["expected_marginals"]["time1"]
        assert set(product(x_values, y_values)) == cells(w["expected_product"])
    keep, flip = (cells(w["allowed_paths"][key]) for key in ("keep", "flip"))
    assert tuple(w["actual_candidate_path"]) in keep - flip
    states = w["sorts"]["state"]
    relations = powerset(list(product(states, repeat=2)))
    exact_count = 0
    for relation in relations:
        closure = {(x, v) for (x, _), (_, v) in product(relation, repeat=2)}
        mixed = all((x, v) in relation for (x, _), (_, v) in product(relation, repeat=2))
        assert (closure == relation) == mixed
        exact_count += mixed
    return {"two_state_relations_enumerated": len(relations), "recovered_by_marginals": exact_count}


def main():
    checks = {
        "foundation-fit": check_foundation_fit, "scope": check_scope, "extension": check_extension,
        "history": check_history, "revision": check_revision, "transfer": check_transfer, "path": check_path,
    }
    witnessed = {}
    for name, check in checks.items():
        path = TRACK / "witnesses" / f"{name}.json"
        witness = json.loads(path.read_text(encoding="utf-8"))
        witnessed[path.name] = check(witness)
    result = {"python": sys.version.split()[0], "exit_code": 0, "witnesses": witnessed}
    (TRACK / "verification" / "witness-audit.json").write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n"
    )
    print(f"PASS: {len(witnessed)} witness files")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run without -O so that assertions are checked.")
    main()
