extends SceneTree

const Stage = preload("res://scenes/dialogue/stage.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const FIRST := {"층": "조명_1", "색": "#ff0000", "농도": 50}
const REMOVED := {"층": "B", "색": "#ffff00", "농도": 50}
const TOP := {"층": "C", "색": "#0000ff", "농도": 50}
const REPLACED := {"층": "조명_1", "색": "#00ff00", "농도": 75}
const INTRO := [FIRST, REMOVED, TOP]
const PARALLEL := [REPLACED, TOP]

var _directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
	"stage-tint-save-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var _view: View
var _stage: Stage
var _filters: Control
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
	_filters = _stage.get_node("Filters")
	_view.playback_settings.instant_text = true
	_view.play(_program(), "stage-tint-save-test")
	await process_frame
	await _round_trip()
	_view.free()
	for file: String in DirAccess.get_files_at(_directory):
		_check(DirAccess.remove_absolute(_directory.path_join(file)) == OK, "시험 슬롯을 정리한다")
	if DirAccess.dir_exists_absolute(_directory):
		_check(DirAccess.remove_absolute(_directory) == OK, "시험 폴더를 정리한다")
	if _failures == 0:
		print("무대 필터 저장과 복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _round_trip() -> void:
	var backdrop: Color = _stage.get_node("Backdrop").color
	var intro_color := backdrop.blend(Color(1, 0, 0, 0.5)).blend(Color(1, 1, 0, 0.5))
	intro_color = intro_color.blend(Color(0, 0, 1, 0.5))
	_check_restored("intro", INTRO, intro_color)
	_advance()
	var replacing: Stage.EffectPlayback = _stage._effects.get("filter:조명_1")
	var fading: Stage.EffectPlayback = _stage._effects.get("filter:B")
	if not _check(replacing != null and fading != null, "교체와 해제가 함께 진행된다"):
		return
	var tweens: Array[Tween] = [replacing.tween, fading.tween]
	for tween: Tween in tweens:
		tween.custom_step(25.0)
	var mid := _visible_layers()
	_check(
		(
			_names() == ["조명_1", "B", "C"]
			and (mid[0] as Color).is_equal_approx(Color(0.75, 0.25, 0, 0.5625))
			and (mid[1] as Color).is_equal_approx(Color(1, 1, 0, 0.375))
		),
		"교체 중간색과 해제 중인 층이 저장 직전에는 보인다"
	)
	_view._save_slot(1)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path(1)))
	if not _check(saved is Dictionary, "교체·해제 중에 슬롯을 쓴다"):
		return
	var current: Dictionary = saved["current"]["stage"]
	var earlier: Dictionary = saved["history"][0]["stage"]
	_check(
		(
			current.get("filters") == JSON.parse_string(JSON.stringify(PARALLEL))
			and earlier.get("filters") == JSON.parse_string(JSON.stringify(INTRO))
		),
		"현재는 교체 목표와 남은 층만, 이력은 원래 층과 순서를 기록한다"
	)
	_check(_visible_layers() == mid and tweens.all(_is_running), "저장이 화면과 트윈을 끝내지 않는다")
	await process_frame
	_advance()
	if not _check(_at_line("later") and _names().has("D"), "불러오기 전에 다른 대기점과 새 층이 있다"):
		return
	_reject_bad_filters(saved)

	var parallel_color := backdrop.blend(Color(0, 1, 0, 0.75)).blend(Color(0, 0, 1, 0.5))
	_check(_view.rewind(), "병행 연출 중에도 그 목표를 기록한 대기점으로 되감는다")
	_check_restored("parallel", PARALLEL, parallel_color)
	_check(tweens.all(func(tween: Tween) -> bool: return not tween.is_valid()), "이전 트윈을 무효화한다")
	_check(_view.rewind(), "연출 전 대기점으로 되감는다")
	_check_restored("intro", INTRO, intro_color)
	_view._load_slot(1)
	replacing.completed.emit()
	fading.completed.emit()
	_check_restored("parallel", PARALLEL, parallel_color)
	_check(_view.rewind(), "불러온 슬롯의 이력에서 직전 대기점으로 되감는다")
	_check_restored("intro", INTRO, intro_color)
	_restore_legacy(saved, backdrop)


