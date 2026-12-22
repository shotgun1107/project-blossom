extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const DialoguePanel = preload("res://scenes/dialogue/panel.gd")
const Playback = preload("res://dialogue/playback.gd")
const PropPopup = preload("res://scenes/dialogue/prop_popup.gd")
const LinesStub = preload("res://tests/dialogue/fixtures/module_session/lines_stub.gd")
const MODULE_PATH := "res://tests/dialogue/fixtures/module_session/lines_stub.tscn"
const SHEET := "res://tests/dialogue/fixtures/stage_prop_popup/sheet.tres"
const A := {"층": "A", "색": "#FF0000", "농도": 50}
const B := {"층": "B", "색": "#0000FF", "농도": 30}

var _directory: String
var _view: View
var _panel: DialoguePanel
var _close: Button
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	_directory = parent.path_join("stage-prop-popup-%d" % OS.get_process_id())
	await _round_trip(Playback.SkipMode.READ_ONLY)
	await _round_trip(Playback.SkipMode.ALL_LINES)
	await _module_handoff(true)
	await _module_handoff(false)
	_start(false, "res://tests/dialogue/fixtures/stage_prop_popup/missing.svg")
	await process_frame
	_enter_popup(Playback.SkipMode.ALL_LINES)
	_check(
		not _view._popup.visible and "소품 이미지를 불러올 수 없습니다" in _view.status.text,
		"없는 이미지는 팝업도 후속 대사도 표시하지 않고 원인을 알린다"
	)
	_view.free()
	for file: String in DirAccess.get_files_at(_directory):
		_check(DirAccess.remove_absolute(_directory.path_join(file)) == OK, "시험 파일 정리")
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 폴더 정리")
	if _failures == 0:
		print("소품 팝업 입력·저장·복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _round_trip(mode: Playback.SkipMode) -> void:
	_start()
	_view._save_slot(1)
	_view._quick_save()
	# 두 번째 스킵 모드는 첫 번째에서 만든 빠른 슬롯을 덮어쓴다.
	var overwrite := mode == Playback.SkipMode.ALL_LINES
	if _check(_view._confirm.visible == overwrite, "기존 빠른 슬롯에만 덮어쓰기를 확인한다") and overwrite:
		_window_key(KEY_TAB)
		_window_key(KEY_ENTER)
		_check(not _view._confirm.visible, "빠른 슬롯 덮어쓰기를 승인한다")
	var before_bytes := _slot_bytes()
	await process_frame
	_enter_popup(mode)
	var point := _view._popup.point
	var prior: Dictionary = _view._history.current.duplicate(true)
	var previous: Array = _view._history.previous.duplicate(true)
	var image: TextureRect = _view.get_node("PropPopup/Image")
	_check(
		(
			point != null
			and _close.has_focus()
			and image.texture != null
			and image.texture.get_size() == Vector2(240, 150)
			and image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			and not _panel._skip.button_pressed
			and not _view.playback_settings.auto_advance
		),
		"시트 한 장을 비율을 유지해 띄우며 닫기만 포커스되고 이전 재생은 멈춘다"
	)
	await process_frame
	var notice: Label = _view.get_node("PropPopup/SaveError")
	var save_message: Label = _view.get_node("SaveMessage")
	_check(not notice.is_visible_in_tree(), "새 팝업은 저장 거절 안내 없이 열린다")
	_view.request_quit()
	if _check(_view._confirm.visible, "팝업 위에서 종료를 확인한다"):
		_window_key(KEY_F5)
		_check(not notice.is_visible_in_tree(), "확인 중 키는 뒤쪽 팝업에 전달되지 않는다")
		_window_key(KEY_ESCAPE)
		_check(
			not _view._confirm.visible and point == _view._popup.point and _close.has_focus(),
			"종료를 취소하면 같은 팝업의 닫기 포커스로 돌아간다"
		)
	_key(KEY_F5, true)
	_key(KEY_F5, false)
	_check(
		(
			notice.is_visible_in_tree()
			and notice.text == PropPopup.SAVE_ERROR
			and save_message.text.is_empty()
			and point == _view._popup.point
			and _close.has_focus()
			and _view._history.current == prior
			and _view._history.previous == previous
			and _slot_bytes() == before_bytes
		),
		"F5를 누르고 놓으면 모달 안에만 거절 이유를 보이고 포커스·대기점·파일을 보존한다"
	)
	var menu: Button = _view.get_node("HistoryControls/OpenSlots")
	var center := menu.get_global_rect().get_center()
	_click(center, true)
	_click(center, false)
	for key: Key in [KEY_TAB, KEY_F9, KEY_ESCAPE]:
		_key(key, true)
		_key(key, false)
	_panel._process(20.0)
	_view._save_slot(1)
	var message: Label = _view.get_node("Slots/Margin/Layout/Message")
	_check(message.text == PropPopup.SAVE_ERROR, "일반 저장 거절 이유")
	_view._quick_save()
	_check(save_message.text == PropPopup.SAVE_ERROR, "빠른 저장 거절 이유")
	_check(not _view._save_auto_slot() and save_message.text == PropPopup.SAVE_ERROR, "자동 저장 거절 이유")
	_check(
		(
			point == _view._popup.point
			and _close.has_focus()
			and not _view.get_node("Slots").visible
			and _view._history.current == prior
			and _view._history.previous == previous
			and _at("before", [A, B])
			and _slot_bytes() == before_bytes
		),
		"메뉴·타이머는 팝업을 건너뛰지 않으며 저장 거절은 대기점·이력·슬롯을 보존한다"
	)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, true, true)
	_key(KEY_ENTER, false)
	_check(
		not _view._popup.visible and _at("after", [B, A]) and _view.playback_settings.auto_advance,
		"닫기 Enter의 반복·해제는 대사를 넘기지 않고 이전 자동 진행만 재개한다"
	)
	_view._save_slot(2)
	_key(KEY_ENTER, true)
	_key(KEY_ENTER, false)
	_check(
		_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "끝",
		"닫기 직후 별도의 Enter 한 번으로 다음 대사를 확인한다"
	)
	_view._load_slot(2)
	_check(
		(
			_at("after", [B, A])
			and not _view._popup.visible
			and not _view.playback_settings.auto_advance
		),
		"뒤쪽 슬롯의 층 순서와 대사를 팝업 없이 복원한다"
	)
	_check(_view.rewind() and _at("before", [A, B]) and not _view._popup.visible, "앞쪽 대기점을 복원한다")
	await process_frame
	_panel._on_advance()
	_view.get_node("Stage").finish_effects()
	_check(
		_view._popup.visible and _view._popup.point != point and not notice.is_visible_in_tree(),
		"앞 대기점에서 다시 진행하면 이전 안내 없이 팝업을 다시 연다"
	)
	var cancelled := _view._popup.point
	_view._load_slot(2)
	_view._popup._finish(cancelled)
	_check(
		(
			cancelled != null
			and cancelled.invalidated
			and _at("after", [B, A])
			and not _view._popup.visible
		),
		"열린 팝업을 복원으로 취소한 뒤 늦은 닫기 응답은 무효다"
	)
	_view.free()


