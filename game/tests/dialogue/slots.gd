extends SceneTree

const SlotStore = preload("res://dialogue/slots.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Part = preload("res://scenes/dialogue/part.gd")
const FIXTURE := "res://tests/dialogue/fixtures/slots/program.json"


class Reply:
	signal sent(choice: int)


class Probe:
	extends Part
	var requests: Array[Reply] = []
	var effects := 0

	func run_options(_options: Array) -> int:
		var reply := Reply.new()
		requests.append(reply)
		var choice: int = await reply.sent
		return choice

	func run_stage(change: Dictionary) -> void:
		if change["op"] == "효과음":
			effects += 1


var _failures := 0
var _path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "restore":
		_path = args[1]
		_check(await _restore_in_new_process(), "새 Godot 프로세스에서 복원 시험을 끝까지 실행한다")
		if _failures == 0:
			print("Slot restore and rewind passed")
		quit(0 if _failures == 0 else 1)
		return
	var directory := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	_path = directory.path_join("slots-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_recursive_absolute(_path) == OK, "시험 전용 경로를 만든다"):
		_check(await _round_trip(), "슬롯 왕복 시험을 끝까지 실행한다")
		_cleanup()
		await _special_slots()
		_cleanup()
		await _pages()
		_cleanup()
		await _compare()
		_cleanup()
	await create_timer(0.3).timeout
	if _failures == 0:
		print("세이브 슬롯 검사 통과")
	quit(0 if _failures == 0 else 1)


func _round_trip() -> bool:
	await process_frame
	var view := _new_view()
	view._change_setting("instant_text", true)
	view.play_file(FIXTURE)
	var intro: Dictionary = view._history.current
	_slot_button(view, 1, "Save", false)
	_check(not view._confirm.visible, "빈 슬롯에 처음 저장할 때는 확인하지 않는다")
	var first: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_slot_path(1)))
	_check(
		(
			first["save_version"] == 2
			and first["kind"] == "resume"
			and first["script_hash"] == FileAccess.get_sha256(FIXTURE)
		),
		"v2 편의 슬롯에 실행 JSON 바이트의 해시를 저장한다"
	)
	_close_slots(view)
	_advance(view)
	_choice(view, 0).pressed.emit()
	await process_frame
	var branch: Dictionary = view._history.current
	var previous: Array = view._history.previous.duplicate()
	var stage: Control = view.get_node("Stage")
	var centers := _centers(stage)
	_check(
		branch["state"]["점수"] == 2 and branch["stage"]["order"] == ["나", "가"], "선택 효과와 등장 순서가 바뀐다"
	)
	_slot_button(view, 2, "Save")
	_close_slots(view)
	_advance(view)
	_choice(view, 0).pressed.emit()
	_slot_button(view, 3, "Save")
	_close_slots(view)
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "우회",
		"두 번째 슬롯의 대사를 확인한 뒤 엔딩에 도착한다"
	)
	var read_before := FileAccess.get_file_as_string(_path.path_join("read.json"))
	var settings_before := FileAccess.get_file_as_string(_path.path_join("settings.json"))
	view.queue_free()
	await process_frame
	var output: Array = []
	var exit_code := (
		OS
		. execute(
			OS.get_executable_path(),
			[
				"--headless",
				"--path",
				ProjectSettings.globalize_path("res://"),
				"--script",
				"res://tests/dialogue/slots.gd",
				"--",
				"restore",
				_path,
			],
			output,
			true
		)
	)
	var child_log := str(output.front()) if not output.is_empty() else ""
	_check(
		(
			exit_code == 0
			and "Slot restore and rewind passed" in child_log
			and "ERROR:" not in child_log
		),
		"프로세스 재시작 후 되감기를 검사한다. 종료 코드 %d\n%s" % [exit_code, child_log]
	)

	view = _new_view()
	var probe := Probe.new()
	view.add_child(probe)
	view.parts.append(probe)
	view.play_file(FIXTURE)
	_advance(view)
	var stale_button := _choice(view, 0)
	var stale_reply := probe.requests.back() as Reply
	view.playback_settings.auto_advance = true
	var before_load := view._history.current
	var history_before_load := view._history.previous.duplicate()
	_slot_button(view, 2, "Load", false)
	_check(view._confirm.visible, "게임 중 불러오기 전에 확인한다")
	view._confirm.get_node("Layout/Buttons/No").pressed.emit()
	_check(
		(
			view.get_node("Slots").visible
			and view._history.current == before_load
			and view._history.previous == history_before_load
			and view.playback_settings.auto_advance
		),
		"불러오기를 취소하면 슬롯 창, 대사 상태, 이력과 자동 진행 설정을 유지한다"
	)
	_slot_button(view, 2, "Load")
	stale_button.pressed.emit()
	stale_reply.sent.emit(0)
	_check(
		(
			_same_snapshot(view._history.current, branch)
			and _same_snapshot(view._history.previous, previous)
		),
		"새 실행에서 현재 스냅샷과 이력을 교체한다"
	)
	stage = view.get_node("Stage")
	_check(
		stage.snapshot() == branch["stage"] and _centers(stage) == centers,
		"인물별 표정과 등장 순서 및 배치를 복원한다"
	)
	_check(
		probe.effects == 1 and stage.get_node("Sound").get_child_count() == 0,
		"이전 응답을 무효화하고 효과음을 재실행하지 않는다"
	)
	_check(
		not view.playback_settings.auto_advance and view.playback_settings.instant_text,
		"자동 진행만 끄고 다른 진행 설정은 유지한다"
	)
	_check(
		FileAccess.get_file_as_string(_path.path_join("read.json")) == read_before,
		"불러오기로 읽음 기록이 바뀌지 않는다"
	)
	_check(
		FileAccess.get_file_as_string(_path.path_join("settings.json")) == settings_before,
		"불러오기로 설정 파일이 바뀌지 않는다"
	)
	_check(
		view.rewind() and _choice(view, 1) != null and view._history.current["state"]["점수"] == 1,
		"새 실행에서도 선택 직전으로 되감는다"
	)
	_slot_button(view, 1, "Load")
	_check(
		_same_snapshot(view._history.current, intro) and view._history.previous.is_empty(),
		"이전 슬롯을 불러오면 현재 이력을 교체한다"
	)
	await process_frame
	_advance(view)
	_choice(view, 0).pressed.emit()
	view.get_node("Dialogue/PlaybackControls/Skip").button_pressed = true
	await process_frame
	await process_frame
	_check(_choice(view, 0) != null, "이전 슬롯에서도 다른 슬롯에서 읽은 대사를 스킵한다")
	_slot_button(view, 3, "Load")
	_check(view.status.text == "엔딩" and view._history.current["event"]["값"] == "우회", "엔딩 슬롯을 복원한다")
	_check(not view.get_node("Dialogue/PlaybackControls/Skip").button_pressed, "엔딩 복원에서도 스킵을 끈다")
	for reply in probe.requests:
		reply.sent.emit(-1)
	_corruption_cases(view)
	view.queue_free()
	await process_frame
	return true


