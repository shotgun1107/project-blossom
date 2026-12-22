"""게임 복사본을 검사하거나 검사를 통과한 Windows 실행 파일을 만든다."""

import argparse
import hashlib
import os
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.request import urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
GODOT_VERSION = "4.7.2-stable"
GODOT = f"Godot_v{GODOT_VERSION}"
GODOT_RELEASE = (
    f"https://github.com/godotengine/godot-builds/releases/download/{GODOT_VERSION}"
)
GODOT_BUILDS = {
    "Windows": (
        "win64.exe",
        "731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953",
    ),
    "Linux": (
        "linux.x86_64",
        "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4",
    ),
}
EXPORT_TEMPLATES_SHA256 = (
    "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011"
)
GDUNIT_COMMIT = "f2e4f8679ebd28e27ef523a4fb7b09e8337bfce9"  # v6.2.3
GDUNIT_SHA256 = "0c0da9141049a79314c43d404b73d25ef6277daface95964495b8a4e2243492b"
FFMPEG_WHEELS = {
    "Windows": (
        "win_amd64",
        "02fa47c83703c37df6bfe4896aab339013f62bf02c5ebf2dce6da56af04ffc0a",
    ),
    "Linux": (
        "manylinux2014_x86_64",
        "c7e46fcec401dd990405049d2e2f475e2b397779df2519b544b8aab515195282",
    ),
}
GODOT_ERROR = re.compile(r"^[ \t]*(?:SCRIPT ERROR|ERROR):[^\r\n]*", re.MULTILINE)
GDSCRIPT_TOKEN = re.compile(
    r"""#[^\n]*|(?P<quote>"{3}|'{3}|"|')(?:\\[\s\S]|(?!(?P=quote))[^\\])*(?P=quote)"""
    r"|\w+|[^\s]"
)
SLOTS_SCRIPT = "tests/dialogue/slots.gd"
ROUTE_SCRIPT = "tests/dialogue/main_route.gd"
SAMPLE_SCRIPTS = {
    f"tests/dialogue/{name}.gd"
    for name in (
        "view",
        "format",
        "demo_showcase",
        "demo_showcase_2",
        "investigation_scene",
        "investigation_display",
        "investigation_checkpoint",
        "wuxia_duel",
        "route_variants",
    )
}
MOVIE_FRAMES = 60
DIALOGUE_MOVIE_FRAMES = 420
DIALOGUE_MOVIE_DONE = "대사 → 선택 → 분기 → 저장 → 불러오기 → 되감기 확인"
DIALOGUE_CHECK = """\
extends SceneTree

const Search = preload("res://dialogue/search.gd")
const PROGRAM := "res://generated/dialogue/program.json"


func _initialize() -> void:
	_check_dialogue.call_deferred()


func _check_dialogue() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(main_scene) != OK:
		push_error("내보낸 시작 씬을 열 수 없습니다: " + main_scene)
		quit(1)
		return
	await scene_changed
	if not _check_korean_texts():
		quit(1)
		return

	var file := FileAccess.open(PROGRAM, FileAccess.READ)
	if file == null:
		push_error("내보낸 대본 JSON이 없습니다: " + PROGRAM)
		quit(1)
		return
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		push_error("내보낸 대본 JSON을 읽을 수 없습니다: " + PROGRAM)
		quit(1)
		return
	var started := Time.get_ticks_msec()
	var report := Search.explore_pack(parser.data)
	print("탐색 비용 · 소요 시간 %dms" % (Time.get_ticks_msec() - started))
	print(Search.cost_summary(report))
	print(JSON.stringify(report))
	quit(0 if report["ok"] and report["complete"] else 1)


func _check_korean_texts() -> bool:
	if not TranslationServer.get_loaded_locales().has("ko"):
		push_error("시작 씬에서 한국어 대본 번역이 등록되지 않았습니다.")
		return false
	var texts := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	if texts == null or texts.get_csv_line() != PackedStringArray(["keys", "ko"]):
		push_error("비교할 한국어 대본 CSV를 읽을 수 없습니다.")
		return false
	while texts.get_position() < texts.get_length():
		var row := texts.get_csv_line()
		var translated := current_scene.tr(row[0])
		if translated != StringName(row[1]):
			push_error("시작 씬 번역 불일치: %s (기대: %s, 실제: %s)" % [row[0], row[1], translated])
			return false
	print("시작 씬 한국어 번역 확인 · 현재 언어: ", TranslationServer.get_locale())
	return true
"""

