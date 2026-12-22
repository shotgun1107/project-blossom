extends SceneTree

const ClueStore = preload("res://dialogue/clues.gd")
const Runner = preload("res://dialogue/runner.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Part = preload("res://scenes/dialogue/part.gd")
const COUNTER := {"조사횟수": {"타입": "정수", "기본값": 0, "최소": 0, "최대": 1}}
const DECLARATIONS := {
	"시험표식": {"타입": "논리", "기본값": false},
	"옛표식": {"타입": "논리", "기본값": false},
}
const PROGRAM := {
	"entry": "발견",
	"characters": {},
	"variables": {},
	"clues": DECLARATIONS,
	"scenes":
	{
		"발견":
		[
			{"op": "단서획득", "값": "시험표식"},
			{"op": "대사", "인물": null, "글": "다시_조사"},
			{"op": "단서획득", "값": "시험표식"},
			{"op": "이동", "값": "갈림길"},
		],
		"갈림길":
		[
			{
				"op": "분기",
				"값":
				[
					{"조건": ["==", "단서.시험표식", true], "이동": "기억길"},
					{"이동": "초행길"},
				],
			},
		],
		"기억길": [{"op": "엔딩", "값": "기억"}],
		"초행길": [{"op": "엔딩", "값": "처음"}],
		"선택":
		[
			{
				"op": "선택",
				"값":
				[
					{"조건": ["not", ["!=", "단서.시험표식", true]], "글": "기억", "이동": "기억길"},
					{"글": "처음", "이동": "초행길"},
				],
			},
		],
	},
}


class FailingInstall:
	extends ClueStore

	var attempts := 0
	var _fail_on: int

	func _init(path: String, definitions: Dictionary, fail_on: int) -> void:
		super(path, definitions)
		_fail_on = fail_on

	func _install_temp(temp: String) -> Error:
		attempts += 1
		return ERR_CANT_CREATE if attempts == _fail_on else super(temp)


class StageProbe:
	extends Part

	var backgrounds: Array[String] = []

	func run_stage(change: Dictionary) -> void:
		if change["op"] == "배경":
			backgrounds.append(change["값"])


var _directory := ProjectSettings.globalize_path("res://../build/tmp").simplify_path().path_join(
	"clue-test-%d" % OS.get_process_id()
)
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "격리된 시험 경로를 만든다"):
		quit(1)
		return
	var timeout := create_timer(10.0)
	timeout.timeout.connect(_timeout)
	_runner()
	await _round_trip(_directory.path_join("clues.json"))
	_demo_clues(_directory.path_join("clues.json"))
	_preserve_known_clues(_directory.path_join("known.json"))
	await _failed_install(_directory.path_join("blocked.json"))
	await _retry_music(_directory.path_join("music.json"))
	await _failed_second_install(_directory.path_join("consecutive.json"))
	await _failed_initial_write(_directory.path_join("unavailable"))
	await _invalid_files(_directory.path_join("invalid.json"))
	await _invalid_during_play(_directory.path_join("edited.json"))
	_check(DirAccess.remove_absolute(_directory) == OK, "임시 파일을 남기지 않는다")
	if _failures == 0:
		print("전역 단서 저장 검사 통과")
	quit(0 if _failures == 0 else 1)


func _runner() -> void:
	var cursor := {"scene": "발견", "index": 0}
	var current: Dictionary = {}
	var result := Runner.step(PROGRAM, cursor, {}, null, current)
	_check(
		(
			result.get("cursor") == {"scene": "발견", "index": 1}
			and result.get("clues") == {"시험표식": true}
			and result.get("state") == {}
			and current.is_empty()
		),
		"실행기는 입력 집합과 일반 상태를 건드리지 않고 다음 집합을 계산한다"
	)
	var invalid := PROGRAM.duplicate(true)
	invalid["scenes"]["발견"][0]["값"] = "미선언"
	var rejected := Runner.step(invalid, cursor, {}, null, current)
	_check(
		not rejected["ok"] and rejected["cursor"] == cursor and "미선언" in rejected["error"],
		"미선언 획득을 보고하고 커서를 보존한다"
	)
	var choice := {"scene": "선택", "index": 0}
	var before := Runner.step(PROGRAM, choice, {})
	var after := Runner.step(PROGRAM, choice, {}, null, {"시험표식": true})
	var picked := Runner.step(PROGRAM, choice, {}, "기억", {"시험표식": true})
	_check(
		(
			before["event"]["options"] == ["처음"]
			and after["event"]["options"] == ["기억", "처음"]
			and picked.get("cursor") == {"scene": "기억길", "index": 0}
		),
		"선택 표시와 선택 응답이 같은 단서 조건을 읽는다"
	)