func _module_handoff(use_enter: bool) -> void:
	_start(true)
	await process_frame
	_enter_popup(Playback.SkipMode.ALL_LINES)
	await process_frame
	var center := _close.get_global_rect().get_center()
	if use_enter:
		_key(KEY_ENTER, true)
		_key(KEY_ENTER, true, true)
		_key(KEY_ENTER, false)
	else:
		_click(center, true)
		_click(center, false)
	var stub := _view.get_node_or_null("ModuleHost/ModuleStub") as LinesStub
	if _check(stub != null, "닫으면 다음 명령의 모듈이 열린다"):
		_check(
			(
				stub.inputs == 0
				and stub.releases == 0
				and stub.accept.presses == 0
				and stub.accept.releases == 0
			),
			"팝업 닫기의 GUI 이벤트·반복·해제는 모듈에 전달되지 않는다"
		)
		if use_enter:
			_key(KEY_ENTER, true)
			_key(KEY_ENTER, false)
		else:
			_click(center, true)
			_click(center, false)
		_check(
			(
				(stub.accept.presses == 1 and stub.accept.releases == 1)
				if use_enter
				else (stub.inputs == 1 and stub.releases == 1)
			),
			"같은 프레임에서 온 새 누름과 해제를 모듈이 한 번만 받는다"
		)
		await process_frame
		_check(_at("after", [B, A]), "새 입력의 결과만 다음 대사로 전이한다")
	_view.free()


func _enter_popup(mode: Playback.SkipMode) -> void:
	_panel._on_advance()
	_panel.reset_line_input()
	_view._read_history.confirm("after")
	_view.playback_settings.skip_mode = mode
	_view.playback_settings.auto_advance = true
	_panel._skip.set_pressed_no_signal(true)
	_panel._on_advance()
	if mode == Playback.SkipMode.READ_ONLY:
		_check(_view._effect_wait != null, "읽음 선조회가 팝업 뒤 읽은 대사에 닿지 않는다")
		_view.get_node("Stage").finish_effects()


func _start(module := false, path := SHEET) -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.autosave_enabled = true
	_view.slots_path = _directory
	_view.playback_settings.instant_text = true
	root.add_child(_view)
	_panel = _view.get_node("Dialogue")
	_close = _view.get_node("PropPopup/Close")
	var commands := [
		_effect("필터", A),
		_effect("필터", B),
		_say("first"),
		_say("before"),
		_effect("대기", {"시간": 200000}),
		{"op": "무대 연출", "값": {"종류": "팝업", "소품": "시험종이"}},
		_effect("필터 해제", {"층": "A"}),
		_effect("필터", A),
		_say("after"),
		{"op": "엔딩", "값": "끝"},
	]
	if module:
		var request := {
			"모듈": "시험",
			"인자": {"층": 2, "즉시": false, "타이머": false},
			"받기": {},
		}
		commands.insert(8, {"op": "플레이", "값": request})
	var definition := {
		"씬": MODULE_PATH,
		"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
		"결과": [LinesStub.SUCCESS],
	}
	var program := {
		"entry": "시작",
		"characters": {},
		"variables": {},
		"assets": {"시험종이": {"종류": "소품", "경로": path}},
		"scenes": {"시작": commands},
		"modules": {"시험": definition},
	}
	_view.play(program, "stage-prop-popup-test")


func _effect(kind: String, values: Dictionary) -> Dictionary:
	return {"op": "무대 연출", "값": values.merged({"종류": kind, "시간": 0, "기다림": false})}


func _say(key: String) -> Dictionary:
	return {"op": "대사", "인물": null, "글": key}


func _at(key: String, layers: Array) -> bool:
	return (
		_view._history.current.get("event", {}).get("글") == key
		and _view.get_node("Stage").snapshot()["filters"] == layers
	)


func _slot_bytes() -> Array:
	var result := []
	for slot: String in ["1.json", "quick.json", "auto.json"]:
		var bytes := FileAccess.get_file_as_bytes(_directory.path_join(slot))
		_check(not bytes.is_empty(), "비교할 슬롯이 있다: " + slot)
		result.append(bytes)
	return result


func _window_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)


func _click(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
