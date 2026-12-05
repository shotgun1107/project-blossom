"""Recompute witness claims in Python and check every finite relation entry in Lean."""
from __future__ import annotations

import argparse
import hashlib
from itertools import combinations, product
import json
import math
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys

TRACK = Path(__file__).resolve().parent
EVIDENCE = TRACK / "evidence"


def rows(model, name):
    return {tuple(row) for row in model["relations"][name]["true_tuples"]}


def fiber(model, name, *args):
    return {row[-1] for row in rows(model, name) if row[:-1] == args}


def objects(model):
    return range(model["sorts"]["X"])


def origin(model, x):
    return fiber(model, "Orig", x)


def observation(model, x, domain=None):
    if domain is None:
        domain = range(model["sorts"]["I"])
    return tuple(frozenset(fiber(model, "Obs", i, x)) for i in domain)


def overlaps(sets):
    return [bool(sets[a] & sets[b]) for a, b in ((0, 1), (1, 2), (0, 2))]


def check_chain(models, _):
    chain, tri, empty = (models[k] for k in ("chain", "triangle", "empty"))
    origins = [origin(chain, x) for x in objects(chain)]
    labels = [fiber(chain, "Lab", 0, x) for x in objects(chain)]
    all_origins = [origin(tri, x) for x in objects(tri)]
    a, b = origin(empty, 0), origin(empty, 1)
    return {
        "origin_links": overlaps(origins), "label_links": overlaps(labels),
        "chain_equal": origins[0] == origins[1],
        "chain_disjoint": origins[0].isdisjoint(origins[1]),
        "triangle_all_pairs_share": all(overlaps(all_origins)),
        "triangle_common": sorted(set.intersection(*all_origins)),
        "empty_equal": a == b, "empty_disjoint": a.isdisjoint(b), "empty_share": bool(a & b),
    }


def check_layers(models, _):
    order = ["origin", "property", "observation", "classification"]
    matrix = {
        name: [
            origin(model, 0) == origin(model, 1),
            fiber(model, "Has", 0) == fiber(model, "Has", 1),
            observation(model, 0) == observation(model, 1),
            fiber(model, "Lab", 0, 0) == fiber(model, "Lab", 0, 1),
        ]
        for name, model in models.items() if name != "faithful"
    }
    calibrated = {name.removeprefix("calibrated_"): matrix.pop(name)
                  for name in models if name.startswith("calibrated_")}

    def nonimplications(vectors):
        return sum(
            any(row[a] and not row[b] for row in vectors.values())
            for a, b in product(range(4), repeat=2) if a != b
        )

    def faithful(model):
        return all(
            (int(p) in fiber(model, "Has", x)) == (y in fiber(model, "Obs", i, x))
            for p, (i, y) in model["probe"].items() for x in objects(model)
        )

    model = models["faithful"]
    return {
        "layer_order": order, "truth_vectors": matrix, "directed_nonimplications": nonimplications(matrix),
        "calibrated_truth_vectors": calibrated,
        "calibrated_directed_nonimplications": nonimplications(calibrated),
        "calibrated_all_probes_faithful": all(faithful(models["calibrated_" + name])
                                             for name in calibrated),
        "faithful_distinguishes": faithful(model) and observation(model, 0) != observation(model, 1)
        and fiber(model, "Has", 0) != fiber(model, "Has", 1),
        "faithful_agrees": faithful(models["none"]) and all(matrix["none"]),
    }


def check_restriction(models, payload):
    model, sample = models["restricted"], models["sample"]
    first, second = fiber(sample, "Obs", 0, 0), fiber(sample, "Obs", 0, 1)
    equal = {
        k + "_equal": observation(model, 0, domain) == observation(model, 1, domain)
        for k, domain in payload["test_domains"].items()
    }
    return {
        **equal, "shared_samples": sorted(first & second),
        "only_first": sorted(first - second), "only_second": sorted(second - first),
    }


def check_count(models, _):
    return {
        name: [
            model["sorts"]["O"] > model["sorts"]["Y"],
            len({observation(model, x) for x in objects(model)}),
            sorted(set.union(*(origin(model, x) for x in objects(model)))),
            sum(
                observation(model, x) == observation(model, z) and origin(model, x) != origin(model, z)
                for x, z in combinations(objects(model), 2)
            ),
        ]
        for name, model in models.items()
    }


