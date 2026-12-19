extends SceneTree

const Stage = preload("res://scenes/dialogue/stage.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const REDUCE := "reduce_shake_flash"
const STAGE_POINT := Vector2(100, 180)
const PANEL_COLOR := Color("#183856")
const CAST := {"가": {"이름": "가"}}

var _view: View
var _stage: Stage
var _filters: Control
var _backdrop: ColorRect
var _line: PanelContainer
var _settings: SystemSettings
var _completed: Array[String] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = root.get_node("DialogueSystemSettings")
	_check(_settings.load_from(""), "시험 설정은 메모리에서만 사용한다")
	_new_view()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	_line.add_theme_stylebox_override("panel", style)
	_line.show()
	await process_frame
	await _layer_order()
	_line.hide()
	_wait_and_parallel()
	_view.free()
	for altered: bool in [false, true]:
		var normal := await _clue_write(altered, false)
		var retried := await _clue_write(altered, true)
		_check(not normal.is_empty() and retried == normal, "재시도 후에도 층 순서·합성색·단서 파일이 정상군과 같다")
	if _failures == 0:
		print("무대 필터 검사 통과")
	quit(0 if _failures == 0 else 1)


func _new_view(clues_path := "") -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.clues_path = clues_path
	root.add_child(_view)
	_view.playback_settings.instant_text = true
	_view.playback_settings.auto_advance = false
	_stage = _view.get_node("Stage")
	_filters = _stage.get_node("Filters")
	_backdrop = _stage.get_node("Backdrop")
	_line = _view.get_node("Dialogue/Line")


func _layer_order() -> void:
	_backdrop.color = Color.BLACK
	_check(_filters.get_child_count() == 0, "새 무대는 비어 있다")
	_play(_tint("A", "#FF0000"), "A 켜기")
	_play(_tint("B", "#0000FF"), "B 켜기")
	_check(_completed == ["A 켜기", "B 켜기"], "0ms 켜기는 호출 안에서 각각 완료한다")
	await _check_composite(Color(0.25, 0, 0.5), "B가 A 위에 놓인다")

	# B의 색과 농도가 바뀌는 도중에도 0ms A 교체는 B를 끝내지 않는다.
	_play(_tint("B", "#0000FF", 1000, 100), "B 병행")
	var blue := _active("B")
	if blue == null:
		return
	blue.custom_step(0.5)
	_play(_tint("A", "#FFFF00"), "A 즉시 교체")
	_check(blue.is_valid() and is_equal_approx(_layer("B").color.a, 0.75), "A 교체는 B를 유지한다")
	# 같은 B 교체는 방금 보인 75%가 아니라 앞 명령의 목표인 100%에서 시작한다.
	_play(_tint("B", "#0000FF", 1000), "B 교체")
	var replacement := _active("B")
	if replacement == null:
		return
	blue.finished.emit()
	_check(not blue.is_valid() and _layer("B").color == Color.BLUE, "같은 층은 이전 목표를 먼저 확정한다")
	replacement.custom_step(1.01)

	_play(_tint("A", "#00FF00", 1000), "A 교체")
	var green := _active("A")
	if green == null:
		return
	green.custom_step(0.5)
	_check(_layer("A").color.is_equal_approx(Color(0.5, 1, 0, 0.5)), "A 교체는 색을 보간한다")
	green.custom_step(0.51)
	await _check_composite(Color(0, 0.25, 0.5), "A 교체 후에도 B가 위에 남는다")

	_play(_clear("A", 1000), "A 해제")
	var fading := _active("A")
	if fading == null:
		return
	fading.custom_step(0.5)
	_check(_layer("A").color.is_equal_approx(Color(0, 1, 0, 0.25)), "해제는 RGB를 유지하며 투명해진다")
	fading.custom_step(0.51)
	_check(_layer("A") == null, "해제를 마친 층은 그리기 목록에서 제거된다")
	_play(_tint("A", "#00FF00"), "A 다시 켜기")
	await _check_composite(Color(0, 0.5, 0.25), "해제 뒤 다시 켠 A가 B 위에 놓인다")
	_check(
		_completed == ["A 켜기", "B 켜기", "A 즉시 교체", "B 교체", "A 교체", "A 해제", "A 다시 켜기"],
		"교체된 병행 재생의 늦은 완료는 무시하고 나머지는 각각 한 번 완료한다"
	)
	_stage.run_stage({"op": "등장", "값": {"인물": "가", "표정": "기본"}, "name_key": CAST["가"]["이름"]})
	var actor: Label = _stage._actors["가"]["label"]
	_check(
		(
			_filters.is_greater_than(actor)
			and _stage._transition.is_greater_than(_layer("A"))
			and _stage._flash.is_greater_than(_stage._transition)
			and _line.is_greater_than(_stage._flash)
			and _filters.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and _layer("A").mouse_filter == Control.MOUSE_FILTER_IGNORE
		),
		"나중에 등장한 인물 위, 전환막·번쩍임·대사창 아래에 그리고 입력은 가로채지 않는다"
	)


func _wait_and_parallel() -> void:
	_completed.clear()
	var commands := [
		_effect(_tint("A", "#FF0000", 1000)),
		_effect(_clear("없는층", 1000), true),
		_effect(_tint("B", "#0000FF", 1000), true),
		_effect({"종류": "전환", "배경": "밤", "색": "#000000", "시간": 1000}),
		{"op": "대사", "인물": null, "글": "after"},
		{"op": "엔딩", "값": "끝"},
	]
	_view.play({"entry": "시작", "variables": {}, "characters": CAST, "scenes": {"시작": commands}})
	var parallel := _active("A")
	var waiting := _active("B")
	var point := _view._effect_wait
	if parallel == null or waiting == null or not _check(point != null, "B는 기다리는 층이다"):
		return
	_check(_filters.get_child_count() == 2, "새 게임은 이전 층을 비우고 없는 층은 만들지 않는다")
	_check(_layer("A").color.a == 0 and _layer("B").color.a == 0, "새 층은 투명에서 시작한다")
	_check(not _stage._effects.has("filter:없는층"), "없는 층 해제는 양의 시간에도 즉시 완료한다")
	_stage._effects["filter:A"].completed.connect(_completed.append.bind("A"))
	_stage._effects["filter:B"].completed.connect(_completed.append.bind("B"))
	parallel.custom_step(0.4)
	waiting.custom_step(0.4)
	_stage.run_stage({"op": "배경", "값": "낮"})
	var colors := _layer_colors()
	_check(colors == [Color(1, 0, 0, 0.2), Color(0, 0, 1, 0.2)], "배경이 바뀌어도 A→B의 진행 상태를 유지한다")
	var before := _compose_at(STAGE_POINT)
	for reduce: bool in [true, false]:
		_check(_settings.change(REDUCE, reduce), "줄이기 설정을 바꾼다")
		_check(
			(
				_layer_colors() == colors
				and _compose_at(STAGE_POINT) == before
				and _view._effect_wait == point
				and parallel.is_valid()
				and waiting.is_valid()
			),
			"줄이기 변경은 색과 순서, 두 층의 트윈과 대기를 바꾸지 않는다"
		)
	waiting.custom_step(0.59)
	_check(not _line.visible and _completed.is_empty(), "B 대기는 0.99초에 끝나지 않는다")
	waiting.custom_step(0.02)
	waiting.finished.emit()
	_check(
		(
			_line.visible
			and _line.get_node("Margin/Text/Body").text == "after"
			and _stage.snapshot()["background"] == "밤"
			and _completed == ["B"]
		),
		"B는 한 번 완료하여 배경 전환과 다음 대사를 진행한다"
	)
	var transition: Stage.EffectPlayback = _stage._effects.get("background")
	if not _check(transition != null and transition.tween != null, "배경 전환은 병행한다"):
		return
	transition.tween.custom_step(1.01)
	_check(_stage._shown_background == "밤", "전환이 끝나면 새 배경을 표시한다")
	_check(parallel.is_valid() and _layer("A").color == colors[0], "B 완료와 배경 전환 뒤에도 A는 재생된다")
	parallel.custom_step(0.61)
	parallel.finished.emit()
	_check(_completed == ["B", "A"], "두 층의 완료를 각각 한 번만 전달한다")
	var expected := _backdrop.color.blend(Color(1, 0, 0, 0.5)).blend(Color(0, 0, 1, 0.5))
	_check(_compose_at(STAGE_POINT).is_equal_approx(expected), "배경 교체 뒤에도 A→B 순서로 합성한다")


func _clue_write(altered: bool, needs_retry: bool) -> Dictionary:
	var directory := ProjectSettings.globalize_path(
		"res://../build/tmp/tint-clue-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var path := directory.path_join("clues.json")
	if not needs_retry:
		if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "정상 저장 폴더를 만든다"):
			return {}
	_new_view(path)
	var commands := [
		{"op": "배경", "값": "낮"},
		_effect(_tint("A", "#FF0000")),
		_effect(_tint("B", "#0000FF")),
		{"op": "대사", "인물": null, "글": "before"},
	]
	if altered:
		commands.append_array([_effect(_tint("A", "#00FF00", 1000)), _effect(_clear("B", 1000))])
	var after := [
		{"op": "배경", "값": "저녁"},
		{"op": "단서획득", "값": "표식"},
		{"op": "배경", "값": "밤"},
		{"op": "대사", "인물": null, "글": "after"},
		{"op": "엔딩", "값": "끝"},
	]
	commands.append_array(after)
	var program := {"entry": "시작", "variables": {}, "characters": CAST, "scenes": {"시작": commands}}
	program["clues"] = {"표식": {"타입": "논리", "기본값": false}}
	_view.play(program)
	await process_frame
	var advance: Button = _line.get_node("Margin/Text/Advance")
	advance.pressed.emit()
	if needs_retry:
		var retry: Button = _view.get_node("RetryClue")
		_check(
			retry.visible and _stage._shown_background == "낮" and not FileAccess.file_exists(path),
			"쓰기 실패로 이전 대기점의 배경을 임시로 그린다"
		)
		if _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "재시도 경로를 복구한다"):
			retry.pressed.emit()
	var body: Label = _line.get_node("Margin/Text/Body")
	_check(
		body.is_visible_in_tree() and body.text == "after" and _stage._shown_background == "밤",
		"단서 저장 뒤 다음 대사와 배경에 도달한다"
	)
	if altered:
		for id: String in ["A", "B"]:
			var tween := _active(id)
			if tween != null:
				tween.custom_step(1.01)
	var colors := _layer_colors()
	var expected := [Color(0, 1, 0, 0.5)] if altered else [Color(1, 0, 0, 0.5), Color(0, 0, 1, 0.5)]
	_check(colors == expected, "지속 필터 및 교체·해제의 끝 색을 유지한다")
	var bytes := FileAccess.get_file_as_bytes(path)
	var data := {"layers": colors, "pixel": _compose_at(STAGE_POINT), "file": bytes}
	_check(not bytes.is_empty() and DirAccess.remove_absolute(path) == OK, "기록한 단서 파일을 읽고 정리한다")
	_check(DirAccess.remove_absolute(directory) == OK, "단서 시험 폴더를 정리한다")
	_view.free()
	return data