func _special_slots() -> void:
	var view := _new_view()
	view.autosave_enabled = true
	view.playback_settings.instant_text = true
	view.play_file(FIXTURE)
	var auto_path := _path.path_join("saves/auto.json")
	var quick_path := _path.path_join("saves/quick.json")
	var intro := view._history.current
	var initial_auto := FileAccess.get_file_as_string(auto_path)
	var saved_auto := view._slot_store.load_slot(SlotStore.AUTO)
	_check(
		saved_auto.has("history") and _same_snapshot(saved_auto["history"].current, intro),
		"첫 장면의 첫 대사 입력 대기점에서 자동 저장한다"
	)

	view.playback_settings.auto_advance = true
	_press_key(KEY_F9)
	_check(
		(
			"빠른 저장 파일이 없습니다" in view.get_node("SaveMessage").text
			and view._history.current == intro
			and view._history.previous.is_empty()
			and view.playback_settings.auto_advance
			and not FileAccess.file_exists(quick_path)
		),
		"빠른 슬롯이 없으면 F9는 안내만 하고 게임과 파일을 바꾸지 않는다"
	)
	view.playback_settings.auto_advance = false
	_press_key(KEY_F5)
	_check(
		(
			FileAccess.file_exists(quick_path)
			and FileAccess.get_file_as_string(quick_path) == initial_auto
		),
		"F5는 같은 상태를 기존 슬롯 형식으로 빠른 슬롯에 저장한다"
	)
	_advance(view)
	_check(
		FileAccess.get_file_as_string(auto_path) == initial_auto, "같은 장면의 두 번째 대기점에는 자동 저장하지 않는다"
	)
	var choice := _choice(view, 0)
	if not _check(choice != null, "같은 장면의 선택지에 도착한다"):
		view.queue_free()
		await process_frame
		return
	var options_snapshot := view._history.current
	var previous := view._history.previous.duplicate()
	view.get_node("Dialogue/QuickControls/Save").pressed.emit()
	_check(view._confirm.visible, "기존 빠른 슬롯을 덮어쓰기 전에 확인한다")
	_check(FileAccess.get_file_as_string(quick_path) == initial_auto, "확인 전에는 빠른 슬롯을 유지한다")
	view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
	var quick_contents := FileAccess.get_file_as_string(quick_path)
	choice.pressed.emit()
	var branch := view._history.current
	var branch_auto := FileAccess.get_file_as_string(auto_path)
	saved_auto = view._slot_store.load_slot(SlotStore.AUTO)
	_check(
		(
			branch["cursor"]["scene"] == "우회"
			and branch_auto != initial_auto
			and saved_auto.has("history")
			and _same_snapshot(saved_auto["history"].current, branch)
		),
		"다음 장면의 첫 대사에서 같은 자동 슬롯을 교체한다"
	)

	var skip: Button = view.get_node("Dialogue/PlaybackControls/Skip")
	skip.button_pressed = true
	view.playback_settings.auto_advance = true
	var branch_history := view._history.previous.duplicate(true)
	_press_key(KEY_F9)
	_check(view._confirm.visible, "F9는 진행을 교체하기 전에 확인한다")
	_check(view._history.current == branch, "빠른 불러오기는 확인 전에 진행을 바꾸지 않는다")
	view._confirm.get_node("Layout/Buttons/No").pressed.emit()
	_check(
		(
			not view._confirm.visible
			and view._history.current == branch
			and view._history.previous == branch_history
			and view.playback_settings.auto_advance
			and skip.button_pressed
			and FileAccess.get_file_as_string(quick_path) == quick_contents
			and FileAccess.get_file_as_string(auto_path) == branch_auto
		),
		"F9 취소는 현재 대사·이력·재생 설정과 두 슬롯을 보존한다"
	)
	view.get_node("Dialogue/QuickControls/Load").pressed.emit()
	_check(view._confirm.visible, "빠른 불러오기 버튼도 같은 확인 창을 연다")
	view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
	_check(
		(
			_same_snapshot(view._history.current, options_snapshot)
			and _same_snapshot(view._history.previous, previous)
			and _choice(view, 1) != null
			and not view.playback_settings.auto_advance
			and not skip.button_pressed
		),
		"빠른 불러오기를 확인하면 선택지와 이력을 복원하고 스킵·자동 진행을 끈다"
	)
	_check(FileAccess.get_file_as_string(auto_path) == branch_auto, "불러오기로 자동 저장을 덮어쓰지 않는다")
	if _check(view._restore_slot(SlotStore.AUTO).is_empty(), "빠른 슬롯과 다른 대기점으로 옮긴다"):
		_quick_corruption_cases(view, quick_path, quick_contents)
	view.queue_free()
	await process_frame


