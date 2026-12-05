extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Stage = preload("res://scenes/dialogue/stage.gd")
const ClueStore = preload("res://dialogue/clues.gd")
const FINISH := {"op": "엔딩", "값": "끝"}
const CHOICE := {"op": "선택", "값": [{"글": "pick"}]}
const MODULE_PROGRAM := "res://tests/dialogue/fixtures/module_step/program.json"


class CountingClues:
	extends ClueStore

	var writes := 0

	func save_clues(current: Dictionary, next: Dictionary) -> String:
		writes += 1
		return super.save_clues(current, next)


var _view: View
var _stage: Stage
var _line: Control
var _body: Label
var _skip: Button
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	await _wait_parallel_and_auto()
	_skip_all()
	await _read_only_boundaries()
	await _toggle_read_only_during_wait()
	_read_only_before_module()
	_read_only_clue_order()
	await _restore_and_leave()
	if _failures == 0:
		print("무대 연출 진행 검사 통과")
	quit(0 if _failures == 0 else 1)


func _wait_parallel_and_auto() -> void:
	_new_view()
	_view.playback_settings.auto_advance = true
	(
		_view
		. play(
			_program(
				[
					_effect("대기", 0),
					_fade("밤", true),
					_effect("음악 시작", 100000, {"음악": "아침"}),
					_say("first"),
					FINISH,
				]
			)
		)
	)
	var fade := _active("background")
	if fade != null:
		_check(not _line.visible and _view._history.current.is_empty(), "기다리는 동안에는 대기점을 만들지 않는다")
		_advance()
		_tick(20.0)
		_check(
			not _line.visible and not _stage._effects.has("music"),
			"대기 중에는 클릭·자동 진행·후속 연출이 진행하지 않는다"
		)
		fade.tween.custom_step(10.0)
		_check(not _line.visible, "전환이 끝나기 전에는 대사가 보이지 않는다")
		fade.tween.custom_step(91.0)
		_check(_line.visible and _stage._effects.has("music"), "전환 완료 뒤에는 음악과 대사를 병행한다")
		_advance()
		fade.completed.emit()
		_check(_at(3) and _body.visible_characters == 0, "완료 프레임의 클릭과 중복 신호가 대사를 진행하지 않는다")
		await process_frame
		_tick(20.0)
		_check(_at(3) and _body.visible_characters == -1, "마지막 글자 표시 전에는 자동 대기 시간을 세지 않는다")
		_tick(1.9)
		_check(_at(3), "마지막 글자를 표시한 뒤 대기 시간을 채운다")
		_tick(0.2)
		_check(_at(4), "대기 시간을 채우면 자동으로 진행한다")
		var music := _active("music")
		if music != null:
			var stale := music.tween
			_view.play(_program([_effect("대기", 100000), FINISH]))
			music.completed.emit()
			_check(
				not stale.is_valid() and _view._history.current.is_empty(),
				"새 게임은 이전 재생을 취소하고 새 대기에 옛 완료를 쓰지 않는다"
			)
			_stage.finish_effects()
	_view.free()
	# 곡을 정지한 뒤 오디오 서버가 종료를 처리할 시간을 준다.
	await create_timer(0.3).timeout


func _skip_all() -> void:
	_new_view()
	(
		_view
		. play(
			_program(
				[
					_fade("밤", false),
					_effect("대기", 100000),
					_fade("낮", true),
					_effect("대기", 100000),
					CHOICE,
					FINISH,
				]
			)
		)
	)
	var fade := _active("background")
	var wait := _active("wait")
	if fade != null and wait != null:
		var prior := fade.tween
		var pending := wait.tween
		var mode: OptionButton = _view.get_node("Dialogue/PlaybackControls/SkipMode")
		mode.select(1)
		mode.item_selected.emit(1)
		_check(_skip.is_visible_in_tree(), "첫 연출을 기다리는 동안에도 전체 스킵을 켤 수 있다")
		_skip.button_pressed = true
		_check(not prior.is_valid() and not pending.is_valid(), "전체 스킵은 병행 연출과 현재 대기를 끝낸다")
		_check(
			_stage._effects.is_empty() and _stage._shown_background == "낮",
			"전체 스킵은 이후 연출도 순서대로 끝 상태를 적용한다"
		)
		wait.completed.emit()
		_check(_at(4) and not _skip.button_pressed, "전체 스킵과 늦은 완료가 선택을 넘기지 않는다")
		_choose()
		_check(_at(5), "응답을 받아야 선택을 진행한다")
	_view.free()


