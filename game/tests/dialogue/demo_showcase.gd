extends SceneTree

const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const LINE := "Dialogue/Line"
const MAP := "ModuleHost/DemoMap"
const CLUE_CHOICE := "물결 표식이 가리키는 길을 살핀다."


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var directory := parent.path_join(
		"demo-showcase-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 경로를 만든다"):
		quit(1)
		return
	var title := TitleScene.instantiate()
	title.data_directory = directory
	root.add_child(title)
	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	var passed := await _play_showcase(view)
	title.free()
	for name in ["saves/1.json", "saves/auto.json", "saves", "read.json", "clues.json", ""]:
		var path := directory.path_join(name)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			passed = (
				_check(DirAccess.remove_absolute(path) == OK, "시험 경로를 정리한다: " + path) and passed
			)
	if passed:
		print("시연 견본 양쪽 갈래와 엔딩 검사 통과")
	quit(0 if passed else 1)


func _play_showcase(view: View) -> bool:
	if not _check(view != null and _line_is(view, "시험_시작"), "타이틀에서 기존 시작 대사를 연다"):
		return false
	if not await _play_stage(view) or not await _read_map(view) or not await _play_trail(view):
		return false
	return await _play_ferry(view)


func _play_stage(view: View) -> bool:
	view.playback_settings.instant_text = true
	view.get_node("Dialogue").sync_playback_controls()
	_advance(view)
	if not _choose(view, 2, "시연용 견본 길로 들어간다."):
		return false
	var stage := view.get_node("Stage") as Stage
	if not _check(
		(
			view._effect_wait != null
			and not view.get_node(LINE).visible
			and stage._shown_background == ""
		),
		"배경이 바뀔 때까지 첫 대사를 기다린다"
	):
		return false
	if not await _until(func() -> bool: return _line_is(view, "시연_무대인사")):
		return _check(false, "전환이 끝나면 견본 길잡이가 인사한다")
	var music: AudioStreamPlayer = stage.get_node("Music")
	if not _check(
		(
			stage._shown_background == "시연나루"
			and stage.snapshot()["expressions"] == {"시연길잡이": "인사"}
			and music.playing
			and stage._effects.has("music")
		),
		"새 배경과 인물이 표시되고 대사와 음악 페이드가 병행된다"
	):
		return false
	_advance(view)
	if not _check(
		(
			_line_is(view, "시연_지도열기")
			and stage.snapshot()["expressions"] == {"시연길잡이": "웃음"}
			and stage._effects.has("shake")
			and stage._effects.has("music")
		),
		"표정·흔들림·음량 연출을 대사와 함께 시작한다"
	):
		return false
	return _check(
		await _until(func() -> bool: return is_equal_approx(music.volume_linear, 0.35)),
		"음악 음량이 목표값에 닿는다"
	)


func _read_map(view: View) -> bool:
	_advance(view)
	var map := view.get_node_or_null(MAP)
	if not _check(map != null and not map.can_save(), "지도 모듈에서 안내를 기다린다"):
		return false
	map.get_node("Briefing").pressed.emit()
	var body: Label = view.get_node(LINE + "/Margin/Text/Body")
	if not _check(
		(
			body.is_visible_in_tree()
			and body.text.begins_with("왼쪽은 나루")
			and map.get_node("Trail").disabled
			and "조각 재생 중" in view._write_slot(1)
		),
		"등록한 대사 조각이 나오는 동안 경로 선택과 저장을 막는다"
	):
		return false
	await process_frame
	_advance(view)
	if not _check(await _until(map.can_save), "조각을 읽고 같은 지도의 길 선택으로 돌아온다"):
		return false
	var save_error := view._write_slot(1)
	return _check(save_error.is_empty(), "길 선택을 슬롯에 저장한다: " + save_error)


func _play_trail(view: View) -> bool:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_2
		key.pressed = pressed
		root.push_input(key)
	if not _check(
		await _until(func() -> bool: return _line_is(view, "시연_오솔길도착")), "숫자 키 2가 오솔길 결과를 반환한다"
	):
		return false
	_advance(view)
	if not _check(_choices(view).size() == 1, "단서 없이 도착하면 표식 선택지가 없다"):
		return false
	return _choose(view, 0, "여기서 견본을 마친다.") and _ending(view, "시연마침")


func _play_ferry(view: View) -> bool:
	view._load_slot(1)
	var body: Label = view.get_node(LINE + "/Margin/Text/Body")
	var restored := view.get_node_or_null(MAP)
	if not _check(
		restored != null and restored.can_save() and not body.is_visible_in_tree(),
		"저장한 지도를 복원하면 대사 조각을 다시 재생하지 않는다"
	):
		return false
	restored.get_node("Ferry").pressed.emit()
	if not _check(
		await _until(func() -> bool: return _line_is(view, "시연_표식획득")), "나루 결과의 별도 장면에서 표식을 얻는다"
	):
		return false
	_advance(view)
	if not _check(_choices(view).size() == 2, "표식을 얻은 뒤 갈림길에 선택지가 하나 늘어난다"):
		return false
	if not _choose(view, 1, CLUE_CHOICE):
		return false
	if not _check(_line_is(view, "시연_표식길도착"), "표식 선택지가 숨은 길을 연다"):
		return false
	await process_frame
	_advance(view)
	return _ending(view, "시연표식길")


func _advance(view: View) -> void:
	view.get_node(LINE + "/Margin/Text/Advance").pressed.emit()


func _line_is(view: View, key: String) -> bool:
	return view.get_node(LINE).visible and view._history.current.get("event", {}).get("글") == key


func _choices(view: View) -> Array[Node]:
	var margin := view.get_node("Dialogue/Options/Margin")
	return margin.get_child(0).get_children() if margin.get_child_count() > 0 else []


func _choose(view: View, index: int, label: String) -> bool:
	var choices := _choices(view)
	if not _check(index < choices.size() and choices[index].text == label, "선택지가 보인다: " + label):
		return false
	choices[index].pressed.emit()
	return true


func _ending(view: View, id: String) -> bool:
	return _check(view.status.text == "엔딩 · " + id, "엔딩에 도착한다: " + id)


func _until(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 3000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return predicate.call()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