func _quick_corruption_cases(view: View, path: String, contents: String) -> void:
	var original: Variant = JSON.parse_string(contents)
	if not _check(original is Dictionary, "빠른 저장 파일을 읽는다"):
		return
	var cases := [["{", "JSON"]]
	for row: Array in [
		["save_version", [3, false, "틀림", [], {}], "버전"],
		["kind", ["anchor", 17, false, [], {}], "종류"],
		["script_hash", [17, false, [], {}], "대본 해시"],
	]:
		for value: Variant in row[1]:
			var damaged: Dictionary = original.duplicate(true)
			damaged[row[0]] = value
			cases.append([JSON.stringify(damaged), row[2]])
	var history := view._history
	var current := history.current.duplicate(true)
	var previous := history.previous.duplicate(true)
	for entry: Array in cases:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not _check(file != null, "시험용 손상 파일을 연다"):
			return
		file.store_string(entry[0])
		file.close()
		_press_key(KEY_F9)
		var message: String = view.get_node("SaveMessage").text
		_check(
			(
				"빠른" in message
				and entry[1] in message
				and FileAccess.get_file_as_string(path) == entry[0]
				and view._history == history
				and history.current == current
				and history.previous == previous
			),
			"F9는 손상 원인을 안내하고 파일과 진행을 보존한다 (%s)" % entry[1]
		)