DIALOGUE_MOVIE = """\
extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const View = preload("res://scenes/dialogue/view.gd")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")


func _initialize() -> void:
	_record.call_deferred()


func _record() -> void:
	var directory := OS.get_cmdline_user_args()[0]
	var settings := Settings.new(directory.path_join("settings.json"))
	if not _expect(settings.change(Playback.Settings.new(), "instant_text", true), "녹화용 진행 설정"):
		return
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var title := (load(main_scene) as PackedScene).instantiate() as Title
	title.data_directory = directory
	root.add_child(title)
	var new_game: Button = title.get_node("Menu/Buttons/NewGame")
	if not _expect(new_game.is_visible_in_tree(), "타이틀 메뉴"):
		return
	await _pause()
	new_game.pressed.emit()
	var view := title.get_node("DialogueView") as View
	var advance: Button = view.get_node("Dialogue/Line/Margin/Text/Advance")
	var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
	if not _expect(body.is_visible_in_tree() and "갈림길에 도착했다" in body.text, "첫 대사"):
		return
	await _pause()
	advance.pressed.emit()
	var choice := _choice(view, 0)
	if not _expect(choice != null and choice.text == "길을 물어본다.", "선택지"):
		return
	await _pause()
	choice.pressed.emit()
	if not _expect(body.is_visible_in_tree() and body.text == "안내를 받아 도착했다.", "안내 분기"):
		return
	await _pause()
	var open_slots: Button = view.get_node("HistoryControls/OpenSlots")
	open_slots.pressed.emit()
	await _pause()
	view.get_node("Slots/Margin/Layout/Slot1/Save").pressed.emit()
	var message: Label = view.get_node("Slots/Margin/Layout/Message")
	if not _expect(message.text == "슬롯 1에 저장했습니다." and FileAccess.file_exists(directory.path_join("saves/1.json")), "슬롯 저장"):
		return
	await _pause()
	view.get_node("Slots/Margin/Layout/Close").pressed.emit()
	advance.pressed.emit()
	if not _expect(view.status.text == "엔딩" and view._history.current["event"]["값"] == "함께도착", "안내 엔딩"):
		return
	await _pause()
	open_slots.pressed.emit()
	await _pause()
	view.get_node("Slots/Margin/Layout/Slot1/Load").pressed.emit()
	var yes: Button = view.get_node("Slots/Confirm/Layout/Buttons/Yes")
	if not _expect(yes.is_visible_in_tree(), "불러오기 확인 창"):
		return
	await _pause()
	yes.pressed.emit()
	if not _expect(not view.get_node("Slots").visible and body.is_visible_in_tree() and body.text == "안내를 받아 도착했다.", "슬롯 복원"):
		return
	await _pause()
	view.get_node("HistoryControls/Rewind").pressed.emit()
	choice = _choice(view, 1)
	if not _expect(choice != null and choice.text == "혼자 찾아본다.", "선택지로 되감기"):
		return
	await _pause()
	choice.pressed.emit()
	if not _expect(body.is_visible_in_tree() and body.text == "혼자 길을 찾아 도착했다.", "되감기 후 다른 분기"):
		return
	await _pause()
	advance.pressed.emit()
	if _expect(view.status.text == "엔딩" and view._history.current["event"]["값"] == "혼자도착", "혼자 도착 엔딩"):
		print("대사 → 선택 → 분기 → 저장 → 불러오기 → 되감기 확인")


func _choice(view: View, index: int) -> Button:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	if margin.get_child_count() == 0 or margin.get_child(0).get_child_count() <= index:
		return null
	return margin.get_child(0).get_child(index) as Button


func _pause() -> void:
	for _frame in range(30):
		await process_frame


func _expect(condition: bool, step_name: String) -> bool:
	if not condition:
		push_error("대사 녹화 단계 실패 · " + step_name)
		quit(1)
	return condition
"""


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def download(work, name, url, checksum):
    cached = BUILD / "toolchain" / name
    if cached.is_file() and sha256(cached) == checksum:
        return cached
    print(f"받는 중 · {name}", flush=True)
    pending = work / name
    with urlopen(url, timeout=90) as response, pending.open("wb") as output:
        shutil.copyfileobj(response, output)
    if sha256(pending) != checksum:
        raise ValueError(
            f"{name}의 SHA-256이 배포본과 다릅니다. 다운로드를 다시 시도해 주세요."
        )
    cached.parent.mkdir(parents=True, exist_ok=True)
    pending.replace(cached)
    return cached