func _round_trip(path: String) -> void:
	var branch := PROGRAM.duplicate()
	branch["entry"] = "갈림길"
	var view := _new_view(path)
	var ending := await view.play(branch)
	_check(ending == {"ending": "처음"} and not FileAccess.file_exists(path), "최초에는 단서가 없다")
	view.free()

	if not _write(path, '{"version":1,"clues":[]}'):
		return
	view = _new_view(path)
	view.play(PROGRAM)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(
		saved is Dictionary and saved.get("version") == 1 and saved.get("clues") == ["시험표식"],
		"첫 획득으로 기존 파일을 교체한다"
	)
	# 실제 다시 쓰기가 일어나면 내용은 같아도 이 바이트 배열은 달라진다.
	var formatted := ' \t{\n "\\u0063lues": ["시험표식"],\n "version": 1\n }\r\n'
	if _write(path, formatted):
		await process_frame
		_advance(view)
		_check(
			view.status.text == "엔딩" and view._history.current["event"]["값"] == "기억", "획득한 단서로 분기한다"
		)
		_check(FileAccess.get_file_as_string(path) == formatted, "두 번째 획득은 파일을 다시 쓰지 않는다")
	view.free()

	view = _new_view(path)
	ending = await view.play(branch)
	_check(
		ending == {"ending": "기억"} and view._clues == {"시험표식": true}, "다시 시작해도 단서 하나만 복원하고 분기에 사용한다"
	)
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "정상 저장 시험 파일을 정리한다")


func _demo_clues(path: String) -> void:
	var data := View.SlotRestore.read_program(View.PROGRAM_PATH)
	if not _check(not data.has("error"), "시연 대본을 읽는다"):
		return
	var slots := _directory.path_join("saves")
	for ids: Array in [
		["시연표식", "시험종이"],
		["시연표식", "시험반동"],
		["시연강호흔적", "시연수문방향", "시연표식", "시험반동", "시험종이"],
	]:
		var old := JSON.stringify({"version": 1, "clues": ids})
		if not _write(path, old):
			return
		var view := _new_view(path)
		view.slots_path = slots
		view.play_file(View.PROGRAM_PATH)
		var kept := {"시연표식": true}
		if ids.has("시연강호흔적"):
			kept.merge({"시연강호흔적": true, "시연수문방향": true})
		if not _check(
			(
				view._history.current.get("event", {}).get("글") == "제0장_402_시작_17"
				and view._clues == kept
			),
			"구판 단서로 새 게임을 시작하고 현행 단서를 유지한다: %s" % [ids]
		):
			view.free()
			continue
		_check(view._write_slot(1).is_empty(), "첫 대사를 저장한다")
		var saved := View.SlotRestore.read_start(View.PROGRAM_PATH, slots, 1)
		_check(saved.get("clues") == kept, "타이틀에서 불러올 때도 현행 단서만 읽는다")
		_check(FileAccess.get_file_as_string(path) == old, "시작과 복원으로 원본을 바꾸지 않는다")
		var next := kept.merged({"시연강공박자": true})
		_check(view._clue_store.save_clues(kept, next).is_empty(), "구판 파일에 새 단서를 저장한다")
		var store := ClueStore.new(path, data.program.clues)
		_check(store.load_clues().get("clues") == next, "새 단서 획득 시 폐기된 ID만 정리한다")
		view.free()
	for id: String in ["미등록", "시험종이"]:
		var old := JSON.stringify({"version": 1, "clues": ["시연표식", "시험종이", id]})
		if not _write(path, old):
			return
		var view := _new_view(path)
		view.play(data.program, data.hash)
		var reason := "중복된 ID" if id == "시험종이" else "선언되지 않은 ID"
		_check(reason in view.status.text and id in view.status.text, "구판 단서와 섞인 손상 진단: " + id)
		_check(FileAccess.get_file_as_string(path) == old, "손상 파일을 보존한다")
		view.free()
	_check(DirAccess.remove_absolute(path) == OK, "시연 단서 파일을 정리한다")
	_check(DirAccess.remove_absolute(slots.path_join("1.json")) == OK, "시연 슬롯을 지운다")
	_check(DirAccess.remove_absolute(slots) == OK, "시연 슬롯 폴더를 지운다")


