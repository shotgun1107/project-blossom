extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const LinesStub = preload("res://tests/dialogue/fixtures/module_session/lines_stub.gd")
const LINES_SCENE := "res://tests/dialogue/fixtures/module_session/lines_stub.tscn"
const SLOT_UI := "Slots/Margin/Layout/"
const RETURN := "HistoryControls/ReturnToTitle"
const FRAGMENT := "module line"


class LatePart:
	extends Part
	signal release

	func run_line(line: Dictionary) -> void:
		if line["글"] == FRAGMENT:
			await release


var _directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
	"slot-integration-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _restore_during_effects()
	await _restore_during_module()
	for label: String in ["missing", "corrupt", "save", "title", "valid"]:
		await _slot_button_input(label, LinesStub.PollMode.NONE)
	for mode: LinesStub.PollMode in [LinesStub.PollMode.PROCESS, LinesStub.PollMode.PHYSICS]:
		await _slot_button_input("missing", mode)
		await _slot_button_input("valid", mode)
	await _autosave_and_clues(false)
	await _autosave_and_clues(true)
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로를 정리한다")
	if _failures == 0:
		print("특수 슬롯·무대 연출·단서 통합 검사 통과")
	quit(0 if _failures == 0 else 1)


func _restore_during_effects() -> void:
	var scenes := {
		"시작":
		[
			{"op": "배경", "값": "낮"},
			_say("first"),
			_say("checkpoint"),
			_effect({"종류": "번쩍임", "기다림": false, "색": "#FFFFFF", "밝기": 50}),
			_effect({"종류": "전환", "기다림": true, "배경": "밤", "색": "#000000"}),
			_say("after"),
			{"op": "엔딩", "값": "끝"},
		]
	}
	var title := _new_title("effects", scenes)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	var initial_auto := FileAccess.get_file_as_string(auto_path)
	_press_key(KEY_F5)
	var quick := FileAccess.get_file_as_string(quick_path)
	_check(not quick.is_empty() and quick == initial_auto, "첫 대사에서 빠른·자동 슬롯을 만든다")
	var stage := view.get_node("Stage") as Stage
	for mode: String in ["F9", "자동", "타이틀"]:
		await process_frame
		_advance(view)
		await process_frame
		_advance(view)
		var fade: Stage.EffectPlayback = stage._effects.get("background")
		var flash: Stage.EffectPlayback = stage._effects.get("flash")
		if not _check(fade != null and flash != null, "전환 대기와 번쩍임이 병행 중이다: " + mode):
			break
		var pending := fade.tween
		var parallel := flash.tween
		var checkpoint := view._history.current
		_check(
			(
				checkpoint.get("event", {}).get("글") == "checkpoint"
				and not view.get_node("Dialogue/Line").visible
			),
			"연출 대기에서 마지막 대기점을 유지한다"
		)
		if mode == "F9":
			_press_key(KEY_F5)
			_check(
				(
					FileAccess.get_file_as_string(quick_path) == quick
					and "무대 연출" in view.get_node("SaveMessage").text
				),
				"연출을 기다리는 동안 F5로 빠른 슬롯을 덮어쓸 수 없다"
			)
			_press_key(KEY_F9)
		elif mode == "자동":
			view.get_node("HistoryControls/OpenSlots").pressed.emit()
			view.get_node(SLOT_UI + "Auto/Load").pressed.emit()
			_check(not view.get_node("Slots").visible, "게임 중 자동 슬롯 불러오기가 성공한다")
		else:
			var backup := auto_path + ".bak"
			if not _block_auto(auto_path):
				break
			view.get_node(RETURN).pressed.emit()
			await process_frame
			if not _check(is_instance_valid(view), "자동 저장 실패 때 대사 화면을 유지한다"):
				break
			_check(
				(
					pending.is_valid()
					and parallel.is_valid()
					and view._history.current == checkpoint
					and FileAccess.get_file_as_string(backup) == initial_auto
					and "자동" in view.get_node("SaveMessage").text
				),
				"복귀 직전 쓰기에 실패하면 재생과 기존 자동 저장을 보존한다"
			)
			_check(DirAccess.remove_absolute(auto_path) == OK, "자동 슬롯에 다시 쓸 수 있게 한다")
			view.get_node(RETURN).pressed.emit()
			_check(not pending.is_valid() and not parallel.is_valid(), "복귀 성공 즉시 모든 연출을 취소한다")
			fade.completed.emit()
			flash.completed.emit()
			_check(view._history.current == checkpoint, "복귀 중 늦은 완료로 진행하지 않는다")
			await process_frame
			_check(not title.has_node("DialogueView"), "타이틀로 돌아온다")
			var saved := FileAccess.get_file_as_string(auto_path)
			title.get_node("Menu/Buttons/Continue").pressed.emit()
			title.get_node(SLOT_UI + "Auto/Load").pressed.emit()
			var loaded := title.get_node_or_null("DialogueView") as View
			if _check(loaded != null, "타이틀에서 자동 슬롯을 이어한다"):
				_check(
					(
						loaded._history.current == checkpoint
						and loaded._history.previous.size() == 1
						and loaded.get_node("Stage")._effects.is_empty()
						and loaded.get_node("Stage")._shown_background == "낮"
						and not saved.is_empty()
						and FileAccess.get_file_as_string(auto_path) == saved
					),
					"타이틀 복귀 직전 대기점과 이력을 재생·재저장 없이 복원한다"
				)
			break
		fade.completed.emit()
		flash.completed.emit()
		_check(
			(
				not pending.is_valid()
				and not parallel.is_valid()
				and stage._effects.is_empty()
				and stage._shown_background == "낮"
				and _at(view, "first")
				and view._history.previous.is_empty()
				and FileAccess.get_file_as_string(auto_path) == initial_auto
			),
			"%s 복원은 재생을 버리고 늦은 완료와 자동 저장을 발생시키지 않는다" % mode
		)
	_finish(title)


