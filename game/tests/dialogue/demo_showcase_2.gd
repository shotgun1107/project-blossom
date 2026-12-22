extends SceneTree

const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")

const LINE := "Dialogue/Line"
const LAYERS := "Stage/Filters"
const LIGHT := {"층": "조명", "색": "#EE9944", "농도": 42}
const VIOLET := {"층": "조명", "색": "#9D62DB", "농도": 50}
const MIST := {"층": "물안개", "색": "#70BDE8", "농도": 32}
const WARNING := {"층": "경고", "색": "#C04539", "농도": 55}
const TRY_GATE := "시연_수문시험"
const OPEN_GATE := "시연_수문열기"

var _view: View


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var directory := parent.path_join(
		"demo-showcase-2-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 폴더를 만든다"):
		quit(1)
		return
	var title := TitleScene.instantiate()
	title.data_directory = directory
	root.add_child(title)
	_tap(KEY_ENTER)
	_view = title.get_node_or_null("DialogueView") as View
	var passed := (
		await _reach_extension()
		and await _watch_filters_and_popup()
		and await _investigate()
		and await _regress()
	)
	title.free()
	# 복귀점 파일과 단서를 포함해 이 실행 전용 데이터만 지운다.
	passed = _remove_tree(directory) and passed
	if passed:
		print("시연 확장 견본: 겹조명·팝업·현장조사·강제회귀·엔딩 통과")
	quit(0 if passed else 1)


func _reach_extension() -> bool:
	if not _check(_view != null and _line_is("시험_시작"), "타이틀에서 새 게임을 연다"):
		return false
	_view.playback_settings.instant_text = true
	_view.get_node("Dialogue").sync_playback_controls()
	await _enter()
	if not (
		await _pick("시연_선택") and await _expect_line("시연_무대인사") and await _advance_to("시연_지도열기")
	):
		return false
	await _enter()
	if not await _advance_to("시연_지도안내"):
		return false
	var map := _view.get_node("ModuleHost/DemoMap")
	await _enter()
	if not (
		_check(await _until(map.can_save), "안내를 다 읽고 지도 입력으로 돌아온다") and await _advance_to("시연_표식획득")
	):
		return false
	await _enter()
	if not await _pick("시연_표식선택") or not await _expect_line("시연_표식길도착"):
		return false
	await _enter()
	return await _pick("시연_수문길")


func _watch_filters_and_popup() -> bool:
	if not await _expect_layers("시연_조명겹침", [LIGHT, MIST]):
		return false
	await _enter()
	if not await _expect_layers("시연_조명교체", [VIOLET, MIST]):
		return false
	await _enter()
	if not await _expect_layers("시연_조명해제", [MIST]):
		return false

	await _enter()
	var popup := _view.get_node("PropPopup") as Control
	var image := popup.get_node("Image") as TextureRect
	if not _check(
		popup.visible and image.texture != null and image.texture.get_width() > 0,
		"점검표 이미지가 팝업으로 열린다"
	):
		return false
	_click(Vector2(5, 5))
	_tap(KEY_F5)
	await process_frame
	if not _check(
		popup.visible and _view.get_node("PropPopup/SaveError").visible and not _line_is("시연_조사안내"),
		"배경 클릭이나 F5로는 점검표를 넘기지 못한다"
	):
		return false
	await _enter()
	return _check(not popup.visible, "닫기 Enter로 점검표를 닫는다") and await _expect_line("시연_조사안내")


func _investigate() -> bool:
	await _enter()
	var site := _view.get_node_or_null("ModuleHost/Investigation") as Investigation
	if not _check(
		site != null and site.has_node("InvestigationDisplay") and site.has_focus(),
		"현장조사 기본 표시와 키보드 포커스를 연다"
	):
		return false
	var results: Array[Dictionary] = []
	site.finished.connect(results.append)
	await process_frame
	_click(site.get_area_rect("안내판").get_center())
	if not await _expect_line("시연_안내판조각"):
		return false
	await _enter()
	if not _check(
		await _until(site.can_save) and site.get_checked_ids() == ["안내판"] and results.is_empty(),
		"첫 조각을 다 읽어도 조사 결과를 아직 반환하지 않는다"
	):
		return false
	_tap(KEY_RIGHT)
	await _enter()
	if not await _expect_line("시연_손잡이조각"):
		return false
	await _enter()
	if not await _until(func() -> bool: return _choices() == [_view.tr(TRY_GATE)]):
		return _check(false, "조사를 끝내면 단서 없는 복귀점 선택에 도착한다")
	return _check(
		results == [{"확인": true}] and _view._history.current["state"]["시연.수문조사완료"],
		"두 조각을 모두 읽으면 조사 결과를 한 번만 본편에 반영한다"
	)


