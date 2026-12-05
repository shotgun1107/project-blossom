#!/usr/bin/env python3
"""Recompute the witness properties directly from JSON, independently of Lean."""

from functools import cache
from itertools import combinations, product
import json
from pathlib import Path
import sys


TRACK = Path(__file__).resolve().parent


def load(name):
    return json.loads((TRACK / "witnesses" / name).read_bytes())


def safe_actions(model, goal, require_output=True):
    assert set(model["action_rows"]) == set(model["W"])
    assert set(goal) <= set(model["Z"])
    safe = {}
    for world, row in model["action_rows"].items():
        assert len(row) == len(model["A"])
        assert all(type(enabled) is bool and set(out) <= set(model["Z"]) for enabled, out in row)
        safe[world] = [action for action, (enabled, out) in zip(model["A"], row, strict=True)
                       if enabled and (out or not require_output) and set(out) <= set(goal)]
    return safe


def common_actions(actions, compatible, safe):
    assert set(compatible) <= set(safe)
    return [action for action in actions if all(action in safe[w] for w in compatible)]


def decisions():
    results = {}
    for model in load("decision-models.json")["models"]:
        mid = model["id"]
        actions = model["A"]
        if mid == "scene-goals":
            outcomes = {
                r: {g: all(common_actions(actions, cell, safe_actions(model, criterion))
                           for cell in records.values()) for g, criterion in model["objectives"].items()}
                for r, records in model["records"].items()
            }
            assert outcomes == model["expected_policies"]
            results[mid] = outcomes
            continue
        safe = safe_actions(model, model["G"])
        assert set(model["Reach"]) <= set(model["D"]) == set(model["K"])
        common = {d: common_actions(actions, model["K"][d], safe) for d in model["Reach"]}
        assert common == model["expected_common"], mid
        rows = list(safe.values())
        pairwise = all(set(a) & set(b) for a, b in combinations(rows, 2))
        realized = all(model["K"][d] for d in model["Reach"])
        weak_safe = safe_actions(model, model["G"], require_output=False)
        weak = {d: common_actions(actions, model["K"][d], weak_safe) for d in model["Reach"]}
        if mid == "split":
            assert all(rows) and not pairwise
        if mid == "triple":
            assert pairwise and all(rows)
        if mid == "empty-information":
            assert not realized and not any(rows)
        else:
            assert realized
        if mid == "empty-outcomes":
            assert weak == {"d": ["a"]} and not any(rows)
        results[mid] = {"safe": safe, "common": common, "realized": realized, "weak_common": weak}
    return results


def inspections():
    model = load("inspection-cost.json")
    safe = safe_actions(model, model["G"])
    cells = {}
    for scenario, options in model["scenarios"].items():
        compatible = {}
        for stage in options["permitted_paths"]:
            assert set(model["stages"][stage]) == set(model["initial"])
            for initial, (record, state) in model["stages"][stage].items():
                assert model["origin"][initial] == model["origin"][state]
                compatible.setdefault(record, set()).add(state)
        common = {record: common_actions(model["A"], cell, safe) for record, cell in compatible.items()}
        cells[scenario] = compatible
        assert all(common.values()) == options["expected_policy"], scenario
        for record, states in compatible.items():
            if record != "warning":
                assert len({model["origin"][w] for w in states}) == 1
    baseline = cells["baseline"]
    for scenario, compatible in cells.items():
        projects = all(record in model["projection"] and states <= baseline[model["projection"][record]]
                       for record, states in compatible.items())
        assert projects == model["scenarios"][scenario]["expected_refines"], scenario
    receipt = model["free_receipt_transport"]
    related = receipt["outcome_back_relation"]
    assert set(related) <= set(model["Z"])
    for old_result, new_results in related.items():
        assert set(new_results) <= set(receipt["Z"])
        if old_result in model["G"]:
            assert set(new_results) <= set(receipt["G"])
    new_safe = safe_actions({**model, **receipt}, receipt["G"])
    for world in model["W"]:  # The transition relation in the Lean witness is identity.
        paired = zip(model["action_rows"][world], receipt["action_rows"][world], strict=True)
        for (old_available, old_out), (new_available, new_out) in paired:
            assert not old_available or new_available
            assert not old_out or new_out
            assert all(any(y in related.get(z, []) for z in old_out) for y in new_out)
    transported = {}
    for initial, (record, state) in model["stages"]["free"].items():
        assert initial == state and initial in baseline[model["projection"][record]]
        assert "seal" in safe[initial] and "seal" in new_safe[state]
        transported[record] = new_safe[state]
    evidence = {name: {record: sorted(states) for record, states in cell.items()} for name, cell in cells.items()}
    return {**evidence, "free_receipt_transport": transported}


@cache
def trees(labels, tests, budget):
    if budget == 0:
        return labels
    smaller = trees(labels, tests, budget - 1)
    return labels + tuple((test, no, yes) for test in tests for no in smaller for yes in smaller)


def run(tree, tests, bits):
    while not isinstance(tree, str):
        test, no, yes = tree
        tree = yes if bits[tests.index(test)] else no
    return tree