func _reject_bad_filters(saved: Dictionary) -> void:
	var active := _stage._effects.duplicate()
	var point := _view._history.current.duplicate(true)
	var history := _view._history.previous.duplicate(true)
	var layers := _visible_layers()
	var bad_lists: Array = [null, {}, "[]", false, 0, [null], ["조명_1"], [FIRST, FIRST]]
	for key: String in ["층", "색", "농도"]:
		var incomplete := FIRST.duplicate()
		incomplete.erase(key)
		bad_lists.append([incomplete])
	bad_lists.append([FIRST.merged({"기타": 1})])
	for id: Variant in ["", "a.b", "a/b", "1A", "A\n", 1]:
		bad_lists.append([FIRST.merged({"층": id}, true)])
	for color: Variant in ["abcdef", "#12345g", "#12345678", "#123456\n", 123456]:
		bad_lists.append([FIRST.merged({"색": color}, true)])
	for strength: Variant in [-1, 101, 50.5, "50", true, null]:
		bad_lists.append([FIRST.merged({"농도": strength}, true)])
	for bad: Variant in bad_lists:
		for target: String in ["current", "history[0]"]:
			var data := saved.duplicate(true)
			var snap: Dictionary = data["current"] if target == "current" else data["history"][0]
			snap["stage"]["filters"] = bad
			if not _write_slot(2, data):
				return
			var before := FileAccess.get_file_as_bytes(_path(2))
			_view._load_slot(2)
			var message: String = _view.get_node("Slots/Margin/Layout/Message").text
			_check(
				(
					target in message
					and "filters" in message
					and _at_line("later")
					and _view._history.current == point
					and _view._history.previous == history
					and _stage._effects == active
					and _visible_layers() == layers
					and FileAccess.get_file_as_bytes(_path(2)) == before
				),
				"%s 손상 필터(%s)는 진행·화면·슬롯을 보존한다" % [target, str(bad)]
			)


func _restore_legacy(saved: Dictionary, backdrop: Color) -> void:
	saved["current"]["stage"].erase("filters")
	saved["history"][0]["stage"].erase("filters")
	if not _write_slot(2, saved):
		return
	var before := FileAccess.get_file_as_bytes(_path(2))
	_view._load_slot(2)
	_check_restored("parallel", [], backdrop)
	_check(_view.rewind(), "구 슬롯의 필터 없는 이력으로 되감는다")
	_check_restored("intro", [], backdrop)
	_check(FileAccess.get_file_as_bytes(_path(2)) == before, "구 슬롯의 원본은 갱신하지 않는다")


func _check_restored(key: String, expected: Array, color: Color) -> void:
	var names: Array = expected.map(func(filter: Dictionary) -> String: return filter["층"])
	var colors: Array = expected.map(
		func(filter: Dictionary) -> Color: return Color(Color(filter["색"]), filter["농도"] / 100.0)
	)
	var composed: Color = _stage.get_node("Backdrop").color
	var ordered := _filters.get_children()
	ordered.sort_custom(func(a: Control, b: Control) -> bool: return b.is_greater_than(a))
	for layer: ColorRect in ordered:
		composed = composed.blend(layer.color)
	_check(
		(
			_at_line(key)
			and _stage._effects.is_empty()
			and _stage.snapshot().get("filters") == expected
		),
		"%s의 목표 목록과 대기점을 재생 없이 복원한다" % key
	)
	_check(_names() == names and _visible_layers() == colors, "%s의 보이는 층 순서와 색·농도" % key)
	_check(composed.is_equal_approx(color), "%s의 실제 캔버스 순서에 따른 합성색" % key)


func _names() -> Array:
	return _filters.get_children().map(func(layer: ColorRect) -> String: return String(layer.name))


func _visible_layers() -> Array:
	return _filters.get_children().map(func(layer: ColorRect) -> Color: return layer.color)


func _is_running(tween: Tween) -> bool:
	return tween != null and tween.is_valid() and tween.is_running()


func _program() -> Dictionary:
	var commands := [
		_effect("필터", FIRST),
		_effect("필터", REMOVED),
		_effect("필터", TOP),
		{"op": "대사", "인물": null, "글": "intro"},
		_effect("필터", REPLACED, 100000),
		_effect("필터 해제", {"층": "B"}, 100000),
		{"op": "대사", "인물": null, "글": "parallel"},
		_effect("필터", {"층": "D", "색": "#ffffff", "농도": 100}),
		{"op": "대사", "인물": null, "글": "later"},
		{"op": "엔딩", "값": "끝"},
	]
	return {
		"entry": "시작", "variables": {}, "characters": {}, "assets": {}, "scenes": {"시작": commands}
	}


func _effect(kind: String, fields: Dictionary, ms := 0) -> Dictionary:
	return {"op": "무대 연출", "값": {"종류": kind, "시간": ms, "기다림": false}.merged(fields)}


func _advance() -> void:
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _at_line(key: String) -> bool:
	return _view._history.current.get("event", {}).get("글") == key


func _path(slot: int) -> String:
	return _directory.path_join("%d.json" % slot)


func _write_slot(slot: int, data: Dictionary) -> bool:
	var file := FileAccess.open(_path(slot), FileAccess.WRITE)
	if not _check(file != null, "시험용 슬롯을 연다"):
		return false
	var written := file.store_string(JSON.stringify(data))
	file.close()
	return _check(written, "시험용 슬롯을 쓴다")


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