func _read_only_boundaries() -> void:
	for boundary: Dictionary in [_say("unread"), CHOICE, FINISH]:
		_new_view()
		_view._read_history.confirm("intro")
		_view._read_history.confirm("read")
		(
			_view
			. play(
				_program(
					[
						_say("intro"),
						_fade("밤", true),
						_effect("대기", 100000),
						{"op": "배경", "값": "복도"},
						_say("read"),
						_fade("낮", true),
						boundary,
						FINISH,
					]
				)
			)
		)
		_skip.button_pressed = true
		_tick(0.01)
		_check(
			_at(4) and _stage._effects.is_empty() and _stage._shown_background == "복도",
			"읽은 대사 앞의 연출은 대기 없이 순서대로 적용한다"
		)
		await process_frame
		_tick(0.01)
		var fade := _active("background")
		_check(_at(4) and not _line.visible, "미독·선택·엔딩 앞에서는 연출을 실제로 기다린다")
		if fade != null:
			fade.tween.custom_step(101.0)
			_check(_at(6), "연출이 완료된 뒤에만 다음 대기점에 도착한다")
		await process_frame
		_tick(0.01)
		_check(_at(6) and not _skip.button_pressed, "미독 대사·선택·엔딩에서 읽은 대사 스킵이 끝난다")
		_view.free()


func _toggle_read_only_during_wait() -> void:
	for boundary: Dictionary in [_say("read"), _say("unread"), CHOICE, FINISH]:
		_new_view()
		_view.playback_settings.instant_text = true
		_view._read_history.confirm("read")
		var commands := [
			_effect("번쩍임", 100000, {"색": "#FFFFFF", "밝기": 10}),
			_say("intro"),
			_fade("밤", false),
			_effect("대기", 100000),
			_effect("흔들림", 100000, {"폭": 2}, true),
			boundary,
			_say("last"),
			FINISH,
		]
		_view.play(_program(commands))
		_advance()
		var wait := _active("wait")
		if wait == null:
			_view.free()
			continue
		var pending := wait.tween
		_skip.button_pressed = true
		if boundary.get("글") == "read":
			_check(
				not pending.is_valid() and _at(5) and _stage._effects.keys() == ["flash"],
				"읽은 대사 앞에서 스킵을 켜면 현재 구간만 즉시 끝낸다"
			)
			await process_frame
			_tick(0.01)
			await process_frame
			_tick(0.01)
			_check(_at(6) and not _skip.button_pressed, "이어지는 미독 대사에서 스킵을 멈춘다")
		else:
			_check(pending.is_valid() and _at(1), "미독·선택·엔딩 앞에서 스킵을 켜도 현재 대기를 유지한다")
			pending.custom_step(101.0)
			var shake := _active("shake")
			if shake != null:
				_check(_at(1), "미독·선택·엔딩 앞의 후속 연출도 기다린다")
				shake.tween.custom_step(101.0)
				_check(_at(5), "후속 연출을 마치고 다음 대기점에 도착한다")
		_view.free()


