extends SceneTree

const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const LINE := "Dialogue/Line"
const MAP := "ModuleHost/DemoMap"
const SLOT_LAYOUT := "Margin/Layout/"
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
	_tap_key(KEY_ENTER)
	var view := title.get_node_or_null("DialogueView") as View
	var passed := await _play_showcase(view)
	title.free()
	for name in [
		"saves/1.json",
		"saves/auto.json",
		"saves/quick.json",
		"saves",
		"read.json",
		"clues.json",
		""
	]:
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
	_tap_key(KEY_ENTER)
	var choices := _choices(view)
	if not _check(
		choices.size() == 3 and choices[2].text == "시연용 견본 길로 들어간다." and _tab_to(choices[2]),
		"타이틀에서 키보드로 시작하고 Tab으로 시연용 견본을 고른다"
	):
		return false
	_tap_key(KEY_ENTER)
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
	_tap_key(KEY_ENTER)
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
	_tap_key(KEY_ENTER)
	var map := view.get_node_or_null(MAP)
	if not _check(map != null and map.has_focus() and not map.can_save(), "키보드로 들어온 지도가 포커스를 받는다"):
		return false
	if not await _save_notice(view, map, "플레이 모듈 진행 중") or not await _open_briefing(view, map):
		return false
	if not await _save_notice(view, map, "대사 조각 재생 중"):
		return false
	_advance(view)
	if not _check(await _until(map.can_save) and map.has_focus(), "조각을 읽고 지도와 키보드 포커스를 되찾는다"):
		return false
	return await _save_map(view, map)


func _open_briefing(view: View, map: Node) -> bool:
	var requests: Array[String] = []
	map.request_lines.connect(func(id: String) -> void: requests.append(id))
	if not await _close_slots_with_enter(view):
		return false
	if not _check(requests.is_empty(), "슬롯 창을 닫은 Enter로는 조각을 요청하지 않는다"):
		return false
	_tap_key(KEY_ENTER)
	var body: Label = view.get_node(LINE + "/Margin/Text/Body")
	return _check(
		(
			requests == ["시연지도안내"]
			and body.is_visible_in_tree()
			and body.text.begins_with("왼쪽은 나루")
			and map.get_node("Trail").disabled
		),
		"닫은 뒤 첫 별도 Enter로 안내 조각만 한 번 열고 경로 선택은 막는다"
	)


func _save_map(view: View, map: Control) -> bool:
	if not await _save_notice(view, map, "빠른 저장을 할 수 없습니다"):
		return false
	if not _check(view._write_slot(View.SlotStore.QUICK).is_empty(), "F9로 읽을 지도 사본을 준비한다"):
		return false
	var save_error := view._write_slot(1)
	return _check(save_error.is_empty(), "길 선택을 슬롯에 저장한다: " + save_error)


func _play_trail(view: View) -> bool:
	var map := view.get_node(MAP)
	var results: Array[Dictionary] = []
	map.finished.connect(func(bundle: Dictionary) -> void: results.append(bundle))
	if not await _close_slots_with_enter(view):
		return false
	if not _check(results.is_empty() and map.can_save(), "슬롯을 닫은 Enter로는 경로를 고르지 않는다"):
		return false
	_click(map.get_node("Trail"))
	var arrived := await _until(func() -> bool: return _line_is(view, "시연_오솔길도착"))
	if not _check(arrived and results == [{"노드": "오솔길"}], "슬롯을 닫은 뒤 첫 지도 클릭만 결과를 한 번 반환한다"):
		return false
	_advance(view)
	if not _check(_choices(view).size() == 1, "단서 없이 도착하면 표식 선택지가 없다"):
		return false
	return _choose(view, 0, "여기서 견본을 마친다.") and _ending(view, "시연마침")


func _play_ferry(view: View) -> bool:
	if not await _load_map_and_go_to_ferry(view) or not await _rewind_map_and_quick_load(view):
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
	return _choose(view, 1, "숨은 길에서 견본을 마친다.") and _ending(view, "시연표식길")


func _load_map_and_go_to_ferry(view: View) -> bool:
	var window := await _open_slots(view)
	if window == null:
		return false
	window.get_node(SLOT_LAYOUT + "Slot1/Load").grab_focus()
	_tap_key(KEY_ENTER)
	if not _check(window.visible and view.get_node_or_null(MAP) == null, "승인 전에는 슬롯 창과 진행을 유지한다"):
		return false
	if not _approve_load(view):
		return false
	var restored := view.get_node_or_null(MAP)
	if not _check(
		(
			not window.visible
			and restored != null
			and restored.can_save()
			and not view.get_node(LINE).visible
		),
		"승인 Enter는 슬롯 창만 닫고 조각 없는 지도 선택을 복원한다"
	):
		return false
	return await _confirm_ferry(view, restored)