func _press_key(key: Key, window: Window = root) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		window.push_input(event, true)


func _restore_in_new_process() -> bool:
	var view := _new_view()
	view.play_file(FIXTURE)
	_slot_button(view, 2, "Load")
	_check(view._history.current["cursor"]["scene"] == "우회", "새 프로세스에서 슬롯의 분기를 복원한다")
	_check(view.rewind() and _choice(view, 1) != null, "새 프로세스에서 선택 직전으로 되감는다")
	view.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	return true


func _corruption_cases(view: View) -> void:
	var slot := _slot_path(2)
	var original := FileAccess.get_file_as_string(slot)
	var current := view._history.current
	var previous := view._history.previous.duplicate()
	var cases := [
		[["save_version"], 3, "버전"],
		[["script_hash"], "other", "해시"],
		[["current", "cursor", "index"], 400, "커서"],
		[["current", "next_cursor", "index"], 0, "다음 커서"],
		[["current", "state", "점수"], "2", "타입"],
		[["current", "state", "점수"], 3, "범위"],
		[["current", "stage", "order"], ["나", "나"], "무대"],
		[["history", 0, "backlog", 0, "substitutions"], [], "history[0]"],
	]
	for item: Array in cases:
		var data: Dictionary = JSON.parse_string(original)
		var parent: Variant = data
		var keys: Array = item[0]
		for index in range(keys.size() - 1):
			parent = parent[keys[index]]
		parent[keys.back()] = item[1]
		_bad_load(view, slot, JSON.stringify(data), item[2])
	_bad_load(view, slot, original.left(-1), "JSON")
	var swapped: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_slot_path(3)))
	var ending: Dictionary = swapped["current"]
	swapped["current"] = swapped["history"][0]
	swapped["history"][0] = ending
	_bad_load(view, slot, JSON.stringify(swapped), "history[0]")
	_check(
		(
			view._history.current == current
			and view._history.previous == previous
			and view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "우회"
		),
		"잘못된 슬롯은 현재 게임을 바꾸지 않는다"
	)
	var backup := _slot_path(1) + ".bak"
	if _check(DirAccess.rename_absolute(_slot_path(1), backup) == OK, "교체가 중단된 파일 배치를 만든다"):
		_slot_button(view, 1, "Load")
		_check(view._history.current["event"].get("글") == "history_intro", "교체 중단 뒤 이전 슬롯을 복원한다")
		_check(FileAccess.file_exists(backup), "교체 중단에서 복원한 원본을 보존한다")
		_check(DirAccess.rename_absolute(backup, _slot_path(1)) == OK, "시험 슬롯 파일 배치를 복구한다")
		_slot_button(view, 3, "Load")
	_check_overwrite(view)