func _restore_during_module() -> void:
	var request := {
		"모듈": "시험",
		"인자": {"층": 2, "즉시": false, "타이머": false},
		"받기": {},
	}
	var scenes := {
		"시작":
		[
			_say("first"),
			_say("checkpoint"),
			{"op": "플레이", "값": request},
			_say("after"),
			{"op": "엔딩", "값": "끝"},
		],
		"안내": [_say(FRAGMENT)],
	}
	var modules := {
		"시험":
		{
			"씬": LINES_SCENE,
			"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
			"대사조각": ["안내"],
			"결과": [LinesStub.SUCCESS],
		},
	}
	var title := _new_title("module", scenes, {}, modules)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var late := LatePart.new()
	view.add_child(late)
	view.parts.append(late)
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	_press_key(KEY_F5)
	var auto := FileAccess.get_file_as_bytes(auto_path)
	var quick := FileAccess.get_file_as_bytes(quick_path)
	_check(not quick.is_empty() and quick == auto, "모듈에 들어가기 전에 두 슬롯을 저장한다")
	var first := view._history.current.duplicate(true)
	for fragment: bool in [false, true]:
		await process_frame
		_advance(view)
		var checkpoint := view._history.current.duplicate(true)
		_check(_at(view, "checkpoint"), "슬롯에 없는 대사까지 진행한다")
		await process_frame
		_advance(view)
		var stub := view.get_node_or_null("ModuleHost/ModuleStub") as LinesStub
		if not _check(stub != null, "등록된 모듈 호출을 시작한다"):
			break
		var reason := "대사 조각 재생 중" if fragment else "플레이 모듈 진행 중"
		if fragment:
			stub.request_lines.emit("안내")
			view.playback_settings.auto_advance = true
			_check(stub.pauses == 1 and view._module_call.line_wait != null, "대사 조각을 재생한다")
		var call := view._module_call
		var line_wait := call.line_wait
		var message: Label = view.get_node("SaveMessage")
		_press_key(KEY_F5)
		_check(
			reason in message.text and FileAccess.get_file_as_bytes(quick_path) == quick,
			"F5는 이유를 알리고 기존 빠른 슬롯을 보존한다: " + reason
		)
		message.text = ""
		view.get_node(RETURN).pressed.emit()
		if not _check(not view._leaving, "복귀 직전 자동 저장을 거절하고 게임에 남는다: " + reason):
			break
		_check(
			(
				reason in message.text
				and FileAccess.get_file_as_bytes(auto_path) == auto
				and view._history.current == checkpoint
				and view._module_call == call
				and call.line_wait == line_wait
				and stub.turn.cancellations == 0
				and view.playback_settings.auto_advance == fragment
			),
			"자동 저장 거절은 슬롯·대기점·호출·재생을 바꾸지 않는다: " + reason
		)
		_press_key(KEY_F9)
		late.release.emit()
		stub.emit_late()
		_check(stub.turn.cancellations == 1 and stub.resumes == 0, "F9는 모듈을 한 번만 취소한다")
		await process_frame
		_check(
			(
				not is_instance_valid(stub)
				and view._module_call == null
				and view._history.current == first
				and view._history.previous.is_empty()
				and _at(view, "first")
				and not view.playback_settings.auto_advance
			),
			"F9는 호출과 조각을 취소하고 늦은 응답 없이 대사·상태·이력을 복원한다: " + reason
		)
	_finish(title)