def get_editor(work, system):
    suffix, checksum = GODOT_BUILDS[system]
    binary = f"{GODOT}_{suffix}"
    archive = download(work, binary + ".zip", f"{GODOT_RELEASE}/{binary}.zip", checksum)
    with ZipFile(archive) as bundle:
        editor = Path(bundle.extract(binary, work))
    editor.chmod(0o755)
    return editor


def install_tests(work, game):
    url = f"https://codeload.github.com/godot-gdunit-labs/gdUnit4/zip/{GDUNIT_COMMIT}"
    archive = download(work, "gdUnit4-v6.2.3.zip", url, GDUNIT_SHA256)
    prefix = f"gdUnit4-{GDUNIT_COMMIT}/addons/gdUnit4/"
    addon = game / "addons" / "gdUnit4"
    with ZipFile(archive) as bundle:
        for item in bundle.infolist():
            if item.filename.startswith(prefix) and not item.is_dir():
                dest = addon / item.filename.removeprefix(prefix)
                dest.parent.mkdir(parents=True, exist_ok=True)
                with bundle.open(item) as source, dest.open("wb") as output:
                    shutil.copyfileobj(source, output)
    (game / "tests" / ".gdignore").unlink()


def get_ffmpeg(work, system):
    installed = shutil.which("ffmpeg")
    if installed:
        return installed
    tag, checksum = FFMPEG_WHEELS[system]
    wheel = f"imageio_ffmpeg-0.6.0-py3-none-{tag}.whl"
    url = f"https://files.pythonhosted.org/packages/py3/i/imageio-ffmpeg/{wheel}"
    with ZipFile(download(work, wheel, url, checksum)) as bundle:
        (binary,) = [
            name
            for name in bundle.namelist()
            if name.startswith("imageio_ffmpeg/binaries/ffmpeg-")
        ]
        decoder = Path(bundle.extract(binary, work))
    decoder.chmod(0o755)
    return decoder


def run(label, args, cwd, env, log, *, brief_errors=False):
    print(label, flush=True)
    try:
        proc = subprocess.run(
            args,
            cwd=cwd,
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            encoding="utf-8",
            errors="replace",
            timeout=180,
        )
    except subprocess.TimeoutExpired as error:
        raw_output = (error.stdout or b"").decode("utf-8", errors="replace")
        status = f"{error.timeout}초 시간 초과"
        failed = True
    else:
        raw_output = proc.stdout
        status = f"종료 코드 {proc.returncode}"
        failed = proc.returncode != 0

    output = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", raw_output)
    with log.open("a", encoding="utf-8") as stream:
        stream.write(f"\n{label}\n{output}")
    # Godot은 리소스나 스크립트 오류가 있어도 종료 코드 0을 돌려줄 수 있다.
    first_error = GODOT_ERROR.search(output)
    if failed or first_error:
        message = f"{label} 실패 ({status})"
        if brief_errors:
            if first_error:
                message += f": {first_error[0].strip()}"
            raise RuntimeError(message)
        raise RuntimeError(f"{message}\n{output}")
    return output


def check_movie(movie, frames, decoder, work, env, log):
    stats = run(
        "녹화 프레임 확인",
        [
            decoder,
            "-v",
            "error",
            "-xerror",
            "-i",
            str(movie),
            "-map",
            "0:v:0",
            "-vf",
            "scale=160:-2,signalstats,metadata=print:file=-",
            "-fps_mode",
            "passthrough",
            "-f",
            "null",
            "-",
        ],
        work,
        env,
        log,
    )
    darkest = re.findall(r"lavfi\.signalstats\.YMIN=(\d+)", stats)
    brightest = re.findall(r"lavfi\.signalstats\.YMAX=(\d+)", stats)
    if len(darkest) != frames or len(brightest) != frames:
        raise ValueError(f"{movie.name}에서 {frames}프레임을 읽을 수 없습니다.")
    if darkest == brightest:
        raise ValueError(f"{movie.name} 녹화 내내 단색 화면입니다.")


