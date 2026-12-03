extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const SLOT_UI := "Slots/Margin/Layout/"
const RETURN := "HistoryControls/ReturnToTitle"

var _directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
	"slot-integration-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _restore_during_effects()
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


func _new_title(label: String, scenes: Dictionary, clues := {}) -> Title:
	var directory := _directory.path_join(label)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 전용 경로를 만든다"):
		return null
	var path := directory.path_join("program.json")
	var program := {
		"entry": "시작",
		"characters": {},
		"variables": {},
		"assets": {"낮": {"종류": "배경"}, "밤": {"종류": "배경"}},
		"scenes": scenes,
		"clues": clues,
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
