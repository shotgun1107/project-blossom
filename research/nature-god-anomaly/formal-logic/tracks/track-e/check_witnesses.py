"""Recompute Track E claims from typed finite domains and primitive relation tables."""

from copy import deepcopy
from hashlib import sha256
from itertools import product
import json
from pathlib import Path
import sys


TRACK = Path(__file__).resolve().parent
ACTOR = "operator"
AUTHORITY = "authority"
POWER = "gate-power"


def require(condition, description):
    if not condition:
        raise ValueError(description)


def load(name):
    raw = (TRACK / "witnesses" / f"{name}.json").read_bytes()
    require(not raw.startswith(b"\xef\xbb\xbf") and b"\r" not in raw, name)
    return json.loads(raw.decode("utf-8")), sha256(raw).hexdigest()


def relation(data, key, *domains):
    rows = [tuple(row) for row in data[key]]
    require(len(rows) == len(set(rows)), f"{key}: duplicate tuple")
    require(all(len(row) == len(domains) and
                all(value in domain for value, domain in zip(row, domains))
                for row in rows), f"{key}: ill-sorted tuple")
    return set(rows)


def audit_reference(data):
    contexts, names, objects, kinds = (data[key] for key in
                                       ("contexts", "names", "objects", "kinds"))
    lit = relation(data, "licensed", contexts, names)
    extension = relation(data, "extension", contexts, names, objects)
    reference = relation(data, "reference", contexts, names, objects)
    dep = relation(data, "dependence", kinds, objects, objects)
    member = relation(data, "membership", objects, objects)
    c, k = contexts[0], "grounding"

    def refer(name):
        return {x for ctx, n, x in reference if ctx == c and n == name}

    def ext(name):
        return {x for ctx, n, x in extension if ctx == c and n == name}

    def unique_common_referent(left, right):
        targets = refer(left)
        if len(targets) == 1 and targets == refer(right):
            return next(iter(targets))
        return None

    def unique_coref(left, right):
        return unique_common_referent(left, right) is not None

    def named_ground(left, right):
        refs = list(product(refer(left), refer(right)))
        return len(refs) == 1 and (k, *refs[0]) in dep

    def conflict(left, right, *, fixed_target=None):
        target = unique_common_referent(left, right)
        aligned = target is not None and (fixed_target is None or target == fixed_target)
        has_ground = named_ground(left, right)
        # A local test is inapplicable until both names uniquely refer to its target.
        local_no_self = (k, target, target) not in dep if aligned else None
        return aligned, has_ground, local_no_self

    def globally_irreflexive(kind):
        return all((kind, x, x) not in dep for x in objects)

    require((c, "EmptyConcept") in lit and (c, "FailedName") not in lit,
            "a licensed empty term and an unlicensed failed name")
    require(ext("EmptyConcept") == ext("FailedName") == set() and
            refer("EmptyConcept") == refer("FailedName") == set() and
            not refer("EmptyConcept") & refer("FailedName"), "empty is not shared reference")
    reference.clear()
    require(ext("Poly") == set(objects) and not refer("Poly"),
            "nonempty descriptive extension with failed reference")
    reference.update(map(tuple, data["reference"]))
    require(len(refer("Poly")) == 2 and bool(refer("Nature") & refer("Poly")) and
            not unique_coref("Nature", "Poly"), "overlap without unique identity")
    require(unique_coref("Nature", "God") and named_ground("Nature", "Ground"),
            "unique identity with a numerically different ground")
    require(globally_irreflexive(k), "irreflexive compatible example")

    require(all(named_ground(n, "Ground") for n in ("Nature", "God", "Alias")),
            "C-3: substitution of a co-referring dependent")
    require(all(not named_ground("Ground", n) for n in ("Nature", "God", "Alias")),
            "C-3: substitution of a co-referring ground")
    dep.add((k, "supporter", "whole"))
    require(all(named_ground("Ground", n) for n in ("Nature", "God", "Alias")),
            "C-3: co-referring grounds preserve a positive verdict as well")
    dep.remove((k, "supporter", "whole"))
    require(not named_ground("Ground", "Ground") and named_ground("Alias", "Ground"),
            "C-3: replacement by a distinctly referring name can change the result")
    # Hold the labels fixed and change the referent.
    reference.remove((c, "Alias", "whole"))
    reference.add((c, "Alias", "supporter"))
    require(not unique_coref("Nature", "Alias") and not named_ground("Alias", "Ground"),
            "C-3: same name with a new referent")
    reference.clear()
    reference.update(map(tuple, data["reference"]))

    require(conflict("Nature", "Ground") == (False, True, None) and globally_irreflexive(k),
            "C-2: drop identity while retaining dependence and irreflexivity")
    require(conflict("Nature", "God") == (True, False, True), "C-2: drop dependence edge")
    dep.add((k, "whole", "whole"))
    require(conflict("Nature", "God") == (True, True, False) and not globally_irreflexive(k),
            "C-2: allow self-dependence")
    dep.remove((k, "whole", "whole"))
    dep.add(("other", "whole", "whole"))
    require(conflict("Nature", "God") == (True, False, True) and
            globally_irreflexive(k) and not globally_irreflexive("other"),
            "a different kind's self-edge does not affect grounding")
    dep.add((k, "supporter", "supporter"))
    require(conflict("Nature", "God") == (True, False, True) and
            named_ground("Nature", "Ground") and not globally_irreflexive(k),
            "local ban survives a self-edge elsewhere in the same kind")

    def grounding_snapshot():
        def verdict(fixed_target=None):
            aligned, edge, local = conflict("Nature", "God", fixed_target=fixed_target)
            return {"aligned": aligned, "named_ground": edge, "local_no_self": local}

        return {
            "dynamic": verdict(),
            "fixed_whole": verdict("whole"),
            "fixed_supporter": verdict("supporter"),
            "global_irreflexivity": {kind: globally_irreflexive(kind) for kind in kinds},
        }

    # E1: move the names in both directions while holding the sole grounding edge fixed.
    original_dep = dep.copy()
    dep.clear()
    dep.add((k, "supporter", "supporter"))
    before = grounding_snapshot()
    for name in ("Nature", "God"):
        reference.remove((c, name, "whole"))
        reference.add((c, name, "supporter"))
    moved = grounding_snapshot()
    for name in ("Nature", "God"):
        reference.remove((c, name, "supporter"))
        reference.add((c, name, "whole"))
    restored = grounding_snapshot()
    require(moved["dynamic"] == {"aligned": True, "named_ground": True, "local_no_self": False},
            "E1: moving both names to supporter finds supporter self-dependence")
    require(moved["fixed_whole"] == {"aligned": False, "named_ground": True, "local_no_self": None}
            and moved["fixed_supporter"] == moved["dynamic"],
            "E1: a fixed local test requires both names to refer to that target")
    require(restored == before and
            restored["dynamic"] == {"aligned": True, "named_ground": False, "local_no_self": True}
            and restored["fixed_whole"] == restored["dynamic"] and
            restored["fixed_supporter"]["local_no_self"] is None,
            "E1: moving both names back restores the local ban at whole")
    require(moved["global_irreflexivity"] == restored["global_irreflexivity"] ==
            {k: False, "other": True}, "E1: the global ban depends only on each kind's relation")
    dep.clear()
    dep.update(original_dep)

    reference.add((c, "God", "supporter"))
    require(bool(refer("Nature") & refer("God")) and
            conflict("Nature", "God") == conflict("Nature", "God", fixed_target="whole")
            == (False, False, None),
            "C-2: drop uniqueness while retaining shared reference")
    reference.remove((c, "God", "supporter"))
    reference.remove((c, "God", "whole"))
    require(not refer("Nature") & refer("God") and
            conflict("Nature", "God") == conflict("Nature", "God", fixed_target="whole")
            == (False, False, None),
            "C-2: remove the actual referent")
    require(all((x, "whole") in member for x in objects) and
            (("supporter", "whole") in member), "different ground lies within totality")
    member.remove(("supporter", "whole"))
    require(("supporter", "whole") not in member and
            not all((x, "whole") in member for x in objects),
            "C-2: nonmember realized when totality drops")
    member.remove(("whole", "whole"))
    require(("whole", "whole") not in member, "self can fail membership in an unconstrained relation")

    counts = {"assignments": 0, "outside_reading_pairs": {}, "identity_ground_total": 0,
              "e1_reference_moves": {"whole_to_supporter": moved, "supporter_to_whole": restored}}
    pairs = list(product(objects, repeat=2))
    for n, g, h in product(objects, repeat=3):
        for flags in product((False, True), repeat=len(pairs)):
            mem = {pair for pair, bit in zip(pairs, flags) if bit}
            outside = f"{int(n != h)}/{int((h, n) not in mem)}"
            counts["outside_reading_pairs"][outside] = counts["outside_reading_pairs"].get(outside, 0) + 1
            for edge_flags in product((False, True), repeat=len(pairs)):
                edges = {pair for pair, bit in zip(pairs, edge_flags) if bit}
                counts["assignments"] += 1
                if n == g and n != h and (n, h) in edges and all((x, n) in mem for x in objects):
                    counts["identity_ground_total"] += 1
                require(not (n == g and (n, g) in edges and (n, n) not in edges),
                        "local contradiction")
                require(not (all((x, n) in mem for x in objects) and (h, n) not in mem),
                        "totality contradiction")
    require(len(counts["outside_reading_pairs"]) == 4 and counts["identity_ground_total"] > 0,
            "realize both meanings independently")
    return counts


