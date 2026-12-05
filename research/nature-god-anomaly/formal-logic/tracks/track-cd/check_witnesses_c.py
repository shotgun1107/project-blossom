"""Recompute Track C witness tables from physical inputs and allowed actions."""
from copy import deepcopy
from itertools import product
from pathlib import Path
from time import perf_counter
import argparse
import hashlib
import json
import sys
import tracemalloc

ROOT = Path(__file__).resolve().parent
INPUT = ROOT / "witnesses"
STAGES = ["utterance", "signal", "action", "outcome", "record", "restart"]


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def read(name):
    return json.loads((INPUT / f"c-{name}.json").read_text(encoding="utf-8"))


def view(history, observer):
    return [step for step in history["entries"] if step["observer"] == observer]


def ordered(entries):
    clock = [(row["tick"], STAGES.index(row["stage"])) for row in entries]
    return clock == sorted(clock)


def restart(row, retain, reserve, cost, replenished, checkpoint):
    require(checkpoint <= row["tick"] and 0 <= cost <= reserve + replenished,
            "restart checkpoint or budget is not admissible")
    return {
        "time": checkpoint,
        "physical": row["physical"],
        "mechanism": row["mechanism"],
        "exogenous": row["exogenous"],
        "reserve": reserve + replenished - cost,
        "memory": row["reading"] if retain else {"kind": "lost"},
    }


def check_memory():
    d = read("memory")
    raw = d["histories"]
    require(all(row["observer"] == d["observer"] for row in raw), "unreadable memory input")
    counts = {}
    compatibility = {}
    for retain in (True, False):
        reached = [restart(row, retain, d["reserve"], d["cost"], d["replenished"],
                           d["checkpoint"]) for row in raw]
        keys = [json.dumps(state["memory"], sort_keys=True) for state in reached]
        distinct = sorted(set(keys))
        compatibility[str(retain)] = {
            key: sorted(s["mechanism"] for s, k in zip(reached, keys) if k == key)
            for key in distinct
        }
        counts[str(retain)] = 0
        actions = [row["action"] for row in d["finish"]]
        legal_goals = {(row["action"], row["mechanism"]) for row in d["finish"]}
        for assignment in product(actions, repeat=len(distinct)):
            policy = dict(zip(distinct, assignment))
            counts[str(retain)] += all(
                (policy[key], s["mechanism"]) in legal_goals
                for key, s in zip(keys, reached)
            )
    require(counts == {"True": 1, "False": 0}, "memory counterexample changed")
    row = raw[0]
    retained = lambda entry: restart(entry, True, d["reserve"], d["cost"], d["replenished"],
                                     d["checkpoint"])
    relabel = row | {"id": 999}
    flip = row | {"reading": row["reading"] | {"value": 1 - row["reading"]["value"]}}
    require(retained(row) == retained(relabel), "tracking ID contaminated the restart")
    require(retained(row)["memory"] != retained(flip)["memory"], "flipped bit was ignored")
    require(retained(row)["mechanism"] == retained(flip)["mechanism"], "flip changed mechanism")
    sequence = d["clock"]["action_by_phase"]
    clocked_keys = [(d["clock"]["key"], step) for step in range(len(sequence))]
    clockless_keys = [d["clock"]["key"]] * len(sequence)

    def matching_tables(keys):
        distinct = list(dict.fromkeys(keys))
        return sum([dict(zip(distinct, moves))[k] for k in keys] == sequence
                   for moves in product(set(sequence), repeat=len(distinct)))

    clocked, clockless = matching_tables(clocked_keys), matching_tables(clockless_keys)
    require(clocked > 0 and clockless == 0, "public clock contrast has changed")
    return {"winning_tables": counts, "compatible": compatibility,
            "id_relabel_invariant": True, "bit_flip_changes_current_memory": True,
            "clocked_wins": clocked, "clockless_wins": clockless}


def warning_harm(channel, raw):
    slot = {"surface": "form", "mediated": "action", "direct": "meaning"}[channel]
    return not raw[slot]