func _check_overwrite(view: View) -> void:
	var slot := _slot_path(2)
	var original := FileAccess.get_file_as_string(slot)
	var backup := slot + ".bak"
	if not _check(DirAccess.rename_absolute(slot, backup) == OK, "백업만 남은 저장 슬롯을 만든다"):
		return
	_slot_button(view, 2, "Save", false)
	_check(view._confirm.visible, "백업만 남은 슬롯도 덮어쓰기 전에 확인한다")
	view._confirm.get_node("Layout/Buttons/No").pressed.emit()
	_check(
		(
			not FileAccess.file_exists(slot)
			and FileAccess.get_file_as_string(backup) == original
			and view.get_node("Slots").visible
		),
		"덮어쓰기를 취소하면 백업 원본과 슬롯 창을 유지한다"
	)
	if not _check(DirAccess.rename_absolute(backup, slot) == OK, "일반 저장 슬롯으로 되돌린다"):
		return

	_slot_button(view, 2, "Save", false)
	_check(
		view._confirm.visible and FileAccess.get_file_as_string(slot) == original,
		"일반 슬롯에서도 덮어쓰기 확인 전에는 원래 바이트를 유지한다"
	)
	var ending := view._history.current
	var history := view._history.previous.duplicate()
	view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
	_check(
		FileAccess.file_exists(slot) and FileAccess.get_file_as_string(slot) != original,
		"예를 누르면 일반 슬롯 파일을 교체한다"
	)
	_check(DirAccess.get_files_at(slot.get_base_dir()).size() == 3, "기존 슬롯을 교체한 뒤 임시 파일을 남기지 않는다")
	_close_slots(view)
	_slot_button(view, 1, "Load")
	_check(view._history.current["event"].get("글") == "history_intro", "복원 시험 전에 다른 대사로 이동한다")
	_slot_button(view, 2, "Load")
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "우회",
		"교체된 슬롯을 다시 읽을 수 있다"
	)
	_check(
		(
			_same_snapshot(view._history.current, ending)
			and _same_snapshot(view._history.previous, history)
		),
		"교체된 슬롯에서 엔딩 스냅샷과 이력을 복원한다"
	)


func _bad_load(view: View, path: String, contents: String, cause: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(contents)
	file.close()
	_slot_button(view, 2, "Load")
	var message: String = view.get_node("Slots/Margin/Layout/Message").text
	_check("슬롯 2" in message and cause in message, "손상 슬롯과 원인을 표시한다 (%s)" % cause)
	_check(FileAccess.get_file_as_string(path) == contents, "불러오기에 실패한 슬롯의 원본을 보존한다")
	_close_slots(view)


func _new_view() -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.read_path = _path.path_join("read.json")
	view.settings_path = _path.path_join("settings.json")
	view.slots_path = _path.path_join("saves")
	root.add_child(view)
	return view


func _slot_path(slot: int) -> String:
	return _path.path_join("saves/%d.json" % slot)


func _slot_button(view: View, slot: int, action: String, accept := true) -> void:
	if not view.get_node("Slots").visible:
		view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node("Slots/Margin/Layout/Slot%d/%s" % [slot, action]).pressed.emit()
	if accept and view._confirm.visible:
		view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()


func _close_slots(view: View) -> void:
	view.get_node("Slots/Margin/Layout/Close").pressed.emit()


func _choice(view: View, index: int) -> Button:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	return null if margin.get_child_count() == 0 else margin.get_child(0).get_child(index) as Button


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _centers(stage: Control) -> Array[float]:
	var result: Array[float] = []
	for node in stage.get_children():
		if node is Label and node.name != &"StageLabel" and node.visible:
			result.append(node.get_rect().get_center().x)
	return result


func _cleanup() -> void:
	var saves := _path.path_join("saves")
	for file in DirAccess.get_files_at(saves):
		DirAccess.remove_absolute(saves.path_join(file))
	DirAccess.remove_absolute(saves)
	for file in DirAccess.get_files_at(_path):
		DirAccess.remove_absolute(_path.path_join(file))
	DirAccess.remove_absolute(_path)


func _same_snapshot(actual: Variant, expected: Variant) -> bool:
	# JSON 수와 정수 상태는 표현 타입이 달라도 저장 형식에서는 동일하다.
	return JSON.parse_string(JSON.stringify(actual)) == JSON.parse_string(JSON.stringify(expected))


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition


func _pages() -> void:
	await process_frame
	var view := _new_view()
	view.play_file(FIXTURE)
	var window: Window = view.get_node("Slots")
	var row := window.get_node("Margin/Layout/Slot4")
	_press_key(KEY_S)
	_check(window.visible and window.title == "저장" and not row.visible, "S는 첫 번호 탭을 연다")
	_press_key(KEY_RIGHT, window)
	_check(row.visible and row.save.has_focus() and row.identifier == "04", "다음 탭은 04부터 시작한다")
	_press_key(KEY_ENTER, window)
	_check(FileAccess.file_exists(_slot_path(4)) and row.action == "덮어쓰기", "4번 칸 저장 결과를 바로 본다")
	_press_key(KEY_ESCAPE, window)
	var before := view._history.current.duplicate(true)
	var bad: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_slot_path(4)))
	bad.current.cursor.index = 999
	var file := FileAccess.open(_slot_path(5), FileAccess.WRITE)
	file.store_string(JSON.stringify(bad))
	file.close()
	var bytes := FileAccess.get_file_as_bytes(_slot_path(5))
	_press_key(KEY_L)
	_check(window.visible and row.restore.has_focus(), "L은 저장된 4번 칸을 연다")
	var broken := window.get_node("Margin/Layout/Slot5")
	var empty := window.get_node("Margin/Layout/Slot6")
	_check(broken.damaged and broken.restore.disabled and broken.reason != "", "읽기 실패와 원인을 표시한다")
	_press_key(KEY_S, window)
	_check(row.action == "덮어쓰기" and empty.action == "저장", "기존 칸과 빈 칸을 구별한다")
	_check(broken.damaged and broken.save.disabled and broken.action == "", "손상 칸을 덮어쓰지 않는다")
	_press_key(KEY_ESCAPE, window)
	_check(not window.visible, "Esc로 돌아간다")
	_check(
		view._history.current == before and FileAccess.get_file_as_bytes(_slot_path(5)) == bytes,
		"커서 오류 뒤 진행과 파일을 보존한다"
	)
	view.queue_free()
	await process_frame