func _rewind_map_and_quick_load(view: View) -> bool:
	_click(view.get_node("Dialogue/QuickControls/Menu"))
	await process_frame
	_click(view.get_node("HistoryControls/Rewind"))
	await process_frame
	var rewound := view.get_node_or_null(MAP)
	if not _check(rewound != null and rewound.has_focus(), "되감기 버튼을 눌러도 복귀한 지도가 포커스를 받는다"):
		return false
	_tap_key(KEY_ENTER)
	var body: Label = view.get_node(LINE + "/Margin/Text/Body")
	if not _check(
		body.is_visible_in_tree() and body.text.begins_with("왼쪽은 나루"),
		"되감은 뒤 첫 Enter는 다시 되감지 않고 안내를 연다"
	):
		return false
	_tap_key(KEY_F9)
	if not _check(body.is_visible_in_tree(), "빠른 불러오기를 승인하기 전에는 안내를 유지한다"):
		return false
	if not _approve_load(view):
		return false
	var restored := view._module_call.scene if view._module_call != null else null
	if not _check(
		(
			restored != null
			and restored != rewound
			and restored.can_save()
			and restored.has_focus()
			and not body.is_visible_in_tree()
		),
		"빠른 불러오기는 길 선택 상태와 키보드 포커스를 복원한다"
	):
		return false
	return await _confirm_ferry(view, restored)


func _approve_load(view: View) -> bool:
	var yes: Button = view._confirm.get_node("Layout/Buttons/Yes")
	if not _check(view._confirm.visible and _tab_to(yes), "확인 창에서 Tab으로 예를 고른다"):
		return false
	_tap_key(KEY_ENTER)
	return _check(not view._confirm.visible, "Enter로 불러오기를 승인한다")


func _confirm_ferry(view: View, map: Node) -> bool:
	var results: Array[Dictionary] = []
	map.finished.connect(func(bundle: Dictionary) -> void: results.append(bundle))
	_tap_key(KEY_ENTER)
	var arrived := await _until(func() -> bool: return _line_is(view, "시연_표식획득"))
	return _check(arrived and results == [{"노드": "나루"}], "불러온 뒤 첫 별도 Enter가 기본 경로를 한 번 고른다")


func _save_notice(view: View, map: Control, text: String) -> bool:
	_tap_key(KEY_F5)
	await process_frame
	var notice: Label = view.get_node("SaveMessage")
	if not _check(text in notice.text, "F5 저장 알림을 표시한다: " + text):
		return false
	for item: String in ["Heading", "Briefing", "Ferry", "Trail", "Hint"]:
		var control: Control = map.get_node(item)
		if not _check(
			not notice.get_global_rect().intersects(control.get_global_rect()),
			"저장 알림을 지도 문구와 겹치지 않게 표시한다: " + item
		):
			return false
	return true


func _open_slots(view: View) -> Window:
	_click(view.get_node("Dialogue/QuickControls/Menu"))
	await process_frame
	_click(view.get_node("HistoryControls/OpenSlots"))
	await process_frame
	var window: Window = view.get_node("Slots")
	return window if _check(window.visible, "클릭으로 슬롯 창을 연다") else null


func _close_slots_with_enter(view: View) -> bool:
	_tap_key(KEY_ESCAPE)
	if not _check(_tab_to(view.get_node("HistoryControls/OpenSlots")), "지도에서 Tab으로 세이브 슬롯에 간다"):
		return false
	_tap_key(KEY_ENTER)
	await process_frame
	var window: Window = view.get_node("Slots")
	if not _check(window.visible, "지도에서 키보드로 슬롯 창을 연다"):
		return false
	if not _check(_tab_to(window.get_node(SLOT_LAYOUT + "Close")), "Tab으로 닫기 버튼에 포커스를 준다"):
		return false
	_tap_key(KEY_ENTER)
	return _check(
		not window.visible and root.gui_get_focus_owner() == null, "Enter로 슬롯 창만 닫고 포커스를 놓는다"
	)


func _tab_to(control: Control) -> bool:
	for press in range(16):
		if control.has_focus():
			return true
		_tap_key(KEY_TAB)
	return control.has_focus()


func _tap_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		Input.flush_buffered_events()


func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = point
		click.global_position = point
		click.pressed = pressed
		root.push_input(click, true)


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
	return _check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == id, "엔딩에 도착한다: " + id
	)


func _until(predicate: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 3000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return predicate.call()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