class Execution:
    def __init__(self, data):
        self.rows = data["runs"]
        self.r = data["designated_run"]
        subjects, powers, actions, norms, decisions, backgrounds, choices, outcomes = (
            data[key] for key in ("subjects", "powers", "actions", "norms", "decisions",
                                  "backgrounds", "choices", "outcomes"))
        domains = (self.rows, subjects, powers)
        self.support = {key: relation(data, key, *domains)
                        for key in ("grant", "enable", "possess", "exercise")}
        self.access = {key: relation(data, f"{key}_access", self.rows, self.rows)
                       for key in ("grant", "enable", "alt")}
        choice_rows = relation(data, "choice", self.rows, subjects, choices)
        self.choice = {(r, a): value for r, a, value in choice_rows}
        require(len(choice_rows) == len(self.choice) ==
                len(self.rows) * len(subjects), "choice must be total and single-valued")
        for row in self.rows.values():
            require(type(row["feasible"]) is bool and row["decision"] in decisions and
                    row["background"] in backgrounds and row["outcome"] in outcomes,
                    "ill-sorted run field")
        self.behavior = {key: relation(data, key, self.rows, subjects, actions)
                         for key in ("own_reasons", "intentional", "decides", "permits")}
        self.responsibility = relation(data, "responsibility", self.rows, subjects, actions, norms)

    def comparisons(self, layer, r, actor=ACTOR, power=POWER):
        source = self.rows[r]
        found = set()
        for s, target in self.rows.items():
            if not (source["feasible"] and target["feasible"] and
                    target["background"] == source["background"]):
                continue
            if (r, s) not in self.access[layer] and not (layer == "alt" and r == s):
                continue
            before, after = (r, actor, power), (s, actor, power)
            grant, enable, possess = (self.support[key] for key in ("grant", "enable", "possess"))
            if layer == "alt":
                qualifies = target["decision"] == source["decision"]
            elif layer == "grant":
                qualifies = before in grant and after not in grant and (
                    (before in enable) == (after in enable))
            else:
                qualifies = (before in grant and after in grant and before in possess and
                             after in possess and before in enable and after not in enable)
            if qualifies:
                found.add(s)
        return found

    def dependent(self, layer, r, actor=ACTOR, power=POWER, *, universal=True):
        prop = self.support[{"grant": "possess", "enable": "exercise"}[layer]]
        loss = [(s, actor, power) not in prop for s in self.comparisons(layer, r, actor, power)]
        return (r, actor, power) in prop and bool(loss) and (all(loss) if universal else any(loss))

    def fixed(self, r, *, outcome=True, actor=ACTOR):
        rows = self.comparisons("alt", r)
        read = (lambda s: self.rows[s]["outcome"]) if outcome else (lambda s: self.choice[s, actor])
        return r in rows and all(read(s) == read(r) for s in rows)

    def changed_choices(self, r, actor=ACTOR, *, access=None):
        targets = self.comparisons("alt", r) if access is None else access
        return {s for s in targets if self.choice[s, actor] != self.choice[r, actor]}

    def supports_suffice(self, subjects, powers):
        return all(
            not (self.dependent("grant", r, a, p) and self.dependent("enable", r, a, p)) or
            self.fixed(r)
            for r, a, p in product(self.rows, subjects, powers)
        )