def depth(tree):
    return 0 if isinstance(tree, str) else 1 + max(depth(tree[1]), depth(tree[2]))


def tree_models():
    results = {}
    for model in load("decision-trees.json")["models"]:
        labels, tests = tuple(model["worlds"]), tuple(model["tests"])
        obs = model["observations"]
        assert set(obs) == set(labels)
        assert all(len(row) == len(tests) and set(row) <= {0, 1} for row in obs.values())
        assert len({tuple(obs[w]) for w in labels}) == len(labels)

        def identifies(tree):
            return all(run(tree, tests, obs[w]) == w for w in labels)

        witness = model["identification_tree"]
        budget = model["expected_depth"]
        assert depth(witness) == budget and identifies(witness)
        counts = [sum(identifies(tree) for tree in trees(labels, tests, k)) for k in range(budget + 1)]
        assert counts == [0] * budget + [counts[-1]] and counts[-1] > 0
        info = {"enumerated": [len(trees(labels, tests, k)) for k in range(budget + 1)],
                "identifying": counts, "min_adaptive": budget}
        if "expected_fixed_depth" in model:
            def works(indices):
                return len({tuple(obs[w][i] for i in indices) for w in labels}) == len(labels)

            fixed = next(k for k in range(len(tests) + 1)
                         if any(works(indices) for indices in combinations(range(len(tests)), k)))
            assert fixed == model["expected_fixed_depth"]
            info["min_fixed"] = fixed
        if goal := model.get("action_goal_at_leaves"):
            action_tree = goal["tree"]
            assert all(run(action_tree, tests, obs[w]) in goal["safe_actions"][w] for w in labels)
            info["action_depth"] = depth(action_tree)
        results[model["id"]] = info
    return results


def profile():
    model = load("observation-profile.json")
    joint = model["joint"]
    all_pairs = set(product((0, 1), repeat=2))
    assert set(joint) == {"same", "different"}
    for world, rows in joint.items():
        assert {tuple(row) for row in rows} == {pair for pair in all_pairs if (pair[0] == pair[1]) == (world == "same")}
    columns = {w: [sorted(set(column)) for column in zip(*joint[w], strict=True)] for w in model["worlds"]}
    assert all(row == columns[model["worlds"][0]] for row in columns.values())
    records = model["record_encoding"]

    def candidates(readings):
        assert all(tuple(row) in all_pairs for row in readings.values())
        return {d: [w for w in model["worlds"] if row in joint[w]] for d, row in readings.items()}

    compatible = candidates(records)
    assert compatible == model["expected_compatible"]
    flip_index = model["tests"].index(model["flip_test"])
    flipped = {d: [1 - bit if i == flip_index else bit for i, bit in enumerate(row)] for d, row in records.items()}
    flipped_compatible = candidates(flipped)
    assert flipped_compatible == model["expected_flipped_compatible"]
    for record in records:
        assert set(flipped_compatible[record]) == set(model["worlds"]) - set(compatible[record])
    missing = model["missing_readings"]
    fits = {"value-0": 0 in missing["possible_values"], "silent": missing["can_be_silent"],
            "not-run": True, "lost": True}
    assert fits == missing["expected_fits"]
    return {"columns": columns, "compatible": compatible, "flipped_readings": flipped,
            "flipped_compatible": flipped_compatible, "missing": fits}


def bounded_search():
    # Fixed labelled worlds/actions/tests. No permutation quotient or pruning.
    triples = []
    for nw, na in product(range(1, 4), repeat=2):
        total = gaps = 0
        for rows in product(range(1 << na), repeat=nw):
            total += 1
            if all(rows) and all(a & b for a, b in combinations(rows, 2)):
                if not any(all(row & (1 << a) for row in rows) for a in range(na)):
                    gaps += 1
        triples.append({"worlds": nw, "actions": na, "models": total, "pairwise_global_gaps": gaps})
    budgets = []
    for nw, nt in product(range(1, 4), range(1, 3)):
        total = gaps = 0
        for flat in product((0, 1), repeat=nw * nt):
            total += 1
            rows = [flat[i * nt:(i + 1) * nt] for i in range(nw)]
            if len(set(rows)) == nw and nw > 1 and all(len(set(column)) < nw for column in zip(*rows)):
                gaps += 1
        budgets.append({"worlds": nw, "tests": nt, "models": total, "pairwise_depth_one_gaps": gaps})
    assert [row["pairwise_global_gaps"] for row in triples] == [0] * 8 + [6]
    assert [row["pairwise_depth_one_gaps"] for row in budgets] == [0] * 5 + [24]
    return {"safe_set_matrices": triples, "boolean_observation_matrices": budgets}


def main():
    result = {"decisions": decisions(), "inspections": inspections(), "trees": tree_models(),
              "profile": profile(), "bounded_search": bounded_search(), "python": sys.version.split()[0]}
    path = TRACK / "evidence" / "witness-recheck.json"
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8", newline="\n")
    print("[PASS] Track C: decision, inspection, tree, and profile witnesses; two bounded searches")


if __name__ == "__main__":
    main()