def prepare_game(work, log, *, sample=False):
    source_game = ROOT / "game"
    game = work / "game"
    fixture = source_game / "tests/dialogue/fixtures/showcase"

    def ignore_generated(folder, _names):
        ignore = {".godot"}
        if Path(folder) == source_game / "generated":
            ignore.add("dialogue")
        if Path(folder) == fixture.parent:
            ignore.add(fixture.name)
        if sample and Path(folder) == source_game:
            ignore.add("대본")
        return ignore

    shutil.copytree(source_game, game, ignore=ignore_generated)
    if sample:
        # 본편의 장면·글·자원이 하나도 섞이지 않게 견본 전체를 따로 배치한다.
        shutil.copytree(fixture / "대본", game / "대본")
    private = work / "userdata"
    private.mkdir()
    env = os.environ.copy()
    for key in (
        "APPDATA",
        "LOCALAPPDATA",
        "XDG_DATA_HOME",
        "XDG_CONFIG_HOME",
        "XDG_CACHE_HOME",
        "TMPDIR",
        "TEMP",
        "TMP",
    ):
        env[key] = str(private)
    run(
        "견본 대본 변환과 배치" if sample else "본편 대본 변환과 배치",
        [
            sys.executable,
            "-X",
            "utf8",
            "-B",
            "-m",
            "tools.dialogue.build",
            "--game",
            str(game),
        ],
        ROOT,
        env,
        log,
    )
    return game, private, env


def check_export(editor, pack, game, work, env, log):
    dialogue_check = work / "check_dialogue.gd"
    dialogue_check.write_text(DIALOGUE_CHECK, encoding="utf-8", newline="\n")
    korean_csv = game / "generated" / "dialogue" / "texts.csv"
    output = run(
        "내보낸 대본 분기 탐색",
        [
            editor,
            "--headless",
            "--language",
            "en",
            "--main-pack",
            str(pack),
            "--script",
            str(dialogue_check),
            "--",
            str(korean_csv),
        ],
        work,
        env,
        log,
    )
    if "시작 씬 한국어 번역 확인" not in output:
        raise ValueError("내보낸 게임에서 시작 씬 검사가 실행되지 않았습니다.")
    # 실패할 때는 run이 진단과 함께 전체 출력을 보여 준다.
    for line in output.splitlines():
        if line.startswith("탐색 비용 · "):
            print(line, flush=True)


def check_main_route(editor, pack, game, private, env, log):
    data = private / "main-route"
    data.mkdir()
    output = run(
        "본편 팩 새 게임부터 지정 엔딩까지",
        [
            editor,
            "--headless",
            "--main-pack",
            str(pack),
            "--script",
            str(game / ROUTE_SCRIPT),
            "--",
            str(data),
        ],
        pack.parent,
        env,
        log,
        brief_errors=True,
    )
    if not re.search(r"^본편 경로 완주 · \S+$", output, re.MULTILINE):
        raise ValueError("실제 팩에서 지정한 엔딩에 도달하지 못했습니다.")


def export_release(work, results):
    log = results / "check.log"
    log.write_text("", encoding="utf-8")
    game, private, env = prepare_game(work, log)
    editor = get_editor(work, "Windows")
    name = f"{GODOT}_export_templates.tpz"
    archive = download(work, name, f"{GODOT_RELEASE}/{name}", EXPORT_TEMPLATES_SHA256)
    templates = private / "Godot" / "export_templates" / GODOT_VERSION.replace("-", ".")
    templates.mkdir(parents=True)
    template = "windows_release_x86_64.exe"
    with ZipFile(archive) as bundle:
        with bundle.open(f"templates/{template}") as source:
            with (templates / template).open("wb") as target:
                shutil.copyfileobj(source, target)

    run("게임 가져오기", [editor, "--headless", "--import"], game, env, log)
    export_dir = work / "export"
    export_dir.mkdir()
    exe = export_dir / "ProjectBlossom.exe"
    run(
        "Windows 실행 파일 내보내기",
        [editor, "--headless", "--export-release", "Windows Desktop", str(exe)],
        game,
        env,
        log,
    )
    standalone = exe.replace(work / exe.name)
    check_export(editor, standalone, game, work, env, log)
    check_main_route(editor, standalone, game, private, env, log)
    run(
        "단일 Windows 실행 파일 시작 검사",
        [standalone, "--headless", "--quit-after", "5"],
        work,
        env,
        log,
    )
    standalone.replace(results / exe.name)