func _preserve_known_clues(path: String) -> void:
	var store := ClueStore.new(path, DECLARATIONS)
	var known := {"옛표식": true}
	var both := {"옛표식": true, "시험표식": true}
	var original := '{"version":1,"clues":["옛표식"]}'
	for next: Dictionary in [{}, {"시험표식": true}]:
		if not _write(path, original):
			return
		var error := store.save_clues(known, next)
		_check(
			"전역 단서" in error and FileAccess.get_file_as_string(path) == original,
			"획득 저장에서 이미 켜진 단서를 지우거나 다른 단서로 바꿀 수 없다: %s" % [next]
		)
	if not _write(path, original):
		return
	if not _check(DirAccess.rename_absolute(path, path + ".bak") == OK, "복구본만 남은 상태를 만든다"):
		return
	var backup := FileAccess.get_file_as_bytes(path + ".bak")
	var stale := store.save_clues({}, {"시험표식": true})
	_check(
		(
			"바뀌어" in stale
			and not FileAccess.file_exists(path)
			and FileAccess.get_file_as_bytes(path + ".bak") == backup
		),
		"복구본보다 오래된 집합으로 새 파일을 쓰지 않는다"
	)
	_check(
		(
			store.save_clues(known, both).is_empty()
			and not FileAccess.file_exists(path + ".bak")
			and ClueStore.new(path, DECLARATIONS).load_clues() == {"clues": both}
		),
		"복구본에서 이어 얻은 단서는 다음 실행에서도 둘 다 남는다"
	)
	_check(DirAccess.remove_absolute(path) == OK, "획득 시험 파일을 정리한다")


func _failed_install(path: String) -> void:
	var original := '{"version":1,"clues":["옛표식"]}'
	if not _write(path, original):
		return
	var program := PROGRAM.duplicate(true)
	program["scenes"]["발견"] = [
		{"op": "배경", "값": "정원"},
		{"op": "선택", "값": [{"글": "조사", "이동": "동굴"}]},
	]
	program["scenes"]["동굴"] = [
		{"op": "배경", "값": "동굴"},
		{"op": "단서획득", "값": "시험표식"},
		{"op": "이동", "값": "갈림길"},
	]
	var view := _new_view(path)
	view.play(program)
	var store := FailingInstall.new(path, DECLARATIONS, 1)
	view._clue_store = store
	var checkpoint := view._history.current.duplicate(true)
	var stage: Label = view.get_node("Stage/StageLabel")
	var stage_before := stage.text
	_press_choice(view)
	_check(
		store.attempts == 1 and "교체할 수 없습니다" in view.status.text,
		"임시 파일을 다 쓴 뒤 실제 교체 단계에서 발생한 실패를 보고한다"
	)
	_check(FileAccess.get_file_as_string(path) == original, "교체 실패 뒤 원본 파일을 복구한다")
	_check(
		(
			not checkpoint.is_empty()
			and view._history.current == checkpoint
			and view._history.previous.is_empty()
			and view._clues == {"옛표식": true}
		),
		"교체 실패 뒤 커서, 이력과 기존 단서 집합을 보존한다"
	)
	_check("정원" in stage_before and stage.text == stage_before, "교체 실패 뒤 실제 무대를 되돌린다")
	await process_frame
	_press_retry(view)
	_check(
		(
			store.attempts == 2
			and "동굴" in stage.text
			and view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "기억"
		),
		"재시도 버튼으로 쓰기를 복구하고 무대와 엔딩까지 진행한다"
	)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(
		saved is Dictionary and saved.get("clues") == ["시험표식", "옛표식"],
		"재시도 성공 뒤 기존 및 신규 ID를 모두 저장한다"
	)
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "교체 실패 시험 파일을 정리한다")