func _compare() -> void:
	root.size = Vector2i(960, 540)
	await process_frame
	_check(DirAccess.make_dir_recursive_absolute(_path) == OK, "비교용 설정 경로를 만든다")
	var view := _new_view()
	view.play_file(FIXTURE)
	_press_key(KEY_A)
	_check(view.playback_settings.auto_advance, "A로 자동 진행을 켠다")
	_press_key(KEY_A)
	_press_key(KEY_K)
	_check(view.get_node("Dialogue/PlaybackControls/Skip").button_pressed, "K로 넘기기를 켠다")
	_press_key(KEY_K)
	var window: Window = view.get_node("Slots")
	var question := view._confirm
	var row := window.get_node("Margin/Layout/Slot1")
	_press_key(KEY_S)
	_press_key(KEY_ENTER, window)
	var old := FileAccess.get_file_as_bytes(_slot_path(1))
	await _damage_before_prompt(view, window, old)
	_press_key(KEY_ESCAPE, window)
	await process_frame
	_press_key(KEY_ENTER)
	if view._history.current.event.op == "대사":
		await process_frame
		_press_key(KEY_ENTER)
	var choice := view._history.current
	_check(choice.event.op == "선택", "두 번째 기록은 선택 대기점이다")
	_press_key(KEY_S)
	_press_key(KEY_ENTER, window)
	await process_frame
	var texts: Array[String] = []
	for label in question.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			texts.append(label.text)
	_check("지워질 기록" in texts and "새로 남길 기록" in texts and "대답을 고르는 중" in texts, "두 기록 비교")
	_check(question.get_node("Layout/Buttons/No").has_focus(), "취소가 기본 동작이다")
	var no := question.get_node("Layout/Buttons/No").get_child(0)
	var yes := question.get_node("Layout/Buttons/Yes").get_child(0)
	_check(no.hot() and not yes.hot(), "처음에는 취소에만 펜촉을 그린다")
	_press_key(KEY_RIGHT, question)
	_check(yes.hot() and not no.hot(), "오른쪽 키는 펜촉 하나를 덮어쓰기로 옮긴다")
	_press_key(KEY_LEFT, question)
	_check(no.hot() and not yes.hot(), "왼쪽 키는 펜촉 하나를 취소로 옮긴다")
	_press_key(KEY_ESCAPE, question)
	_check(
		row.save.has_focus() and old == FileAccess.get_file_as_bytes(_slot_path(1)),
		"취소 뒤 원본과 초점 유지"
	)
	_press_key(KEY_ENTER, window)
	var replaced := old + "\n".to_utf8_buffer()
	var file := FileAccess.open(_slot_path(1), FileAccess.WRITE)
	file.store_buffer(replaced)
	file.close()
	_press_key(KEY_RIGHT, question)
	_press_key(KEY_ENTER, question)
	_check(FileAccess.get_file_as_bytes(_slot_path(1)) == replaced, "비교 중 바뀐 원본은 덮어쓰지 않는다")
	_check("다시 확인" in window.get_node("Margin/Layout/Message").text, "원본 변경을 안내한다")
	window.size = Vector2i(960, 540)  # 헤드리스 창을 논리 해상도로 펴서 실제 행을 클릭한다.
	await process_frame
	_click_slot(row.save)
	await process_frame
	_click_slot(question.get_node("Layout/Buttons/Yes"))
	_check(row.save.has_focus() and row.excerpt == "대답을 고르는 중", "승인 후 저장한 행을 갱신한다")
	_press_key(KEY_ESCAPE, window)
	await process_frame
	_press_key(KEY_ENTER)
	_press_key(KEY_L)
	_press_key(KEY_ENTER, window)
	_check(question.visible, "불러오기 전 확인한다")
	_press_key(KEY_RIGHT, question)
	_press_key(KEY_ENTER, question)
	_check(not window.visible and _same_snapshot(view._history.current, choice), "선택 대기점을 복원한다")
	view.get_node("Dialogue/QuickControls/Backlog").grab_focus()
	_press_key(KEY_ENTER)
	await process_frame
	_check(view.get_node("Backlog").visible, "불러온 선택에서 기록을 연다")
	_press_key(KEY_TAB)
	_check(view.get_node("Backlog")._step.has_focus(), "기록의 한 줄 되감기를 선택한다")
	_press_key(KEY_ENTER)
	_check(view._history.current.event.op == "대사", "기록에서 복원한 선택 앞의 대사로 되감는다")
	_press_key(KEY_O)
	var settings: Window = view.get_node("Settings")
	_check(settings.visible, "O로 설정을 연다")
	settings.size = Vector2i(960, 540)
	await process_frame
	var speed: Range = settings._tuning.characters_per_second
	var old_speed := speed.value
	_click_slot(speed._plus)
	_check(speed.value > old_speed, "마우스로 글자 속도를 조절한다")
	_press_key(KEY_ESCAPE, settings)
	_check(not settings.visible and view._history.current.event.op == "대사", "원래 대사로 돌아온다")
	_check(view.playback_settings.characters_per_second == speed.value, "변경한 글자 속도를 유지한다")
	view.queue_free()
	await process_frame