def receipt(test, step, observer, kind, value=None):
    event = {"test": test, "tick": step, "stage": "record", "observer": observer,
             "reading": {"kind": kind}}
    if kind == "received":
        event["reading"]["value"] = value
    return event


def decode_key(reading):
    return ("reading", reading["value"]) if reading["kind"] == "received" else ("unread",)


def joint_run(d, config, channel, decide_at, depth):
    observer = d["observer"]
    observed = warning_harm(channel, d["passive"])
    entries = [receipt("passive", 0, observer, "received", observed)]
    reserve = d["initial_reserve"]
    hurt = sealed = False
    first = decide_at[("initial",)]
    if depth < 1:
        return False, False, tuple(), tuple(entries)
    if first == "test" and config["enabled"] and config["cost"] <= reserve:
        reserve -= config["cost"]
        raw = warning_harm(channel, d["controlled"])
        hurt = raw and not config["screened"]
        kind = "received" if config["retained"] else "lost"
        entries.append(receipt("controlled", 1, observer, kind, raw))
    elif first == "seal" and d["seal_cost"] <= reserve:
        sealed = True
        reserve -= d["seal_cost"]
        entries.append(receipt("controlled", 1, observer, "notRun"))
    else:
        return False, False, tuple(), tuple(entries)
    second = decide_at[decode_key(entries[-1]["reading"])]
    prefix = ((first, entries[-1]["reading"]["kind"], entries[-1]["reading"].get("value")),)
    if depth < 2 or not second.startswith("answer_"):
        return False, False, prefix, tuple(entries)
    identifies = second == f"answer_{channel}"
    protects = not hurt and (sealed or d["seal_cost"] <= reserve)
    return identifies, protects, (*prefix, (second,)), tuple(entries)


def enumerate_joint(d, config, depth, extra_keys=(), extra_moves=()):
    keys = (("initial",), ("reading", False), ("reading", True), ("unread",), ("end",),
            *extra_keys)
    moves = (*d["actions"], *extra_moves)
    counts = {"identify": 0, "protect": 0, "both": 0}
    reached = set()
    for assignment in product(moves, repeat=len(keys)):
        policy = dict(zip(keys, assignment))
        flags = []
        for ch in d["candidate_channels"]:
            identified, safe, prefix, entries = joint_run(d, config, ch, policy, depth)
            require(ordered(entries), "unordered original trace")
            flags.append((identified, safe))
            reached.update((ch, prefix[:i]) for i in range(len(prefix) + 1))
        identifies = all(pair[0] for pair in flags)
        protects = all(pair[1] for pair in flags)
        counts["identify"] += identifies
        counts["protect"] += protects
        counts["both"] += identifies and protects
    return {"tables": len(moves) ** len(keys), "reachable_prefixes": len(reached), **counts}