def check_joint(models, _):
    model = models["joint"]
    traces = [fiber(model, "Trace", x) for x in objects(model)]
    projected = {
        (i, x, int(model["words"][t][i]))
        for i in range(model["sorts"]["I"]) for x in objects(model) for t in traces[x]
    }
    return {
        "marginals_equal": observation(model, 0) == observation(model, 1),
        "marginals_match_projection": projected == rows(model, "Obs"),
        "sequential_realization_matches_traces": rows(model, "Step2") == {
            (x, *map(int, model["words"][t])) for x in objects(model) for t in traces[x]
        },
        "trace_sets_disjoint": traces[0].isdisjoint(traces[1]),
        "trace_sets_exhaustive": set.union(*traces) == set(range(model["sorts"]["T"])),
    }


def check_color(models, _):
    model = models["cycle"]
    vertices = list(objects(model))
    origins = [origin(model, x) for x in vertices]
    edges = {(x, z) for x, z in combinations(vertices, 2)
             if origins[x] and origins[z] and origins[x].isdisjoint(origins[z])}

    def proper(assignment):
        return all(assignment[x] != assignment[z] for x, z in edges)

    assigned = tuple(next(iter(fiber(model, "Color3", x))) for x in vertices)
    result = {
        "edges": [list(e) for e in sorted(edges)],
        "max_clique": max(len(xs) for size in range(len(vertices) + 1)
                          for xs in combinations(vertices, size)
                          if all(e in edges for e in combinations(xs, 2))),
        "named_coloring_proper": proper(assigned),
        "fixed_palette_collisions": len(edges),
    }
    for colors, word in ((2, "two"), (3, "three")):
        assignments = list(product(range(colors), repeat=len(vertices)))
        result[word + "_color_assignments"] = len(assignments)
        result[word + "_colorings"] = sum(map(proper, assignments))
    return result


def check_separation(models, _):
    sep, majority = models["sep"], models["majority"]
    tests = range(sep["sorts"]["I"])
    pairs = [(x, z) for x, z in combinations(objects(sep), 2) if origin(sep, x) != origin(sep, z)]
    selections = [s for k in range(len(tests) + 1) for s in combinations(tests, k)]

    def missed(selection):
        return [[x, z] for x, z in pairs
                if observation(sep, x, selection) == observation(sep, z, selection)]

    good = [s for s in selections if not missed(s)]
    smallest = [s for s in good if len(s) == len(good[0])]
    selected = smallest[0]
    counts = rows(majority, "Error")
    labels = rows(majority, "Lab")
    words = majority["words"]
    codewords = majority["codewords"]
    within_one = [(o, word) for o, word, e in counts if e <= 1]
    consistent = (
        counts == {(o, w, sum(a != b for a, b in zip(code, word, strict=True)))
                   for o, code in enumerate(codewords) for w, word in enumerate(words)}
        and labels == {(w, int(word.count("1") >= 2)) for w, word in enumerate(words)}
    )
    return {
        "test_subsets": len(selections), "successful_subsets": [list(s) for s in good],
        "minimum": [list(s) for s in smallest],
        "removal_pairs": {str(i): missed(tuple(j for j in selected if i != j)) for i in selected},
        "readings_at_radius_one": len(within_one),
        "radius_one_correct": all((word, o) in labels for o, word in within_one),
        "two_error_collision": [6, 7] if {(0, 6, 2), (1, 7, 0)} <= counts
        and {(6, 1), (7, 1)} <= labels else None,
        "shared_word_at_radius_two": 6 if {(0, 6, 2), (1, 6, 1)} <= counts else None,
        "majority_matches_word_table": consistent,
    }


def check_interface(models, _):
    results, factors = {}, {}
    for name, model in models.items():
        if "Lab" in model["relations"]:
            cohort = sorted(x for k, x, b in rows(model, "Lab") if (k, b) == (0, 0))
            realized = [origin(model, x) for x in cohort]
            results[name] = [
                bool(realized and set.intersection(*realized)),
                any(a and b and a.isdisjoint(b) for a, b in combinations(realized, 2)),
            ]
        if "states" in model:
            states = model["states"]
            zsize, xsize = model["sorts"]["Z"], model["sorts"]["X"]
            valid = len(states) == xsize and all(0 <= z < zsize for z in states)
            if "State" in model["relations"]:
                valid = valid and rows(model, "State") == set(enumerate(states))
            expanded = {
                (i, x, y) for i, z, y in rows(model, "ObsZ") for x in objects(model) if states[x] == z
            }
            factors[name] = [zsize, xsize, valid and zsize < xsize and expanded == rows(model, "Obs")]
    nc = models["nonconstant"]
    no_interface = models["without_interface"]
    # Every distinct profile needs a distinct state, since each state has a fixed readout.
    num_distinct = len({observation(no_interface, x) for x in objects(no_interface)})
    return {"class_results": results, "factorizations": factors,
            "nonconstant_profiles": len({observation(nc, x) for x in objects(nc)}),
            "strict_interface_impossible": num_distinct == no_interface["sorts"]["X"]}