func _retry_music(path: String) -> void:
	var program := PROGRAM.duplicate(true)
	var volume_effect := {"종류": "음량", "목표": 35, "시간": 0, "기다림": false}
	program["scenes"]["발견"] = [
		{"op": "음악", "값": "정원"},
		{"op": "선택", "값": [{"글": "조사"}]},
		{"op": "무대 연출", "값": volume_effect},
		{"op": "단서획득", "값": "시험표식"},
		{"op": "대사", "인물": null, "글": "발견"},
		{"op": "음악", "값": "동굴"},
		{"op": "엔딩", "값": "완료"},
	]
	for volumes: Array in [[35, 35], [0, 0], [100, 0], [35, 72]]:
		var initial: int = volumes[0]
		var target: int = volumes[1]
		program["stage_defaults"] = {"music_volume": initial}
		volume_effect["목표"] = target
		var gain := target / 100.0
		for fail_on: int in [0, 1]:
			var view := _new_view(path)
			view.play(program)
			var store := FailingInstall.new(path, DECLARATIONS, fail_on)
			view._clue_store = store
			var music: AudioStreamPlayer = view.get_node("Stage/Music")
			var stream := music.stream
			_check(
				music.playing and is_equal_approx(music.volume_linear, initial / 100.0),
				"초기 음악 음량 %d%%" % initial
			)
			_press_choice(view)
			if fail_on == 1:
				_check(store.attempts == 1 and not view.status.text.is_empty(), "첫 교체 실패를 보고한다")
				_check(
					music.stream == stream and is_equal_approx(music.volume_linear, gain),
					"재시도 대기 중 같은 곡과 바뀐 목표 음량 %d%% → %d%%를 유지한다" % [initial, target]
				)
				await process_frame
				_press_retry(view)
			_check(store.attempts == fail_on + 1 and view._clues.has("시험표식"), "단서 교체에 성공한다")
			_check(
				music.stream == stream and is_equal_approx(music.volume_linear, gain),
				"저장 성공 후 같은 곡과 음량 %d%%를 유지한다" % target
			)
			await process_frame
			_advance(view)
			_check(
				(
					view.status.text == "엔딩"
					and view._history.current["event"]["값"] == "완료"
					and music.stream != stream
					and is_equal_approx(music.volume_linear, gain)
				),
				"다음 곡도 이전 목표 음량 %d%%로 시작한다" % target
			)
			view.free()
			_check(DirAccess.remove_absolute(path) == OK, "음량 시험 파일을 정리한다")
	await create_timer(0.3).timeout


func _failed_second_install(path: String) -> void:
	var program := PROGRAM.duplicate(true)
	program["variables"] = COUNTER
	var choice := {
		"글": "조사",
		"조건": ["==", "단서.시험표식", false],
		"더함": {"조사횟수": 1},
		"이동": "동굴",
	}
	program["scenes"]["발견"] = [
		{"op": "배경", "값": "정원"},
		{"op": "선택", "값": [choice]},
	]
	program["scenes"]["동굴"] = [
		{"op": "배경", "값": "동굴"},
		{"op": "단서획득", "값": "시험표식"},
		{"op": "단서획득", "값": "옛표식"},
		{"op": "엔딩", "값": "완료"},
	]
	var view := _new_view(path)
	var probe := _probe_stage(view)
	view.play(program)
	var store := FailingInstall.new(path, DECLARATIONS, 2)
	view._clue_store = store
	_press_choice(view)
	_check(
		(
			store.attempts == 2
			and "교체할 수 없습니다" in view.status.text
			and store.load_clues().get("clues") == {"시험표식": true}
			and view._clues == {"시험표식": true}
		),
		"두 번째 교체가 실패해도 먼저 저장한 단서 하나는 보존한다"
	)
	await process_frame
	_press_retry(view)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(
		(
			store.attempts == 3
			and view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "완료"
			and view._history.current.get("state") == {"조사횟수": 1}
			and saved is Dictionary
			and saved.get("clues") == ["시험표식", "옛표식"]
		),
		"이미 조건이 바뀐 선택을 다시 실행하지 않고 두 번째 단서만 저장한다"
	)
	_check(probe.backgrounds == ["정원", "동굴"], "이미 실행된 무대 명령을 재실행하지 않는다")
	view.free()
	_check(DirAccess.remove_absolute(path) == OK, "연속 획득 시험 파일을 정리한다")


func _failed_initial_write(directory: String) -> void:
	var path := directory.path_join("clues.json")
	var program := PROGRAM.duplicate(true)
	program["variables"] = COUNTER
	program["scenes"]["발견"] = [
		{"op": "더함", "값": {"조사횟수": 1}},
		{"op": "배경", "값": "동굴"},
		{"op": "단서획득", "값": "시험표식"},
		{"op": "대사", "인물": null, "글": "첫_대사"},
		{"op": "이동", "값": "갈림길"},
	]
	var view := _new_view(path)
	var probe := _probe_stage(view)
	view.play(program)
	_check(
		"임시 파일" in view.status.text and view._history.current.is_empty(),
		"첫 대기점 전 저장 실패도 보고하고 이어갈 위치를 대기한다"
	)
	await process_frame
	_press_retry(view)
	_check(
		"임시 파일" in view.status.text and view._clues.is_empty() and not FileAccess.file_exists(path),
		"쓰기가 계속 실패하는 동안 오류와 미획득 상태를 유지한다"
	)
	if _check(DirAccess.make_dir_absolute(directory) == OK, "쓰기 경로를 복구한다"):
		await process_frame
		_press_retry(view)
		var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
		_check(
			(
				body.is_visible_in_tree()
				and body.text == "첫_대사"
				and view.status.text.is_empty()
				and view._history.current.get("state") == {"조사횟수": 1}
				and view._clue_store.load_clues().get("clues") == {"시험표식": true}
			),
			"쓰기 복구 뒤 일반 상태를 보존하며 첫 대사까지 이어간다"
		)
		_check(probe.backgrounds == ["동굴"], "시작 구간의 무대 명령을 재실행하지 않는다")
		await process_frame
		_advance(view)
		_check(
			view.status.text == "엔딩" and view._history.current["event"]["값"] == "기억",
			"첫 대사 이후에도 정상적으로 진행한다"
		)
		_check(DirAccess.remove_absolute(path) == OK, "시작 구간 시험 파일을 정리한다")
		_check(DirAccess.remove_absolute(directory) == OK, "복구한 시험 경로를 정리한다")
	view.free()