func _slot_button_input(label: String, mode: LinesStub.PollMode) -> void:
	var request := {
		"모듈": "시험",
		"인자": {"층": 2, "즉시": false, "타이머": false},
		"받기": {"점수": {"더함": "호감"}},
	}
	var scenes := {
		"시작": [_say("first"), {"op": "플레이", "값": request}, {"op": "이동", "값": "발견"}],
		"발견": [{"op": "단서획득", "값": "표식"}, _say("found"), {"op": "엔딩", "값": "끝"}],
	}
	var modules := {
		"시험":
		{
			"씬": LINES_SCENE,
			"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
			"결과": [LinesStub.SUCCESS],
		},
	}
	var variables := {"호감": {"타입": "정수", "최소": 0, "최대": 10, "기본값": 0}}
	var context := "%s-%d" % [label, mode]
	var title := _new_title(context, scenes, {"표식": {}}, modules, variables)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	if label == "valid":
		_press_key(KEY_F5)
	elif label == "corrupt":
		_write(quick_path, "{")
	var auto := FileAccess.get_file_as_bytes(auto_path)
	var quick := FileAccess.get_file_as_bytes(quick_path)
	var first := view._history.current.duplicate(true)
	_advance(view)
	var stub := view.get_node_or_null("ModuleHost/ModuleStub") as LinesStub
	if not _check(stub != null, "버튼 입력 시험에서 지도 모듈을 연다: " + context):
		_finish(title)
		return
	var call := view._module_call
	stub.set_process(mode == LinesStub.PollMode.PROCESS)
	stub.set_physics_process(mode == LinesStub.PollMode.PHYSICS)
	var turn := stub.turn
	var accept := stub.accept
	var matches := {
		"missing": "파일이 없습니다",
		"corrupt": "JSON",
		"save": "플레이 모듈 진행 중",
		"title": "플레이 모듈 진행 중",
	}
	var keyboard := mode != LinesStub.PollMode.NONE
	var button: Button = view.get_node("Dialogue/QuickControls/Load")
	if label == "title":
		button = view.get_node(RETURN)
	elif label == "save":
		button = view.get_node("Dialogue/QuickControls/Save")
	await process_frame
	if keyboard:
		button.grab_focus()
	await _click_or_enter(button.get_global_rect().get_center(), keyboard)
	if label == "valid":
		_check(
			(
				turn.cancellations == 1
				and view._module_call == null
				and view._history.current["cursor"] == first["cursor"]
				and view._history.current["backlog"] == first["backlog"]
				and view._history.current["state"] == {"호감": 0}
				and view._history.previous.is_empty()
				and _at(view, "first")
				and accept.presses == 0
				and accept.releases == 0
				and not FileAccess.file_exists(view.clues_path)
			),
			"유효한 슬롯 버튼은 지도 입력 없이 한 번만 취소·복원한다: " + context
		)
	elif _check(is_instance_valid(stub) and view._module_call == call, "거절 후 호출 유지: " + context):
		var message: Label = view.get_node("SaveMessage")
		_check(
			(
				matches[label] in message.text
				and view._history.current == first
				and view._history.previous.is_empty()
				and FileAccess.file_exists(quick_path) == (label == "corrupt")
				and FileAccess.get_file_as_bytes(quick_path) == quick
				and not auto.is_empty()
				and FileAccess.get_file_as_bytes(auto_path) == auto
				and not FileAccess.file_exists(view.clues_path)
				and stub.inputs == 0
				and stub.releases == 0
				and accept.presses == 0
				and accept.releases == 0
			),
			"버튼 거절은 입력·진행·슬롯·단서를 바꾸지 않는다: " + context
		)
		if keyboard:
			button.release_focus()
		await _click_or_enter(root.get_visible_rect().get_center(), keyboard)
		_check(
			(
				view._module_call == null
				and _at(view, "found")
				and view._history.current["state"]["호감"] == 1
				and view._history.previous == [first]
				and view._clue_store.load_clues().get("clues") == {"표식": true}
				and FileAccess.get_file_as_bytes(auto_path) != auto
			),
			"다음 지도 입력만 결과·단서·자동 저장을 확정한다: " + context
		)
	_finish(title)