func _read_only_before_module() -> void:
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(MODULE_PROGRAM))
	if not _check(program is Dictionary, "플레이 대기 시험 대본을 읽는다"):
		return
	program["scenes"]["시작"].push_front(_effect("대기", 100000))
	program["scenes"]["표식발견"].push_front(_say("read"))
	program["scenes"]["갈림길"].push_front(_say("unread"))
	_new_view()
	_view._read_history.confirm("read")
	var title_requests: Array[bool] = []
	_view.title_requested.connect(title_requests.append.bind(true))
	_view.play(program)
	var wait := _active("wait")
	if wait != null:
		var pending := wait.tween
		_skip.button_pressed = true
		_check(pending.is_valid() and not _line.visible, "플레이 응답 전에는 읽은 대사로 앞당기지 않는다")
		_view.get_node("HistoryControls/ReturnToTitle").pressed.emit()
		_view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
		wait.completed.emit()
		_check(
			(
				title_requests.size() == 1
				and not pending.is_valid()
				and _view._history.current.is_empty()
			),
			"미리 읽기를 마친 뒤 타이틀로 돌아가 연출을 취소할 수 있다"
		)
	_view.free()


func _read_only_clue_order() -> void:
	var directory := ProjectSettings.globalize_path("res://../build").simplify_path().path_join(
		"stage-effect-clues-%d" % OS.get_process_id()
	)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "단서 시험 경로를 만든다"):
		return
	var path := directory.path_join("clues.json")
	var program := _program(
		[
			_say("intro"),
			_effect("대기", 100000),
			{"op": "단서획득", "값": "표식"},
			{"op": "분기", "값": [{"조건": ["==", "단서.표식", true], "이동": "발견"}, {"이동": "이전"}]},
		]
	)
	program["clues"] = {"표식": {}}
	program["scenes"]["발견"] = [_say("found"), FINISH]
	program["scenes"]["이전"] = [_say("already_read"), FINISH]
	for cancel: bool in [true, false]:
		_new_view()
		_view.clues_path = path
		_view._read_history.confirm("intro")
		_view._read_history.confirm("already_read")
		_view.play(program)
		var store := CountingClues.new(path, program["clues"])
		_view._clue_store = store
		_skip.button_pressed = true
		_tick(0.01)
		var wait := _active("wait")
		_check(
			store.writes == 0 and _view._clues.is_empty() and not FileAccess.file_exists(path),
			"미리 계산한 단서로 분기하되 앞선 대기가 끝날 때까지 획득을 확정하지 않는다"
		)
		if wait != null:
			if cancel:
				_view.get_node("HistoryControls/ReturnToTitle").pressed.emit()
				_view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
				wait.completed.emit()
				_check(
					(
						store.writes == 0
						and _view._clues.is_empty()
						and not FileAccess.file_exists(path)
					),
					"대기를 취소하면 그 뒤의 단서는 파일과 메모리에 남지 않는다"
				)
			else:
				wait.tween.custom_step(101.0)
				wait.completed.emit()
				_check(
					(
						store.writes == 1
						and store.load_clues().get("clues") == {"표식": true}
						and _view._clues == {"표식": true}
						and _line.visible
						and _body.text == "found"
					),
					"정상 완료 뒤에만 단서를 한 번 저장하고 미독 대사에 도착한다"
				)
		_view.free()
	_check(DirAccess.remove_absolute(path) == OK, "시험 단서 파일을 정리한다")
	_check(DirAccess.remove_absolute(directory) == OK, "단서 시험 경로를 정리한다")


