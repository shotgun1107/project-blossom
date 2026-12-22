"""실행 대본을 바꾸지 않고 분기 검사에서 구별할 상태 ID를 컴파일한다."""

import hashlib
import json
from collections import deque

from .schema import _CLUE_PREFIX


def _condition_ids(tree):
    match tree:
        case ["not", child]:
            yield from _condition_ids(child)
        case ["and" | "or", left, right]:
            yield from _condition_ids(left)
            yield from _condition_ids(right)
        case [_, name, _]:
            yield name
        case _:
            raise ValueError(f"알 수 없는 조건 트리: {tree!r}")


def _live_ids(program):
    scenes = program["scenes"]
    targets = {
        cmd["값"]: scene
        for scene, commands in scenes.items()
        for cmd in commands
        if cmd["op"] == "복귀점"
    }
    clues = set()
    parents = {scene: set() for scene in scenes}
    live = {scene: set() for scene in scenes}
    for scene, commands in scenes.items():
        reads = live[scene]
        for cmd in commands:
            value = cmd.get("값")
            match cmd["op"]:
                case "이동":
                    parents[value].add(scene)
                case "강제회귀":
                    parents[targets[value["구간"]]].add(scene)
                case "분기" | "선택":
                    for item in value:
                        if "이동" in item:
                            parents[item["이동"]].add(scene)
                        if "조건" in item:
                            reads.update(_condition_ids(item["조건"]))
                        reads.update(item.get("더함", {}))
                case "더함":
                    # 결과를 읽지 않아도 현재 값에 따라 범위 오류가 달라진다.
                    reads.update(value)
                case "플레이":
                    for binding in value["받기"].values():
                        if "더함" in binding:
                            reads.add(binding["더함"])
        # 단서는 새 게임에도 남으므로 모든 장면의 조건을 합친다.
        clues.update(
            name.removeprefix(_CLUE_PREFIX)
            for name in reads
            if name.startswith(_CLUE_PREFIX)
        )
        reads.intersection_update(program["variables"])

    # 장면 안의 명령 순서와 덮어쓰기는 무시한다. 회귀와 순환도 고정점까지 전파한다.
    work = deque(scene for scene in scenes if live[scene])
    while work:
        scene = work.popleft()
        for parent in parents[scene]:
            if not live[scene] <= live[parent]:
                live[parent].update(live[scene])
                work.append(parent)
    return {
        "scenes": {scene: sorted(ids) for scene, ids in live.items()},
        "clues": sorted(clues),
    }


def compile_search(program: bytes) -> bytes | None:
    data = json.loads(program)
    if not data["variables"] and not data.get("clues"):
        return None
    plan = {
        "program_sha256": hashlib.sha256(program).hexdigest(),
        "live": _live_ids(data),
    }
    return (json.dumps(plan, ensure_ascii=False, sort_keys=True) + "\n").encode()
