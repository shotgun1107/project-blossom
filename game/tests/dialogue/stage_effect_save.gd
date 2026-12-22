extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Stage = preload("res://scenes/dialogue/stage.gd")
const INITIAL := {
	"background": "낮",
	"music": "전주",
	"music_volume": 63,
	"expressions": {"나": "웃음", "가": "기본", "다": "기본"},
	"order": ["나", "가", "다"],
	"filters": [],
}
const PARALLEL := {
	"background": "밤",
	"music": "밤곡",
	"music_volume": 37,
	"expressions": {"나": "웃음", "다": "기본"},
	"order": ["나", "다"],
	"filters": [],
}

var _directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
	"stage-effect-save-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var _view: View
var _stage: Stage
var _music: AudioStreamPlayer
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.slots_path = _directory
	root.add_child(_view)
	_stage = _view.get_node("Stage")
	_music = _stage.get_node("Music")
	_view.playback_settings.instant_text = true
	_view.play(_program(), "stage-effect-test")
	await _round_trip()
	_view.free()
	for file: String in DirAccess.get_files_at(_directory):
		_check(DirAccess.remove_absolute(_directory.path_join(file)) == OK, "시험 슬롯을 정리한다")
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로를 정리한다")
	await create_timer(0.3).timeout
	if _failures == 0:
		print("무대 연출 저장과 복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _round_trip() -> void:
	var leaving: Label = _stage._actors["가"]["label"]
	_advance()
	for channel: String in ["actors", "music", "background"]:
		var active: Stage.EffectPlayback = _stage._effects.get(channel)
		if not _check(active != null and active.tween != null, "병행 연출 재생 중: " + channel):
			return
		active.tween.custom_step(25.0)
	_check(
		leaving.visible and _stage._shown_background == "낮" and _music.volume_linear > 0.37,
		"저장 시 실제 인물·배경·음량은 아직 연출 도중이다"
	)
	var line := _save(1)
	_check(
		line.get("current", {}).get("stage") == _json_stage(PARALLEL), "대사 슬롯은 퇴장한 인물을 제외한 끝 상태만 쓴다"
	)
	await process_frame
	_advance()
	var choice := _save(2)
	if not _check(_choice_button() != null and not choice.is_empty(), "선택 대기점에서 슬롯을 쓴다"):
		return
	_check(
		(
			choice["current"]["stage"] == _json_stage(PARALLEL)
			and choice["history"].size() == 2
			and choice["history"][0]["stage"] == _json_stage(INITIAL)
			and choice["history"][1]["stage"] == _json_stage(PARALLEL)
		),
		"선택과 이력에 각 대기점의 끝 상태를 보존한다"
	)
	_choice_button().pressed.emit()
	var ending := PARALLEL.merged({"music": ""}, true)
	var saved_end := _save(3)
	_check(
		_music.playing and saved_end.get("current", {}).get("stage") == _json_stage(ending),
		"페이드아웃 중 저장한 엔딩은 곡 없이 목표 음량을 보존한다"
	)
	var old_effects: Array = _stage._effects.values()
	var old_tweens: Array = old_effects.map(
		func(effect: Stage.EffectPlayback) -> Tween: return effect.tween
	)
	_stage._effects["shake"].tween.custom_step(100.0 / 12.0)
	_stage._effects["flash"].tween.custom_step(30.0)
	_check(
		not is_zero_approx(_stage.position.x) and _stage.get_node("Flash").color.a > 0.0,
		"불러오기 전 흔들림과 번쩍임이 보인다"
	)
	_reject_bad_volumes(choice)
	_view._load_slot(2)
	for effect: Stage.EffectPlayback in old_effects:
		effect.completed.emit()
	_check(
		(
			_choice_button() != null
			and old_tweens.all(func(tween: Tween) -> bool: return not tween.is_valid())
		),
		"불러오기는 연출을 취소하고 늦은 완료로 선택을 진행하지 않는다"
	)
	_check_restored(PARALLEL)
	_check(_view.rewind() and _at_line("parallel"), "저장한 퇴장 도중의 대사로 되감는다")
	_check_restored(PARALLEL)
	_check(_view.rewind() and _at_line("intro"), "연출 전 대사까지 되감는다")
	_check_restored(INITIAL)
	_view._load_slot(3)
	_check(
		_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "끝", "저장한 엔딩을 복원한다"
	)
	_check_restored(ending)
	_restore_legacy(choice)


func _reject_bad_volumes(choice: Dictionary) -> void:
	var checkpoint := _view._history.current
	var history := _view._history.previous.duplicate()
	var audio := _music.stream
	var active := _stage._effects.duplicate()
	for value: Variant in [-1, 101, 37.5, "37", true, null]:
		for target: String in ["current", "history[0]"]:
			var data := choice.duplicate(true)
			var snapshot: Dictionary = (
				data["current"] if target == "current" else data["history"][0]
			)
			snapshot["stage"]["music_volume"] = value
			var contents := JSON.stringify(data)
			if not _write_slot(4, contents):
				return
			_view._load_slot(4)
			var message: String = _view.get_node("Slots/Margin/Layout/Message").text
			_check(
				(
					target in message
					and "music_volume" in message
					and _view._history.current == checkpoint
					and _view._history.previous == history
					and _stage._effects == active
					and _music.stream == audio
					and FileAccess.get_file_as_string(_directory.path_join("4.json")) == contents
				),
				"잘못된 %s 음량(%s)은 진행·재생·슬롯을 바꾸지 않는다" % [target, str(value)]
			)


func _restore_legacy(choice: Dictionary) -> void:
	choice["current"]["stage"].erase("music_volume")
	choice["history"][1]["stage"].erase("music_volume")
	var legacy := PARALLEL.merged({"music_volume": 100}, true)
	if not _write_slot(4, JSON.stringify(choice)):
		return
	_view._load_slot(4)
	_check(_choice_button() != null, "음량 키가 없는 이전 슬롯의 선택을 불러온다")
	_check_restored(legacy)
	_check(_view.rewind() and _at_line("parallel"), "음량 키가 없는 이전 이력도 되감는다")
	_check_restored(legacy)
	_check(_view.rewind() and _at_line("intro"), "음량을 기록한 이력은 그대로 유지한다")
	_check_restored(INITIAL)


func _check_restored(expected: Dictionary) -> void:
	_check(
		(
			_stage.snapshot() == expected
			and _stage._shown_background == expected["background"]
			and _music.playing == (not expected["music"].is_empty())
			and is_equal_approx(_music.volume_linear, expected["music_volume"] / 100.0)
			and _stage._effects.is_empty()
			and is_zero_approx(_stage.position.x)
			and is_zero_approx(_stage.get_node("Transition").color.a)
			and is_zero_approx(_stage.get_node("Flash").color.a)
			and _stage.get_node("Sound").get_child_count() == 0
		),
		"끝 상태를 막·흔들림·효과음 없이 즉시 복원한다: %s" % str(expected)
	)
	var order: Array = expected["order"]
	for index in range(order.size()):
		var actor: Label = _stage._actors.get(order[index], {}).get("label")
		var center := _stage.size.x * (index + 1) / (order.size() + 1)
		_check(
			actor != null and is_equal_approx(actor.get_rect().get_center().x, center),
			"등장 순서대로 인물을 배치한다"
		)


func _program() -> Dictionary:
	var commands := [
		{"op": "배경", "값": "낮"},
		{"op": "음악", "값": "전주"},
		{"op": "등장", "값": {"인물": "나", "표정": "웃음"}},
		{"op": "등장", "값": {"인물": "가", "표정": "기본"}},
		{"op": "등장", "값": {"인물": "다", "표정": "기본"}},
		{"op": "대사", "인물": null, "글": "intro"},
		_effect("전환", {"배경": "밤", "색": "#000000"}),
		_effect("퇴장", {"인물": "가", "방향": "왼쪽"}),
		{"op": "음악", "값": "밤곡"},
		_effect("음량", {"목표": 37}),
		{"op": "대사", "인물": null, "글": "parallel"},
		{"op": "선택", "값": [{"글": "choose"}]},
		{"op": "효과음", "값": "문"},
		_effect("흔들림", {"폭": 20}),
		_effect("번쩍임", {"색": "#FFFFFF", "밝기": 70}),
		_effect("음악 정지"),
		{"op": "엔딩", "값": "끝"},
	]
	return {
		"entry": "시작",
		"scenes": {"시작": commands},
		"variables": {},
		"stage_defaults": {"music_volume": 63},
		"characters":
		{
			"가": {"이름": "가", "표정": ["기본"]},
			"나": {"이름": "나", "표정": ["웃음"]},
			"다": {"이름": "다", "표정": ["기본"]},
		},
		"assets":
		{
			"낮": {"종류": "배경"},
			"밤": {"종류": "배경"},
			"전주": {"종류": "음악"},
			"밤곡": {"종류": "음악"},
			"문": {"종류": "효과음"},
		},
	}


func _effect(kind: String, fields := {}) -> Dictionary:
	return {"op": "무대 연출", "값": {"종류": kind, "시간": 100000, "기다림": false}.merged(fields)}


func _advance() -> void:
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _at_line(key: String) -> bool:
	return (
		_view.get_node("Dialogue/Line").visible and _view._history.current["event"].get("글") == key
	)


func _choice_button() -> Button:
	var margin: Control = _view.get_node("Dialogue/Options/Margin")
	return null if margin.get_child_count() == 0 else margin.get_child(0).get_child(0) as Button


func _json_stage(expected: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(expected))


func _save(slot: int) -> Dictionary:
	_view._save_slot(slot)
	var data: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(_directory.path_join("%d.json" % slot))
	)
	return data if _check(data is Dictionary, "슬롯 %d의 JSON을 쓴다" % slot) else {}


func _write_slot(slot: int, contents: String) -> bool:
	var file := FileAccess.open(_directory.path_join("%d.json" % slot), FileAccess.WRITE)
	if not _check(file != null, "시험용 이전·손상 슬롯을 연다"):
		return false
	var written := file.store_string(contents)
	file.close()
	return _check(written, "시험용 이전·손상 슬롯을 쓴다")


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