func _restore_and_leave() -> void:
	var directory := ProjectSettings.globalize_path("res://../build").simplify_path().path_join(
		"stage-effect-playback-%d" % OS.get_process_id()
	)
	_new_view(directory)
	_view.playback_settings.instant_text = true
	_view.play(_program([_say("one"), _say("two"), _effect("대기", 100000), FINISH]), "test-hash")
	_view._save_slot(1)
	var path := directory.path_join("1.json")
	var saved := FileAccess.get_file_as_string(path)
	_check(not saved.is_empty(), "복원할 슬롯을 만든다")
	_advance()
	await process_frame
	_advance()
	var old := _active("wait")
	if old != null:
		_view._save_slot(1)
		_check(
			_at(1) and FileAccess.get_file_as_string(path) == saved, "연출 대기는 대기점이나 새 저장을 만들지 않는다"
		)
		_view._load_slot(2)
		_check(_stage._effects.get("wait") == old, "불러오기에 실패하면 진행 중인 연출을 유지한다")
		var spanning := old.tween
		_view._load_slot(1)
		old.completed.emit()
		_check(
			not spanning.is_valid() and _at(0) and _line.visible, "불러오면 대기를 취소하고 늦은 완료로 진행하지 않는다"
		)
		await process_frame
		_advance()
		await process_frame
		_advance()
		var newer := _active("wait")
		if newer != null:
			old.completed.emit()
			_check(_stage._effects.get("wait") == newer and _at(1), "이전 연출의 늦은 완료가 새 기다림을 마치지 않는다")
			var pending := newer.tween
			_check(_view.rewind(), "연출 대기 중에도 되감기를 요청할 수 있다")
			newer.completed.emit()
			_check(
				not pending.is_valid() and _at(0) and _line.visible, "되감으면 대기를 취소하고 늦은 완료로 진행하지 않는다"
			)
			await process_frame
			_advance()
			await process_frame
			_advance()
			var last := _active("wait")
			if last != null:
				pending = last.tween
				_view.get_node("HistoryControls/ReturnToTitle").pressed.emit()
				_view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
				last.completed.emit()
				_check(
					not pending.is_valid() and _at(1) and not _line.visible,
					"타이틀 복귀는 대기를 취소하고 대본을 진행하지 않는다"
				)
	_view.free()
	_check(DirAccess.remove_absolute(path) == OK, "시험 슬롯을 정리한다")
	_check(DirAccess.remove_absolute(directory) == OK, "시험 경로를 정리한다")


func _new_view(slots_path := "") -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.slots_path = slots_path
	root.add_child(_view)
	_stage = _view.get_node("Stage")
	_line = _view.get_node("Dialogue/Line")
	_body = _line.get_node("Margin/Text/Body")
	_skip = _view.get_node("Dialogue/PlaybackControls/Skip")


func _program(commands: Array) -> Dictionary:
	return {"entry": "시작", "variables": {}, "characters": {}, "scenes": {"시작": commands}}


func _effect(kind: String, duration: int, extra := {}, waits := false) -> Dictionary:
	var value := {"종류": kind, "시간": duration}.merged(extra)
	if kind != "대기":
		value["기다림"] = waits
	return {"op": "무대 연출", "값": value}


func _fade(id: String, waits: bool) -> Dictionary:
	return _effect("전환", 100000, {"배경": id, "색": "#123456"}, waits)


func _say(key: String) -> Dictionary:
	return {"op": "대사", "인물": null, "글": key}


func _at(index: int) -> bool:
	return _view._history.current.get("cursor", {}).get("index") == index


func _active(channel: String) -> Stage.EffectPlayback:
	var effect: Stage.EffectPlayback = _stage._effects.get(channel)
	_check(effect != null and effect.tween != null, "재생 중인 연출이 있다: " + channel)
	return effect


func _advance() -> void:
	_line.get_node("Margin/Text/Advance").pressed.emit()
	_view.get_node("Dialogue").set_process(false)


func _choose() -> void:
	var margin: Control = _view.get_node("Dialogue/Options/Margin")
	if _check(margin.get_child_count() == 1, "선택지를 표시한다"):
		margin.get_child(0).get_child(0).pressed.emit()


func _tick(delta: float) -> void:
	var panel: Control = _view.get_node("Dialogue")
	panel._process(delta)
	panel.set_process(false)


func _check(condition: bool, label: String) -> bool:
	if not condition:
		_failures += 1
		push_error(label)
	return condition