def check_joint():
    d = read("joint")
    require([k for k, v in d["passive"].items() if v != d["controlled"][k]] == d["varied"],
            "the controlled trial changed a fixed input")
    passive = [warning_harm(ch, d["passive"]) for ch in d["candidate_channels"]]
    controlled = [warning_harm(ch, d["controlled"]) for ch in d["candidate_channels"]]
    require(passive == [False, False] and controlled == [False, True], "D raw support changed")
    cases = {config["name"]: enumerate_joint(d, config, 2) for config in d["cases"]}
    for name, outcome in cases.items():
        require(bool(outcome["both"]) == (name == "screened_free"), f"{name}: joint claim")
        require(bool(outcome["protect"]), f"{name}: no protection control")
        require(bool(outcome["identify"]) == (name in {"screened_free", "exposed_free",
                                                      "screened_paid"}), f"{name}: identification")

    observer = d["observer"]
    records = [receipt("passive", 0, observer, "received", passive[0]),
               receipt("controlled", 1, observer, "received", controlled[0])]
    record = {"id": 7, "entries": records}
    require(view(record, observer) == view(record | {"id": 8}, observer), "ID changes view")
    flipped = records[-1] | {"reading": {"kind": "received", "value": not controlled[0]}}
    require(decode_key(records[-1]["reading"]) != decode_key(flipped["reading"]), "bit not used")
    require(view({"entries": [*records[:-1], records[-1] | {"observer": "other"}]}, observer)
            == records[:-1], "observer is ignored")
    require(not ordered(records[::-1]), "order reversal is accepted")
    baseline = d["cases"][0]
    forward = {("initial",): "test", ("reading", True): "answer_direct"}
    reversed_moves = {("initial",): "answer_direct", ("reading", True): "test"}
    require(joint_run(d, baseline, "direct", forward, 2)[:2] == (True, True) and
            joint_run(d, baseline, "direct", reversed_moves, 2)[:2] == (False, False),
            "action reversal was not tested at the initial stage")
    distinct = [receipt("controlled", 1, observer, kind, False)["reading"]
                for kind in ("received", "lost", "silent", "notRun")]
    require(len({json.dumps(r, sort_keys=True) for r in distinct}) == 4,
            "four readings collapsed in transcript")

    nominal = d["diagnosis"]["nominal"]
    predicted = warning_harm(nominal["channel"], nominal["input"])
    diagnostics = {}
    for trial in d["diagnosis"]["alternative"]:
        physical = warning_harm(trial["channel"], trial["input"])
        logged = (not physical) if trial["invert"] else physical
        require(logged != predicted, "candidate does not explain the anomaly")
        diagnostics[trial["fault"]] = {"physical": physical, "logged": logged}
    require(len({v["logged"] for v in diagnostics.values()}) == 1, "original distinguishes faults")
    require(diagnostics["instrument"]["physical"] != diagnostics["mechanism"]["physical"]
            == diagnostics["interpretation"]["physical"], "calibration split changed")

    scale = {}
    base = d["cases"][0]
    profiles = [("base", 2, (), ()), ("horizon_plus_one", 3, (), ()),
                ("key_plus_one", 2, ("unused",), ()), ("move_plus_one", 2, (), ("unused",))]
    for name, depth, extra_keys, extra_moves in profiles:
        tracemalloc.start()
        started = perf_counter()
        counts = enumerate_joint(d, base, depth, extra_keys, extra_moves)
        elapsed = perf_counter() - started
        _, peak = tracemalloc.get_traced_memory()
        tracemalloc.stop()
        scale[name] = counts | {"seconds": elapsed, "python_peak_bytes": peak}
    return {"passive": passive, "controlled": controlled, "cases": cases,
            "diagnosis": diagnostics, "scale": scale,
            "sensitivity": ["tracking_id_invariant", "raw_bit_changes_key", "observer",
                            "record_order", "action_order", "distinct_raw_reading_kinds"]}


def wins(states, initial, horizon, pick):
    def from_state(s, depth):
        row = states[s]
        if row["harm"] or row["reserve"] < 0:
            return False
        if depth == 0 or row["stop"]:
            return row["goal"]
        move = pick(row["key"], depth)
        out = row["out"].get(move, [])
        return move in row["available"] and bool(out) and all(
            from_state(u, depth - 1) for u in out)
    return bool(initial) and all(from_state(s, horizon) for s in initial)


def transfer_premises(d):
    relation = {tuple(pair) for pair in d["relation"]}
    old, new = d["old"], d["new"]
    old_initial, new_initial = d["old_initial"], d["new_initial"]
    holds = {name: True for name in ("observe", "stop", "available", "progress", "back",
                                     "harm", "budget", "goal")}
    holds["realized"] = bool(new_initial)
    holds["initial"] = all(any((s, u) in relation for s in old_initial) for u in new_initial)
    for s, u in relation:
        a, b = old[s], new[u]
        holds["observe"] &= d["keys"][b["key"]] == a["key"]
        holds["stop"] &= a["stop"] == b["stop"]
        holds["available"] &= set(a["available"]) <= set(b["available"])
        holds["harm"] &= a["harm"] or not b["harm"]
        holds["budget"] &= a["reserve"] < 0 or b["reserve"] >= 0
        holds["goal"] &= not a["goal"] or b["goal"]
        for move in a["out"].keys() | b["out"].keys():
            left, right = a["out"].get(move, []), b["out"].get(move, [])
            holds["progress"] &= not left or bool(right)
            holds["back"] &= all(any((r, v) in relation for r in left) for v in right)
    return holds