def audit_execution(data):
    execution = Execution(data)
    r = execution.r
    g, = execution.comparisons("grant", r)
    e, = execution.comparisons("enable", r)
    s, = execution.comparisons("alt", r) - {r}
    require(len({r, g, e, s}) == 4 and
            all(execution.dependent(layer, r) for layer in ("grant", "enable")) and
            all((s, ACTOR, POWER) in execution.support[prop] for prop in ("possess", "exercise")) and
            not execution.supports_suffice(data["subjects"], data["powers"]), "supported fork")

    pos = deepcopy(data)
    pos["runs"][s]["outcome"] = pos["runs"][r]["outcome"]
    positive = Execution(pos)
    require(positive.supports_suffice(pos["subjects"], pos["powers"]) and
            all(positive.dependent(layer, r) for layer in ("grant", "enable")) and
            positive.fixed(r) and not positive.fixed(r, outcome=False) and
            positive.rows[g]["outcome"] != positive.rows[r]["outcome"], "positive, nonconstant control")

    choice_fixed = deepcopy(data)
    for row in choice_fixed["choice"]:
        if row[:2] == [s, ACTOR]:
            row[2] = execution.choice[r, ACTOR]
    fixed = Execution(choice_fixed)
    require(fixed.fixed(r, outcome=False) and not fixed.fixed(r),
            "same choice with different outcome")

    codes = {name: f"renamed-{i}" for i, name in enumerate(reversed(data["runs"]))}
    renamed = deepcopy(data)
    renamed["runs"] = {codes[name]: row for name, row in renamed["runs"].items()}
    renamed["designated_run"] = codes[r]
    for key in ("grant_access", "enable_access", "alt_access"):
        renamed[key] = [[codes[x], codes[y]] for x, y in renamed[key]]
    for key in ("grant", "enable", "possess", "exercise", "choice",
                "own_reasons", "intentional", "decides", "permits", "responsibility"):
        renamed[key] = [[codes[row[0]], *row[1:]] for row in renamed[key]]
    recoded = Execution(renamed)
    for layer in ("grant", "enable", "alt"):
        require({codes[x] for x in execution.comparisons(layer, r)} ==
                recoded.comparisons(layer, codes[r]), "C-3: relabeling execution IDs")
    require(recoded.changed_choices(codes[r]) == {codes[s]} and not recoded.fixed(codes[r]),
            "C-3: choice and outcome stable under relabeling")

    deletion_checks = []
    for layer, target, prop in (("grant", g, "possess"), ("enable", e, "exercise")):
        other = "enable" if layer == "grant" else "grant"
        alternate = deepcopy(data)
        alternate[f"{layer}_access"] = []
        without_edge = Execution(alternate)
        require(not without_edge.dependent(layer, r) and without_edge.dependent(other, r),
                f"C-2: required nonempty {layer} access independently")
        deletion_checks.append(f"{layer}_access")
        alternate = deepcopy(data)
        alternate["runs"][target]["feasible"] = False
        require(not Execution(alternate).dependent(layer, r),
                f"C-2: realizability of {layer} removal")
        deletion_checks.append(f"{layer}_feasibility")
        alternate = deepcopy(data)
        alternate[prop].remove([r, ACTOR, POWER])
        require(not Execution(alternate).dependent(layer, r), f"C-2: actual {prop}")
        deletion_checks.append(f"actual_{prop}")
        alternate = deepcopy(data)
        alternate[layer].remove([r, ACTOR, POWER])
        require(not Execution(alternate).dependent(layer, r), f"C-2: actual {layer} support")
        deletion_checks.append(f"actual_{layer}_support")
        alternate = deepcopy(data)
        alternate[layer].append([target, ACTOR, POWER])
        require(not Execution(alternate).dependent(layer, r), f"C-2: removed {layer} really is off")
        deletion_checks.append(f"removed_{layer}")
        alternate = deepcopy(data)
        alternate["backgrounds"].append("different storm")
        alternate["runs"][target]["background"] = "different storm"
        require(not Execution(alternate).dependent(layer, r), f"C-2: {layer} comparison background")
        deletion_checks.append(f"{layer}_background")

        # Duplicate a qualified comparison, then make the duplicated target retain the tested power.
        duplicate = deepcopy(data)
        duplicate["runs"]["second trial"] = deepcopy(data["runs"][target])
        for key in ("grant", "enable", "possess", "exercise", "choice"):
            duplicate[key].extend(["second trial", *row[1:]] for row in data[key] if row[0] == target)
        duplicate[f"{layer}_access"].append([r, "second trial"])
        duplicate[prop].append(["second trial", ACTOR, POWER])
        mixed = Execution(duplicate)
        require(mixed.comparisons(layer, r) == {target, "second trial"} and
                mixed.dependent(layer, r, universal=False) and not mixed.dependent(layer, r),
                f"C-2: all vs some {layer} contrasts")
        deletion_checks.append(f"universal_{layer}")

    for key, target, layer in (("enable", g, "grant"), ("grant", e, "enable"),
                               ("possess", e, "enable")):
        alternate = deepcopy(data)
        alternate[key].remove([target, ACTOR, POWER])
        require(not Execution(alternate).dependent(layer, r),
                f"C-2: {key} preserved in {layer} comparison")
        deletion_checks.append(f"{layer}_preserved_{key}")

    for field, domain, value in (("decision", "decisions", "withhold"),
                                 ("background", "backgrounds", "different storm")):
        alternate = deepcopy(data)
        alternate[domain].append(value)
        alternate["runs"][s][field] = value
        changed = Execution(alternate)
        require(changed.access["alt"] == execution.access["alt"] and
                changed.comparisons("alt", r) == {r} and changed.fixed(r) and changed.fixed(r, outcome=False),
                f"C-2: fixed {field} excludes branch")
        deletion_checks.append(f"same_{field}")

    restricted_data = deepcopy(data)
    restricted_data["alt_access"] = []
    restricted = Execution(restricted_data)
    require(restricted.comparisons("alt", r) == {r} and restricted.fixed(r) and
            restricted.fixed(r, outcome=False) and restricted.changed_choices(r, access={r, s}) == {s},
            "C-2: fix ambient reachability independently")
    deletion_checks.append("same_access")
    infeasible_alternative = deepcopy(data)
    infeasible_alternative["runs"][s]["feasible"] = False
    actual_only = Execution(infeasible_alternative)
    require(actual_only.comparisons("alt", r) == {r} and actual_only.fixed(r) and
            actual_only.fixed(r, outcome=False), "C-2: alternative must be feasible")
    deletion_checks.append("alternative_run")
    infeasible = deepcopy(data)
    infeasible["runs"][r]["feasible"] = False
    empty = Execution(infeasible)
    require(empty.comparisons("alt", r) == set() and not empty.fixed(r) and
            not empty.fixed(r, outcome=False), "C-2: no vacuous fixed value for infeasible actuality")
    deletion_checks.append("actual_run")

    actor_act = (r, ACTOR, "open gate")
    authority_act = (r, AUTHORITY, "authorize opening")
    attributed = (*actor_act, "alternatives")
    require(actor_act in fixed.behavior["own_reasons"] & fixed.behavior["intentional"] and
            (*actor_act, "reasons") in fixed.responsibility and attributed not in fixed.responsibility and
            not fixed.changed_choices(r), "same run, reasons rule and alternative rule")
    require(authority_act in fixed.behavior["permits"] and authority_act not in fixed.behavior["decides"] and
            (*authority_act, "authority") in fixed.responsibility and
            (r, ACTOR, "authorize opening", "authority") not in fixed.responsibility,
            "attribution to the permitting authority")
    for field in ("own_reasons", "intentional"):
        alternate = deepcopy(choice_fixed)
        alternate[field].remove(list(actor_act))
        changed = Execution(alternate)
        remaining = "intentional" if field == "own_reasons" else "own_reasons"
        require(actor_act in changed.behavior[remaining] and
                actor_act not in changed.behavior["own_reasons"] & changed.behavior["intentional"],
                f"C-2: independent {field} condition")
        deletion_checks.append(field)
    for model, retain_attribution, access, expect_rule in (
        (fixed, False, None, True),
        (fixed, True, None, False),
        (positive, True, None, True),
        (restricted, True, {r, s}, True),
        (restricted, True, {r}, False),
    ):
        attributions = set(model.responsibility)
        if retain_attribution:
            attributions.add(attributed)
        alternatives = model.changed_choices(r, access=access)
        require(((attributed not in attributions) or bool(alternatives)) == expect_rule,
                "C-2: changing the responsibility claim or its norm scope")
    deletion_checks.extend(["alternative_norm", "fixed_choice", "claim_under_same_norm"])

    pattern_counts = {}
    for admit, same_decree, same_background, different_choice, different_outcome in product((False, True), repeat=5):
        candidate = deepcopy(data)
        candidate["decisions"].append("withhold")
        candidate["backgrounds"].append("different storm")
        candidate["alt_access"] = [[r, s]] if admit else []
        candidate["runs"][s]["decision"] = data["decisions"][0] if same_decree else "withhold"
        candidate["runs"][s]["background"] = data["backgrounds"][0] if same_background else "different storm"
        candidate["runs"][s]["outcome"] = data["outcomes"][int(different_outcome)]
        for row in candidate["choice"]:
            if row[:2] == [s, ACTOR]:
                row[2] = data["choices"][int(different_choice)]
        model = Execution(candidate)
        require(all(model.dependent(layer, r) for layer in ("grant", "enable")),
                "all enumerated branches preserve both support tests")
        key = f"{int(model.fixed(r, outcome=False))}/{int(model.fixed(r))}"
        pattern_counts[key] = pattern_counts.get(key, 0) + 1
    require(len(pattern_counts) == 4, "all choice/outcome fixation pairs realized")
    return {"alternative_assignments": sum(pattern_counts.values()),
            "fixed_choice_outcome_pairs": pattern_counts, "single_attacks": deletion_checks}


def main():
    sys.stdout.reconfigure(encoding="utf-8", newline="\n")
    reference, reference_hash = load("reference")
    execution, execution_hash = load("execution")
    print(json.dumps({
        "status": "passed",
        "python_version": sys.version.split()[0],
        "command": "python -B check_witnesses.py",
        "witness_sha256": {"reference.json": reference_hash, "execution.json": execution_hash},
        "reference": audit_reference(reference),
        "execution": audit_execution(execution),
    }, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