def is_scene_tree_script(source):
    # 본문이 아니라 스크립트 헤더의 최상위 상속 선언만 본다.
    tokens = (
        token[0]
        for token in GDSCRIPT_TOKEN.finditer(source)
        if not token[0].startswith("#")
    )
    token = next(tokens, "")
    while token:
        if token == "extends":
            return next(tokens, "") == "SceneTree" and next(tokens, "") != "."
        if token == "class_name":
            next(tokens, "")
        elif token == "@":
            next(tokens, "")
            token = next(tokens, "")
            if token != "(":
                continue
            depth = 1
            for argument in tokens:
                if argument == "(":
                    depth += 1
                elif argument == ")":
                    depth -= 1
                    if depth == 0:
                        break
        elif token != ";":
            return False
        token = next(tokens, "")
    return False


def check_scene_tree_tests(editor, main, sample, pack, log):
    game, private, env = main
    suite = ET.Element("testsuite", name="SceneTree")
    failures = 0
    scripts = {
        script.relative_to(game).as_posix()
        for script in (game / "tests").rglob("*.gd")
        if is_scene_tree_script(script.read_text(encoding="utf-8-sig"))
    }
    # 필수 시험이 누락되어도 결과에 실패 한 건을 남긴다.
    for name in sorted(scripts | SAMPLE_SCRIPTS | {SLOTS_SCRIPT, ROUTE_SCRIPT}):
        case = ET.SubElement(suite, "testcase", name=name, classname="SceneTree")
        try:
            if name not in scripts:
                reason = (
                    "SceneTree 상속 선언이 없습니다."
                    if (game / name).is_file()
                    else "시험 파일이 없습니다."
                )
                raise ValueError(f"{name} 실패: {reason}")
            if name == ROUTE_SCRIPT:
                check_main_route(editor, pack, game, private, env, log)
                continue
            project, data, environment = sample if name in SAMPLE_SCRIPTS else main
            output = run(
                name,
                [editor, "--headless", "--script", f"res://{name}", "--", str(data)],
                project,
                environment,
                log,
                brief_errors=True,
            )
            if name == SLOTS_SCRIPT and "세이브 슬롯 검사 통과" not in output:
                raise ValueError(
                    f"{name} 실패: 세이브 슬롯 검사가 끝까지 실행되지 않았습니다."
                )
            if (
                name == "tests/dialogue/route_variants.gd"
                and "첫 문구 변경과 진행 차단 구별 확인" not in output
            ):
                raise ValueError(
                    f"{name} 실패: 경로 대조 시험이 끝까지 실행되지 않았습니다."
                )
        except (OSError, RuntimeError, ValueError) as error:
            message = str(error)
            print(message, file=sys.stderr, flush=True)
            ET.SubElement(case, "failure", message=message)
            failures += 1
    suite.set("tests", str(len(suite)))
    suite.set("failures", str(failures))
    return suite


def write_test_results(reports, junit, scene_tree_suite):
    report = next(reports.glob("report_*/results.xml"), None)
    root = ET.parse(report).getroot() if report else ET.Element("testsuites")
    gdunit_cases = root.findall(".//testcase")
    root.append(scene_tree_suite)
    cases = [*gdunit_cases, *scene_tree_suite]
    root.set("tests", str(len(cases)))
    for attribute, tag in (
        ("failures", "failure"),
        ("errors", "error"),
        ("skipped", "skipped"),
    ):
        root.set(attribute, str(sum(case.find(tag) is not None for case in cases)))
    ET.indent(root, space="\t")
    ET.ElementTree(root).write(junit, encoding="utf-8", xml_declaration=True)
    return gdunit_cases