func _click_or_enter(position: Vector2, keyboard: bool) -> void:
	for pressed: bool in [true, false]:
		if keyboard:
			var enter := InputEventKey.new()
			enter.keycode = KEY_ENTER
			enter.physical_keycode = KEY_ENTER
			enter.pressed = pressed
			Input.parse_input_event(enter)
			Input.flush_buffered_events()
		else:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = position
			click.global_position = position
			click.pressed = pressed
			root.push_input(click, true)
		await physics_frame
		await process_frame
	for frame in range(3):
		await physics_frame
		await process_frame


func _autosave_and_clues(block_auto: bool) -> void:
	var scenes := {
		"시작": [_say("first"), {"op": "이동", "값": "다음"}],
		"다음": [{"op": "단서획득", "값": "표식"}, _say("found"), {"op": "엔딩", "값": "끝"}],
	}
	var title := _new_title("clues-%s" % block_auto, scenes, {"표식": {}})
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	var initial_auto := FileAccess.get_file_as_string(auto_path)
	_press_key(KEY_F5)
	var quick := FileAccess.get_file_as_string(quick_path)
	var clue_path := view.clues_path
	var checkpoint := view._history.current
	if _write(clue_path, "{"):
		_advance(view)
		_check(
			(
				"전역 단서" in view.status.text
				and FileAccess.get_file_as_string(clue_path) == "{"
				and view.get_node("RetryClue").visible
				and view._clues.is_empty()
				and view._history.current == checkpoint
				and view._history.previous.is_empty()
				and not initial_auto.is_empty()
				and FileAccess.get_file_as_string(auto_path) == initial_auto
			),
			"새 장면의 단서 쓰기에 실패하면 진행·이력·자동 슬롯을 확정하지 않는다"
		)
		_press_key(KEY_F5)
		_press_key(KEY_F9)
		_check(
			(
				not quick.is_empty()
				and FileAccess.get_file_as_string(quick_path) == quick
				and view.get_node("RetryClue").visible
				and not view.get_node("Dialogue/Line").visible
			),
			"단서 재시도 중 F5·F9는 슬롯이나 대기점을 바꾸지 않는다"
		)
		_check(DirAccess.remove_absolute(clue_path) == OK, "단서 파일을 복구한다")
		if not block_auto or _block_auto(auto_path):
			await process_frame
			view.get_node("RetryClue").pressed.emit()
			_check(
				(
					_at(view, "found")
					and view._history.previous.size() == 1
					and view._history.previous[0] == checkpoint
					and not view.get_node("RetryClue").visible
					and view.status.text.is_empty()
					and view._clue_store.load_clues().get("clues") == {"표식": true}
				),
				"복구 시 단서를 확정하고 첫 대기점까지 한 번만 진행한다"
			)
			if block_auto:
				_check(
					(
						"자동" in view.get_node("SaveMessage").text
						and FileAccess.get_file_as_string(auto_path + ".bak") == initial_auto
					),
					"자동 슬롯 쓰기가 막혀도 단서 확정을 되돌리거나 재시도하지 않는다"
				)
			else:
				var saved := View.read_slot_start(
					title.program_path, view.slots_path, SlotStore.AUTO
				)
				_check(
					(
						saved.has("history")
						and saved["history"].current == view._history.current
						and saved["history"].previous.size() == 1
						and not FileAccess.get_file_as_string(auto_path).contains("clues")
					),
					"단서 쓰기 복구 뒤에만 새 장면을 자동 저장하며 슬롯은 단서와 분리한다"
				)
	_finish(title)