def check_resolution(models, _):
    model = models["pedigree"]
    parents = rows(model, "Parent")
    ancestors = rows(model, "Ancestor2")
    return {
        "parents_disjoint": fiber(model, "Parent", 0).isdisjoint(fiber(model, "Parent", 1)),
        "two_step_common": sorted(fiber(model, "Ancestor2", 0) & fiber(model, "Ancestor2", 1)),
        "coarsened_common": sorted(fiber(model, "Coarse", 0) & fiber(model, "Coarse", 1)),
        "ancestor_table_matches_composition": ancestors == {(x, z) for x, y in parents
                                                             for y2, z in parents if y == y2},
    }


def component_choices(m, mode):
    if mode == "deterministic":
        return [(y,) for y in range(m)]
    return [choice for k in range(int(mode == "nonempty"), m + 1)
            for choice in combinations(range(m), k)]


def check_capacity(models, payload):
    counts, full = [], True
    for case in payload["sharp_models"]:
        sizes = case["sizes"]
        bounds = []
        for mode in ("deterministic", "relational", "nonempty"):
            row = case["modes"][mode]
            choices = [component_choices(m, mode) for m in sizes]
            profiles = [tuple(map(tuple, p)) for p in row["profiles"]]
            bound = math.prod(map(len, choices))
            full = full and row["bound"] == len(profiles) == bound
            full = full and set(profiles) == set(product(*choices))
            full = full and row["origins"] == [[i, i] for i in range(bound)]
            bounds.append(bound)
        counts.append(bounds)
    strict, absent, overlap, same = (models[n] for n in
                                     ("over_capacity", "no_distinct", "overlap", "distinct_choices"))
    strict_overlap = models["overlap_strict"]
    serial_removed = models["without_serial"]
    return {
        "bound_vectors": counts,
        "strict_distinct_without_disjoint_collision":
            observation(strict_overlap, 0) == observation(strict_overlap, 1)
            and origin(strict_overlap, 0) != origin(strict_overlap, 1)
            and all(origin(strict_overlap, x) & origin(strict_overlap, z)
                    for x, z in product(objects(strict_overlap), repeat=2)),
        "drop_serial_exceeds_bound_without_collision":
            serial_removed["sorts"]["X"] > 2 ** serial_removed["sorts"]["Y"] - 1
            and not fiber(serial_removed, "Obs", 0, 0)
            and observation(serial_removed, 0) != observation(serial_removed, 1), "all_free_profiles_realized": full,
        "strict_collision_with_disjoint_origins": len(list(objects(strict))) > 1
        and observation(strict, 0) == observation(strict, 1)
        and bool(origin(strict, 0) and origin(strict, 1))
        and origin(strict, 0).isdisjoint(origin(strict, 1)),
        "distinct_set_premise_necessary_in_control": observation(absent, 0) == observation(absent, 1)
        and origin(absent, 0) == origin(absent, 1),
        "overlapping_sets_can_collide": observation(overlap, 0) == observation(overlap, 1)
        and origin(overlap, 0) != origin(overlap, 1) and bool(origin(overlap, 0) & origin(overlap, 1)),
        "different_chosen_roots_same_set": origin(same, 0) == origin(same, 1)
        and sorted(set(same["picked"])) == same["picked"]
        and all(o in origin(same, x) for x, o in enumerate(same["picked"])),
    }


CHECKS = {
    "capacity": check_capacity,
    "chain": check_chain,
    "color": check_color,
    "count": check_count,
    "interface": check_interface,
    "joint": check_joint,
    "layers": check_layers,
    "resolution": check_resolution,
    "restriction": check_restriction,
    "separation": check_separation,
}

def example(proposition, true_value=True):
    return f"example : {'(' if true_value else '¬ ('}{proposition}) := by decide"