func _click_slot(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		var window := button.get_window()
		while window != root:
			event.position += Vector2(window.position)
			window = window.get_parent().get_window()
		event.global_position = event.position
		event.pressed = down
		root.push_input(event, true)


func _damage_before_prompt(view: View, window: Window, old: PackedByteArray) -> void:
	var before := view._history.current.duplicate(true)
	var bad: Dictionary = JSON.parse_string(old.get_string_from_utf8())
	bad.current.cursor.index = 999
	var path := _slot_path(1)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(bad))
	file.close()
	var damaged := FileAccess.get_file_as_bytes(path)
	_press_key(KEY_ENTER, window)
	await process_frame
	var prompt := view._confirm
	var yes: Button = prompt.get_node("Layout/Buttons/Yes")
	_check(prompt.visible and not yes.visible and yes.disabled, "목록을 연 뒤 손상된 기록은 승인할 수 없다")
	var reason := false
	for label in prompt.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and "커서" in label.text:
			reason = true
	_check(reason, "덮어쓰기 대신 커서 오류를 보인다")
	_press_key(KEY_RIGHT, prompt)
	_press_key(KEY_ENTER, prompt)
	_check(not prompt.visible and window.visible, "닫으면 목록으로 돌아간다")
	_check(FileAccess.get_file_as_bytes(path) == damaged, "손상된 파일의 바이트를 보존한다")
	_check(view._history.current == before, "손상된 파일을 확인해도 진행을 보존한다")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(old)
	file.close()