def mutate(d, path, value):
    result = deepcopy(d)
    part = result
    for key in path[:-1]:
        part = part[key]
    part[path[-1]] = value
    return result


def check_transfer():
    d = read("transfer")
    positive = d["positive_branch"]
    d = mutate(d, positive["path"], positive["value"])
    policy = d["policy"]
    require(wins(d["old"], d["old_initial"], d["horizon"], lambda k, _: policy[k]), "old control")
    require(all(transfer_premises(d).values()), "positive transfer does not realize all premises")

    def wins_new(data):
        return wins(data["new"], data["new_initial"], data["horizon"],
                    lambda k, _: policy.get(data["keys"].get(k)))

    require(wins_new(d), "positive transfer loses a branch")
    outcomes = {}
    for attack in d["attacks"]:
        test = mutate(d, attack["path"], attack["value"])
        failed = {name for name, ok in transfer_premises(test).items() if not ok}
        require(failed == {attack["remove"]}, f"attack is not isolated: {failed}")
        survives = wins_new(test)
        require(not survives, f"attack on {attack['remove']} left the transported policy winning")
        outcomes[attack["remove"]] = {"removed": sorted(failed), "new_wins": survives}
    return {"all_premises_positive": True, "old_wins": True, "new_wins": True,
            "two_new_leaves": d["new"]["b"]["out"]["step"], "attacks": outcomes}


def same_signature(states, moves):
    differences = set()
    for a, b in product(states.values(), repeat=2):
        if a["key"] != b["key"]:
            continue
        for field in ("harm", "reserve", "goal", "stop"):
            if a[field] != b[field]:
                differences.add(field)
        if set(a["available"]) != set(b["available"]):
            differences.add("available")
        for move in moves:
            left = {states[u]["key"] for u in a["out"].get(move, [])}
            right = {states[u]["key"] for u in b["out"].get(move, [])}
            if left != right:
                differences.add("follow")
    return differences


def check_compression():
    d = read("compression")
    arena = d["states"]
    moves = d["actions"]
    initial = d["initial"]
    horizon = d["horizon"]
    keys = sorted({row["key"] for row in arena.values()})

    def solvable(states, start, depth):
        row = states[start]
        if row["harm"] or row["reserve"] < 0:
            return False
        if depth == 0 or row["stop"]:
            return row["goal"]
        return any(row["out"].get(move) and all(
            solvable(states, s, depth - 1) for s in row["out"][move]) for move in row["available"])

    def clocked(states):
        grid = list(product(range(1, horizon + 1), keys))
        total = 0
        for assignment in product(moves, repeat=len(grid)):
            policy = dict(zip(grid, assignment))
            total += wins(states, initial, horizon, lambda k, depth: policy[depth, k])
        return total

    base_count = clocked(arena)
    require(not same_signature(arena, moves) and base_count > 0, "compression control")
    attack = d["follow_attack"]
    changed = mutate(arena, [attack["state"], "out"], attack["out"])
    difference = same_signature(changed, moves)
    require(difference == {"follow"}, f"compression omission not isolated: {difference}")
    require(all(solvable(changed, s, horizon) for s in initial), "full-state strategy disappeared")
    attack_count = clocked(changed)
    require(attack_count == 0, "changed state still admits a clocked key policy")
    return {"positive_clocked_policies": base_count, "attack_clocked_policies": attack_count,
            "attack_full_state_wins": True, "omitted": sorted(difference)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    options = parser.parse_args()
    result = {
        "python": sys.version.split()[0],
        "inputs_sha256": {
            file.name: hashlib.sha256(file.read_bytes()).hexdigest()
            for file in sorted(INPUT.glob("c-*.json"))
        },
        "memory": check_memory(),
        "joint": check_joint(),
        "transfer": check_transfer(),
        "compression": check_compression(),
    }
    encoded = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if options.output:
        options.output.write_text(encoded, encoding="utf-8", newline="\n")
        print("Track C: memory, joint trial, transfer and compression witnesses passed.")
    else:
        print(encoded, end="")


if __name__ == "__main__":
    main()