func _new_title(
	label: String, scenes: Dictionary, clues := {}, modules := {}, variables := {}
) -> Title:
	var directory := _directory.path_join(label)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 전용 경로를 만든다"):
		return null
	var path := directory.path_join("program.json")
	var program := {
		"entry": "시작",
		"characters": {},
		"variables": variables,
		"assets": {"낮": {"종류": "배경"}, "밤": {"종류": "배경"}},
		"scenes": scenes,
		"clues": clues,
		"modules": modules,
	}
	if not _write(path, JSON.stringify(program)):
		return null
	var title := TitleScene.instantiate() as Title
	title.program_path = path
	title.data_directory = directory
	root.add_child(title)
	title.get_node("Menu/Buttons/OpenSettings").pressed.emit()
	title.get_node("Settings").setting_changed.emit("instant_text", true)
	title.get_node("Settings").close_requested.emit()
	return title


func _new_game(title: Title) -> View:
	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	_check(view != null, "타이틀에서 새 게임을 시작한다")
	return view


func _finish(title: Title) -> void:
	var directory := title.data_directory
	title.free()
	for relative: String in [
		"saves/auto.json",
		"saves/auto.json.bak",
		"saves/quick.json",
		"saves",
		"clues.json",
		"settings.json",
		"read.json",
		"program.json",
		"",
	]:
		var path := directory.path_join(relative)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			_check(DirAccess.remove_absolute(path) == OK, "시험 파일을 정리한다: " + relative)


func _block_auto(path: String) -> bool:
	return _check(
		(
			DirAccess.rename_absolute(path, path + ".bak") == OK
			and DirAccess.make_dir_absolute(path) == OK
		),
		"이전 파일을 보존하고 자동 슬롯 쓰기만 막는다"
	)


func _write(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "시험 파일을 연다: " + path):
		return false
	var written := file.store_string(contents)
	file.close()
	return _check(written, "시험 파일을 쓴다: " + path)


func _say(key: String) -> Dictionary:
	return {"op": "대사", "인물": null, "글": key}


func _effect(value: Dictionary) -> Dictionary:
	return {"op": "무대 연출", "값": value.merged({"시간": 100000})}


func _at(view: View, key: String) -> bool:
	return (
		view._history.current.get("event", {}).get("글") == key
		and view.get_node("Dialogue/Line").visible
	)


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _press_key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