func _check_composite(expected: Color, message: String) -> void:
	var panel_point := _line.global_position + Vector2(6, 30)
	_check(_compose_at(STAGE_POINT).is_equal_approx(expected), message)
	_check(_compose_at(panel_point).is_equal_approx(PANEL_COLOR), "대사창은 원색을 유지한다")
	# 헤드리스에서는 캔버스 순서로 계산하고, 렌더러가 있으면 같은 위치의 픽셀도 읽는다.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var scale := Vector2(image.get_size()) / root.get_visible_rect().size
		for point: Vector2 in [STAGE_POINT, panel_point]:
			var pixel := image.get_pixelv(Vector2i(point * scale))
			var color := expected if point == STAGE_POINT else PANEL_COLOR
			var error := Vector3(pixel.r - color.r, pixel.g - color.g, pixel.b - color.b)
			_check(
				error.abs().length() <= 3.0 / 255.0, "%s: 픽셀 %s, 기대 %s" % [message, pixel, color]
			)


func _compose_at(point: Vector2) -> Color:
	var surfaces: Array[Control] = [_backdrop, _stage._transition, _stage._flash, _line]
	surfaces.append_array(_filters.get_children())
	surfaces.sort_custom(func(a: Control, b: Control) -> bool: return b.is_greater_than(a))
	var result := Color.TRANSPARENT
	for surface: Control in surfaces:
		if surface.visible and surface.get_global_rect().has_point(point):
			var color: Color = (
				surface.color
				if surface is ColorRect
				else surface.get_theme_stylebox("panel").bg_color
			)
			result = result.blend(color)
	return result


func _layer_colors() -> Array[Color]:
	var colors: Array[Color] = []
	for layer: ColorRect in _filters.get_children():
		colors.append(layer.color)
	return colors


func _layer(id: String) -> ColorRect:
	return _filters.get_node_or_null(NodePath(id))


func _active(id: String) -> Tween:
	var effect: Stage.EffectPlayback = _stage._effects.get("filter:" + id)
	if not _check(effect != null and effect.tween != null, "재생 중인 필터: " + id):
		return null
	return effect.tween


func _effect(value: Dictionary, waits := false) -> Dictionary:
	return {"op": "무대 연출", "값": value.merged({"기다림": waits})}


func _play(value: Dictionary, label: String) -> void:
	_stage.play_effect(value, CAST, _completed.append.bind(label))


func _tint(id: String, color: String, time := 0, amount := 50) -> Dictionary:
	return {"종류": "필터", "층": id, "색": color, "농도": amount, "시간": time}


func _clear(id: String, time: int) -> Dictionary:
	return {"종류": "필터 해제", "층": id, "시간": time}


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