func _probe_stage(view: View) -> StageProbe:
	var probe := StageProbe.new()
	view.add_child(probe)
	view.parts.append(probe)
	return probe


func _press_retry(view: View) -> void:
	var retry: Button = view.get_node("RetryClue")
	var options: Control = view.get_node("Dialogue/Options")
	if _check(
		retry.is_visible_in_tree() and not retry.disabled and not options.is_visible_in_tree(),
		"이미 완료한 선택 대신 단서 저장 재시도 입력을 제공한다"
	):
		retry.pressed.emit()


func _press_choice(view: View) -> void:
	var margin: Control = view.get_node("Dialogue/Options/Margin")
	var choices := margin.get_child(0) if margin.get_child_count() == 1 else null
	var button: Button
	if choices != null and choices.get_child_count() == 1:
		button = choices.get_child(0) as Button
	if _check(
		button != null and button.is_visible_in_tree() and button.text == "조사", "선택지가 조작 가능하다"
	):
		button.pressed.emit()


func _invalid_files(path: String) -> void:
	var invalid := {
		'{"version":': "JSON",
		'{"version":2,"clues":[]}': "버전",
		'{"version":1,"clues":["시험표식","미선언"]}': "미선언",
		'{"version":1,"clues":["시험표식","시험표식"]}': "중복",
	}
	for contents: String in invalid:
		if not _write(path, contents):
			return
		var view := _new_view(path)
		var result := await view.play(PROGRAM)
		_check(
			invalid[contents] in view.status.text and result.get("error") == view.status.text,
			"잘못된 단서 파일의 원인을 표시한다: " + invalid[contents]
		)
		_check(view._clues.is_empty() and view._history.current.is_empty(), "일부만 읽고 진행하지 않는다")
		_check(FileAccess.get_file_as_string(path) == contents, "손상된 원본은 그대로 둔다")
		view.free()
	_check(DirAccess.remove_absolute(path) == OK, "손상 파일 시험을 정리한다")


func _invalid_during_play(path: String) -> void:
	var with_nul := '{"version":1,"clues":[]}'.to_utf8_buffer()
	with_nul.append(0)
	with_nul.append_array("trailing".to_utf8_buffer())
	var duplicate := '{"version":1,"clues":["미선언"],"clues":[]}'.to_utf8_buffer()
	var escaped_key := '{"version":1,"\\u0076ersion":1}'.to_utf8_buffer()
	var program := PROGRAM.duplicate(true)
	program["scenes"]["발견"].pop_front()
	for contents: PackedByteArray in [with_nul, duplicate, escaped_key]:
		var view := _new_view(path)
		view.play(program)
		if _write_bytes(path, contents):
			await process_frame
			_advance(view)
			_check("JSON" in view.status.text and view._clues.is_empty(), "손상 파일을 보고하고 획득을 취소한다")
			_check(FileAccess.get_file_as_bytes(path) == contents, "획득을 시도해도 원본 바이트를 보존한다")
			_check(DirAccess.remove_absolute(path) == OK, "진행 중 손상된 시험 파일을 정리한다")
		view.free()


func _write(path: String, contents: String) -> bool:
	return _write_bytes(path, contents.to_utf8_buffer())


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "시험 파일을 연다"):
		return false
	var written := file.store_buffer(bytes)
	file.close()
	return _check(written, "시험 파일을 다 쓴다")


func _new_view(path: String) -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.clues_path = path
	root.add_child(view)
	view.playback_settings.instant_text = true
	return view


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _timeout() -> void:
	push_error("전역 단서 저장 시험 시간 초과")
	quit(1)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