def finite_examples(model):
    sorts = model["sorts"]
    units = set(model["units"])
    if any(sorts[s] != 1 for s in units):
        raise ValueError("Unit must have exactly one member")
    for name, rel in model["relations"].items():
        axes = rel["axes"]
        universe = set(product(*(range(sorts[s]) for s in axes)))
        true_rows = rows(model, name)
        if not true_rows <= universe or len(true_rows) != len(rel["true_tuples"]):
            raise ValueError(f"Malformed relation {name}")
        for row in sorted(universe):
            args = " ".join("()" if s in units else f"({i} : Fin {sorts[s]})"
                            for s, i in zip(axes, row, strict=True))
            yield example(f"{rel['lean_predicate']} {args}", row in true_rows)


def sharp_examples(payload):
    for case in payload.get("sharp_models", []):
        sizes = case["sizes"]
        for result in case["modes"].values():
            predicate, bound = result["lean_predicate"], result["bound"]
            yield example(f"capacity {result['lean_radices']} = {bound}")
            yield from (
                example(f"singletonOrig ({x} : Fin {bound}) ({z} : Fin {bound})", x == z)
                for x, z in product(range(bound), repeat=2)
            )
            for x, profile in enumerate(result["profiles"]):
                for i, m in enumerate(sizes):
                    for y in range(m):
                        yield example(f"{predicate} ⟨{i}, by decide⟩ ⟨{x}, by decide⟩ ⟨{y}, by decide⟩",
                                      y in profile[i])


def write(path, text):
    path.write_text(text, encoding="utf-8", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", action="store_true", help="refresh cross-check evidence in witness JSON")
    record = parser.parse_args().record
    EVIDENCE.mkdir(exist_ok=True)
    source = EVIDENCE / "WitnessCrosscheck.lean"
    code = ["import TrackA", "open TrackA", "set_option warningAsError true"]
    results = {}
    paths = sorted((TRACK / "witnesses").glob("*.json"))
    for path in paths:
        payload = json.loads(path.read_text(encoding="utf-8"))
        study = payload["study"]
        result = CHECKS[study](payload["models"], payload)
        if result != payload["expected"]:
            raise ValueError(f"{study} Python claims differ: {result!r}")
        examples = [line for m in payload["models"].values() for line in finite_examples(m)]
        examples.extend(sharp_examples(payload))
        code += ["", f"-- {study}", *examples]
        results[study] = {"python": result, "lean_row_and_bound_checks": len(examples)}
    if set(results) != CHECKS.keys() or len(paths) != len(results):
        raise RuntimeError("Missing or duplicated witness study")
    write(source, "\n".join(code) + "\n")
    lean_env = os.environ.copy()
    for key in ("TMP", "TEMP", "TMPDIR"):
        lean_env[key] = str(EVIDENCE)
    elan = Path.home() / ".elan" / "bin"
    lean_env["PATH"] = str(elan) + os.pathsep + lean_env.get("PATH", "")
    lake = shutil.which("lake", path=lean_env["PATH"])
    if lake is None:
        raise RuntimeError("Lake executable is unavailable")
    subprocess.run(["lake", "build"], executable=lake, cwd=TRACK / "lean", env=lean_env, check=True)
    cmd = ["lake", "env", "lean", str(source)]
    result = subprocess.run(cmd, executable=lake, cwd=TRACK / "lean", env=lean_env, text=True,
                            encoding="utf-8", errors="replace", capture_output=True)
    write(EVIDENCE / "witness-check.log", result.stdout + result.stderr)
    if result.returncode:
        print(result.stdout + result.stderr, file=sys.stderr)
        return result.returncode
    fingerprint = hashlib.sha256(source.read_bytes()).hexdigest()
    evidence = {
        "python_version": platform.python_version(), "lean_command": cmd,
        "lean_cwd": str(TRACK / "lean"), "lean_exit_code": result.returncode,
        "lean_crosscheck_sha256": fingerprint, "studies": results,
    }
    write(EVIDENCE / "witness-check.json", json.dumps(evidence, indent=2) + "\n")
    if record:
        for path in paths:
            payload = json.loads(path.read_text(encoding="utf-8"))
            payload["verification"] = {
                "python": "expected matches exhaustive recomputation of these finite tables",
                "lean": "kernel checked the positive and negative entries by decide",
                "lean_exit_code": result.returncode,
                "checked_rows_and_bounds": results[payload["study"]]["lean_row_and_bound_checks"],
                "crosscheck_sha256": fingerprint,
                "evidence": "../evidence/witness-check.json",
            }
            write(path, json.dumps(payload, indent=2) + "\n")
    print(f"[PASS] {len(paths)} Python studies, "
          f"{sum(r['lean_row_and_bound_checks'] for r in results.values())} Lean rows and bounds, exit 0.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
