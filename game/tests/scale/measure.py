"""저장소 루트에서 python -B -m game.tests.scale.measure로 임시 시험 사본만 측정한다."""

import json
import os
import platform
import shutil
from pathlib import Path
from tempfile import TemporaryDirectory
from time import perf_counter_ns

import yaml

from tools import check_game
from tools.dialogue.build import build_dialogue, place_dialogue

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1]
CHAPTERS = 11
LINES = 300
CLUES = {chapter: f"기억{chapter}" for chapter in (0, 1, 5, 9)}
LAYERS = {35: 1, 95: 2, 155: 3, 215: 4}


def write_yaml(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        yaml.safe_dump(data, allow_unicode=True, sort_keys=False),
        encoding="utf-8",
        newline="\n",
    )


def chapter_script(chapter, texts):
    commands = [{"복귀점": f"구간{chapter}"}]
    for line in range(1, LINES + 1):
        key = f"규모_{chapter:02}_{line:03}"
        actor = f"동행{line % 4}"
        speaker = "서술" if line % 3 == 0 else actor
        prefix = "{동행0}의 기록을 펼쳤다. " if line % 5 == 0 else ""
        texts[key] = f"{prefix}시험 {chapter}장의 {line}번째 대사에서 길을 따라 걸었다."
        commands.append({speaker: key})
        if chapter in CLUES and line == 120:
            commands.append({"단서획득": CLUES[chapter]})
        if line % 50 == 40:
            name = f"호감{(chapter + line // 50) % 4}"
            texts[key + "가"] = "동행에게 먼저 말을 건다."
            texts[key + "나"] = "걸음을 늦춘다."
            options = [
                {"글": key + "가", "더함": {name: 1}},
                {"글": key + "나"},
            ]
            if chapter in CLUES:
                texts[key + "다"] = "이전의 기억을 떠올린다."
                options.append(
                    {"글": key + "다", "조건": f"단서.{CLUES[chapter]} == true"}
                )
            commands.append({"선택": options})
        if chapter == 1 and line in LAYERS:
            layer = LAYERS[line]
            commands.append(
                {
                    "플레이": {
                        "모듈": f"강호{layer}층",
                        "인자": {"층": layer},
                        "받기": {"노드": {"설정": f"강호.층{layer}"}},
                    }
                }
            )
        if chapter == 1 and line == 185:
            commands.append(
                {
                    "플레이": {
                        "모듈": "시험대련",
                        "인자": {"상대": 1, "덱": 1, "간파": False},
                        "받기": {"판정": {"설정": "강호.판정"}},
                    }
                }
            )
    if chapter + 1 < CHAPTERS:
        commands.append({"이동": f"시험장{chapter + 1}"})
    else:
        commands.append({"엔딩": "규모완주"})
    return commands


def generate(game):
    script = game / "대본"
    defs = script / "정의"
    original = GAME / "대본" / "정의"
    modules = yaml.safe_load((original / "모듈.yml").read_text(encoding="utf-8"))
    states = yaml.safe_load((original / "상태.yml").read_text(encoding="utf-8"))
    ids = [f"강호{n}층" for n in LAYERS.values()] + ["시험대련"]
    write_yaml(defs / "모듈.yml", {name: modules[name] for name in ids})
    write_yaml(defs / "자원.yml", {})
    write_yaml(
        defs / "전역단서.yml",
        {k: {"타입": "논리", "기본값": False} for k in CLUES.values()},
    )
    variables = {k: v for k, v in states.items() if k.startswith("강호.")}
    texts = {}
    actors = {}
    for i in range(4):
        variables[f"호감{i}"] = {"타입": "정수", "기본값": 0, "최소": 0, "최대": 100}
        texts[f"이름{i}"] = f"시험 동행 {i}"
        actors[f"동행{i}"] = {"이름": f"이름{i}", "설명": "시험", "표정": ["기본"]}
    write_yaml(defs / "인물.yml", actors)
    write_yaml(defs / "상태.yml", variables)
    for chapter in range(CHAPTERS):
        scene = f"시험장{chapter}" if chapter else "시작"
        write_yaml(script / "장면" / f"{scene}.yml", chapter_script(chapter, texts))
    write_yaml(script / "글" / "ko" / "규모.yml", texts)


def measure(work, game):
    # The source project, user saves and normal generated/dialogue stay untouched.
    shutil.copytree(
        GAME,
        game,
        ignore=shutil.ignore_patterns("tests", ".godot", "대본", "generated"),
    )
    scene = game / "tests" / "scale"
    scene.mkdir(parents=True)
    for name in ("measure.tscn", "measure.gd"):
        shutil.copyfile(HERE / name, scene / name)
    generate(game)
    start = perf_counter_ns()
    bundle = build_dialogue(game, game.parent / "compiled")
    target = place_dialogue(bundle, game)
    build_us = (perf_counter_ns() - start) // 1000
    editor = check_game.get_editor(work, platform.system())
    private = work / "private"
    private.mkdir()
    env = os.environ.copy()
    for key in (
        "APPDATA",
        "LOCALAPPDATA",
        "XDG_DATA_HOME",
        "XDG_CONFIG_HOME",
        "XDG_CACHE_HOME",
        "TEMP",
        "TMP",
        "TMPDIR",
    ):
        env[key] = str(private)
    log = work / "scale.log"
    args = [editor, "--headless", "--language", "ko"]
    check_game.run("시험 사본 가져오기", [*args, "--import"], game, env, log)
    output = check_game.run(
        "11장 규모 측정",
        [*args, "res://tests/scale/measure.tscn", "--", str(private)],
        game,
        env,
        log,
    )
    (result,) = [
        json.loads(line[6:])
        for line in output.splitlines()
        if line.startswith("SCALE ")
    ]
    result.update(
        build_us=build_us, program_bytes=(target / "program.json").stat().st_size
    )
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    tmp = check_game.BUILD / "tmp"
    tmp.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=tmp) as work, TemporaryDirectory(dir=HERE) as fixture:
        measure(Path(work), Path(fixture) / "game")