func _regress() -> bool:
	var point := _view._history.current.duplicate(true)
	var history := _view._history.previous.duplicate(true)
	for entry: Dictionary in history:
		if entry.has("module"):
			# 모듈 사본의 숫자는 복귀점 파일을 읽을 때 JSON 숫자가 된다.
			entry["module"] = JSON.parse_string(JSON.stringify(entry["module"]))
		for layer: Dictionary in entry["stage"]["filters"]:
			# 복귀점은 검증한 농도(정수 %)를 int로 복원한다.
			layer["농도"] = int(layer["농도"])
	var summary: Label = _view.get_node("Dialogue/InvestigationSummary")
	if not _check(
		point.get("current_checkpoint") == "시연수문" and summary.visible,
		"조사를 마친 뒤 수문 복귀점의 첫 선택에서 완료 안내를 읽을 수 있다"
	):
		return false
	if not (
		await _pick(TRY_GATE)
		and await _expect_layers("시연_수문실패", [WARNING])
		and _check(not summary.visible, "답을 고르면 실패 화면에 조사 완료 안내가 남지 않는다")
	):
		return false
	await _enter()
	if not _check(
		await _until(
			func() -> bool: return _choices() == [_view.tr(TRY_GATE), _view.tr(OPEN_GATE)]
		),
		"수문 앞 복귀점에서 새 선택지를 연다: " + _view.status.text
	):
		return false
	var restored := _view._history.current
	if not _check(
		(
			restored["cursor"] == point["cursor"]
			and restored["state"] == point["state"]
			and restored["backlog"] == point["backlog"]
			and _view._history.previous == history
			and _view.get_node(LAYERS).get_child_count() == 0
			and not _actor_is_visible()
		),
		"강제회귀로 수문 앞 무대·일반 상태·이력을 되돌리고 안내 중 인물 표시를 숨긴다"
	):
		return false
	if not await _repeat_regression(point["cursor"]):
		return false
	await _enter()
	return _check(
		_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "시연수문통과",
		"새 선택지로 견본 엔딩에 닿는다"
	)


func _repeat_regression(expected_cursor: Dictionary) -> bool:
	if not await _pick(TRY_GATE) or not await _expect_layers("시연_수문실패", [WARNING]):
		return false
	await _enter()
	var repeat_hint := _view.get_node("Dialogue/Regression/Details/RepeatHint") as Label
	var options := _view.get_node("Dialogue/Options/Margin").get_child(0)
	if not _check(
		repeat_hint.has_focus() and options.get_child(1).get_child_count() == 0,
		"두 번째 회귀는 기존 답을 새 선택으로 표시하지 않고 방향키 안내에 초점을 둔다"
	):
		return false
	await _enter()
	if not _check(
		repeat_hint.has_focus() and _view._history.current["cursor"] == expected_cursor,
		"두 번째 회귀에서 Enter만 눌러도 오답에 초점이 가거나 실행되지 않는다"
	):
		return false
	_tap(KEY_UP)
	if not _check(options.get_child(1).has_focus(), "위 방향키로 두 번째 답에 직접 초점을 옮긴다"):
		return false
	await _enter()
	return (
		await _expect_line("시연_수문통과") and _check(_actor_is_visible(), "복귀 안내를 닫으면 인물과 표정을 다시 표시한다")
	)


func _actor_is_visible() -> bool:
	var stage := _view.get_node("Stage")
	for actor: Dictionary in stage._actors.values():
		if actor["label"].is_visible_in_tree():
			return true
	return false


func _expect_layers(key: String, expected: Array) -> bool:
	if not await _expect_line(key):
		return false
	var layers := _view.get_node(LAYERS).get_children()
	if not _check(layers.size() == expected.size(), "무대에 표시된 층 수: " + key):
		return false
	for i in expected.size():
		var layer := layers[i] as ColorRect
		var target: Dictionary = expected[i]
		var color := Color(Color(target["색"]), target["농도"] / 100.0)
		if not _check(
			layer.name == target["층"] and layer.color.is_equal_approx(color),
			"필터의 순서·색·농도: %s · %s (%s, %s)" % [key, target["층"], layer.name, layer.color]
		):
			return false
	return true


func _expect_line(key: String) -> bool:
	return _check(await _until(func() -> bool: return _line_is(key)), "대사가 보인다: " + key)


func _line_is(key: String) -> bool:
	var body := _view.get_node(LINE + "/Margin/Text/Body") as Label
	return body.is_visible_in_tree() and body.text == _view.tr(key)


func _choices() -> Array[String]:
	var labels: Array[String] = []
	var margin := _view.get_node("Dialogue/Options/Margin")
	if margin.get_child_count() > 0:
		for button: Button in margin.get_child(0).get_children():
			labels.append(button.text)
	return labels


func _pick(key: String) -> bool:
	await process_frame
	var index := _choices().find(_view.tr(key))
	if not _check(index >= 0, "선택지를 클릭할 수 있다: " + key):
		return false
	var button: Button = _view.get_node("Dialogue/Options/Margin").get_child(0).get_child(index)
	_click(button.get_global_rect().get_center())
	return true


func _advance_to(key: String) -> bool:
	await _enter()
	return await _expect_line(key)


func _enter() -> void:
	await process_frame
	_tap(KEY_ENTER)


func _tap(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)


func _until(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 3000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return predicate.call()


func _remove_tree(directory: String) -> bool:
	var passed := true
	for folder: String in DirAccess.get_directories_at(directory):
		passed = _remove_tree(directory.path_join(folder)) and passed
	for file: String in DirAccess.get_files_at(directory):
		var path := directory.path_join(file)
		passed = _check(DirAccess.remove_absolute(path) == OK, "시험 파일을 지운다: " + path) and passed
	return _check(DirAccess.remove_absolute(directory) == OK, "시험 폴더를 지운다") and passed


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