def check(work, results, system):
    log = results / "check.log"
    main = prepare_game(work, log)
    game, private, env = main

    editor = get_editor(work, system)

    def headless(label, *args):
        return run(label, [editor, "--headless", *args], game, env, log)

    headless("게임 가져오기", "--import")
    headless(
        "게임 스크립트 검사", "--script", str(ROOT / "tools" / "check_game_scripts.gd")
    )
    pack = work / "blossom.pck"
    headless("게임만 내보내기", "--export-pack", "Windows Desktop", str(pack))
    check_export(editor, pack, game, work, env, log)

    sample_work = work / "sample"
    sample = prepare_game(sample_work, log, sample=True)
    sample_game, sample_private, sample_env = sample
    sample_pack = sample_work / "showcase.pck"
    run(
        "견본 가져오기",
        [editor, "--headless", "--import"],
        sample_game,
        sample_env,
        log,
    )
    run(
        "견본 팩 내보내기",
        [editor, "--headless", "--export-pack", "Windows Desktop", str(sample_pack)],
        sample_game,
        sample_env,
        log,
    )
    check_export(editor, sample_pack, sample_game, sample_work, sample_env, log)
    scene_tree_suite = check_scene_tree_tests(editor, main, sample, pack, log)
    reports = work / "reports"
    junit = results / "results.xml"
    try:
        install_tests(work, game)
        headless("테스트 도구 가져오기", "--import")
        headless(
            "gdUnit4",
            "--script",
            "res://addons/gdUnit4/bin/GdUnitCmdTool.gd",
            "-a",
            "res://tests",
            "--ignoreHeadlessMode",
            "-rd",
            reports.as_posix(),
        )
    finally:
        gdunit_cases = write_test_results(reports, junit, scene_tree_suite)
    if not any(case.find("skipped") is None for case in gdunit_cases):
        raise ValueError(
            "실행된 테스트가 없습니다. game/tests/에 gdUnit4 테스트가 있는지 확인해 주세요."
        )
    if scene_tree_suite.get("failures") != "0" or any(
        case.find("failure") is not None or case.find("error") is not None
        for case in gdunit_cases
    ):
        raise ValueError(f"실패한 테스트가 있습니다. {junit}을 확인해 주세요.")

    movie = results / "title.avi"
    run(
        "첫 씬 녹화",
        [
            editor,
            "--main-pack",
            str(pack),
            "--audio-driver",
            "Dummy",
            "--position",
            "-32000,-32000",
            "--write-movie",
            str(movie),
            "--fixed-fps",
            "30",
            "--quit-after",
            str(MOVIE_FRAMES),
        ],
        work,
        env,
        log,
    )
    decoder = get_ffmpeg(work, system)
    check_movie(movie, MOVIE_FRAMES, decoder, work, env, log)

    movie_script = work / "record_dialogue.gd"
    movie_script.write_text(DIALOGUE_MOVIE, encoding="utf-8", newline="\n")
    dialogue_data = sample_private / "dialogue"
    dialogue_data.mkdir()
    movie = results / "dialogue.avi"
    output = run(
        "견본 대사 진행 녹화",
        [
            editor,
            "--main-pack",
            str(sample_pack),
            "--script",
            str(movie_script),
            "--audio-driver",
            "Dummy",
            "--position",
            "-32000,-32000",
            "--write-movie",
            str(movie),
            "--fixed-fps",
            "30",
            "--quit-after",
            str(DIALOGUE_MOVIE_FRAMES),
            "--",
            str(dialogue_data),
        ],
        sample_work,
        sample_env,
        log,
    )
    if DIALOGUE_MOVIE_DONE not in output:
        raise ValueError("녹화에서 대사 진행의 마지막 단계에 도달하지 못했습니다.")
    check_movie(movie, DIALOGUE_MOVIE_FRAMES, decoder, work, env, log)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--release", action="store_true", help="Windows 배포 빌드")
    args = parser.parse_args()
    system = platform.system()
    if system not in GODOT_BUILDS or platform.machine().lower() not in {
        "amd64",
        "x86_64",
    }:
        sys.exit("Windows 또는 Linux x86_64에서 실행해 주세요.")
    tmp = BUILD / "tmp"
    tmp.mkdir(parents=True, exist_ok=True)
    if args.release:
        if system != "Windows":
            sys.exit("Windows 배포 빌드는 Windows x64에서 실행해 주세요.")
        results = BUILD / "release-build"
        results.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=tmp, prefix="release-") as work:
            export_release(Path(work), results)
        print(f"배포 빌드 통과 · {results / 'ProjectBlossom.exe'}", flush=True)
        return

    output = BUILD / "game-check"
    output.mkdir(exist_ok=True)
    results = Path(tempfile.mkdtemp(prefix="run-", dir=output))
    print(f"검사 결과 · {results}", flush=True)
    with tempfile.TemporaryDirectory(dir=tmp, prefix="game-") as work:
        check(Path(work), results, system)
    print("게임 실행 검사 통과", flush=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(str(error))
