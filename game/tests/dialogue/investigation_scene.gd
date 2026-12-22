extends SceneTree

const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const TestScene = preload("res://tests/dialogue/fixtures/investigation/investigation.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const PROGRAM := "res://tests/dialogue/fixtures/investigation/program.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_inputs()
	_check_boundaries()
	await _keyboard_route(false)
	await _keyboard_route(true)
	if _failures == 0:
		print("현장조사 입력·신호 및 두 반환 갈래 검사 통과")
	quit(0 if _failures == 0 else 1)


func _check_inputs() -> void:
	var scene: Investigation = TestScene.instantiate()
	var focuses: Array[String] = []
	var requests: Array[String] = []
	var checks: Array[String] = []
	var saves: Array[bool] = []
	scene.focus_changed.connect(focuses.append)
	scene.request_lines.connect(requests.append)
	scene.area_checked.connect(checks.append)
	scene.save_allowed_changed.connect(saves.append)
	root.add_child(scene)
	scene.start({"현장": 7})
	_check(
		scene.has_focus() and scene.get_focus_id() == "A" and scene.get_area_ids() == ["A", "B"],
		"표시가 없어도 루트와 첫 영역에 초기 포커스를 둔다"
	)

	scene.set_background_rect(Rect2(100, 120, 600, 180))
	var a := Vector2(101, 121)
	var b := Vector2(400, 121)
	var margin := Vector2(700, 121)
	for point in [b, margin, b, a]:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		scene.handle_play_input(motion)
	for key in [KEY_LEFT, KEY_TAB, KEY_RIGHT]:
		scene.handle_play_input(_key(key, true))
	_check(focuses == ["A", "B", "A", "B", "A"], "마우스와 순환 키가 같은 포커스 신호를 낸다")

	scene.handle_play_input(_mouse(b, true))
	scene.handle_play_input(_mouse(a, false))
	scene.handle_play_input(_mouse(margin, true))
	scene.handle_play_input(_mouse(margin, false))
	_check(requests.is_empty(), "한 영역에서 누르고 놓지 않으면 조각을 열지 않는다")

	scene.handle_play_input(_mouse(b, true))
	_check(requests.is_empty(), "클릭 누름만으로는 열지 않는다")
	scene.handle_play_input(_mouse(b, false))
	scene.handle_play_input(_key(KEY_ENTER, false))
	scene.resume_after_lines()
	_check(
		requests == ["선택조각"] and checks.is_empty() and saves == [true, false],
		"신호를 보낸 뒤 조각 재생·완료 전까지는 입력과 저장을 잠근다"
	)
	scene.pause_for_lines()
	scene.resume_after_lines()
	scene.resume_after_lines()
	scene.handle_play_input(_key(KEY_ENTER, false))
	_check(
		scene.get_checked_ids() == ["B"] and checks == ["B"] and requests == ["선택조각"],
		"복귀만 확인 신호를 한 번 내고 확인한 영역은 다시 열리지 않는다"
	)
	_check(
		scene.get_focus_id() == "B" and scene.has_focus() and saves == [true, false, true],
		"선택 영역에서 저장 가능한 선택 대기로 돌아간다"
	)

	scene.handle_play_input(_key(KEY_RIGHT, true))
	scene.handle_play_input(_key(KEY_ENTER, false))
	scene.pause_for_lines()
	scene.cancel()
	scene.resume_after_lines()
	_check(
		requests == ["선택조각", "필수조각"] and checks == ["B"] and not scene.can_save(),
		"취소한 조각의 늦은 복귀를 무시한다"
	)
	scene.free()


func _check_boundaries() -> void:
	var cases := {
		Vector2(119, 232): ["필수조각"],
		Vector2(120, 232): ["선택조각"],
		Vector2(121, 232): ["선택조각"],
		Vector2(599, 232): ["선택조각"],
		Vector2(600, 232): [],
		Vector2(601, 232): [],
		Vector2(120, 399): ["선택조각"],
		Vector2(120, 400): [],
	}
	for point: Vector2 in cases:
		var scene: Investigation = TestScene.instantiate()
		var requests: Array[String] = []
		scene.request_lines.connect(requests.append)
		root.add_child(scene)
		scene.start({"현장": 7})
		scene.set_background_rect(Rect2(0, 130, 600, 270))
		scene.handle_play_input(_mouse(point, true))
		scene.handle_play_input(_mouse(point, false))
		_check(requests == cases[point], "%s의 요청: 기대 %s, 실제 %s" % [point, cases[point], requests])
		scene.free()


func _keyboard_route(with_optional: bool) -> void:
	var view: View = ViewScene.instantiate()
	view.autostart = false
	var args := OS.get_cmdline_user_args()
	view.slots_path = args[0] if not args.is_empty() else "res://../build/tmp"
	view.playback_settings.instant_text = true
	root.add_child(view)
	view.play_file(PROGRAM)
	var scene := view.get_node_or_null("ModuleHost/Investigation") as Investigation
	_check(scene != null, "실제 연결자가 표시 없는 조사 씬을 연다")
	if scene == null:
		view.free()
		return
	var requests: Array[String] = []
	var checks: Array[String] = []
	var results: Array[Dictionary] = []
	scene.request_lines.connect(requests.append)
	scene.area_checked.connect(checks.append)
	scene.finished.connect(results.append)

	if with_optional:
		await _close_slots(view)
		_check(requests.is_empty() and checks.is_empty(), "슬롯을 닫은 Enter는 조사를 시작하지 않는다")
		_tap_key(KEY_RIGHT)
		_tap_key(KEY_ENTER)
		_check(requests == ["선택조각"], "다음 별도 Enter가 선택 조각을 연다")
		_tap_key(KEY_ENTER)
		await _input_frames()
		_check(
			requests == ["선택조각"] and checks == ["B"] and scene.get_focus_id() == "B",
			"마지막 Enter는 조각만 닫고 선택 영역을 한 번 확인한다"
		)
		_tap_key(KEY_LEFT)
	_tap_key(KEY_ENTER)
	_check(
		not requests.is_empty() and requests.back() == "필수조각" and results.is_empty(),
		"필수 조각을 열어도 아직 반환하지 않는다"
	)
	await process_frame
	_tap_key(KEY_ENTER)
	await process_frame
	_check("A" not in checks and results.is_empty(), "필수 조각의 첫 줄만 읽으면 확인하지 않는다")
	_tap_key(KEY_ENTER)
	await _input_frames()
	var expected := ["B", "A"] if with_optional else ["A"]
	var bundle := {"둘다": with_optional, "점수": 5 if with_optional else 2}
	# 실행 JSON에서 읽은 행의 수는 float이고 실행기가 정수 상태로 적용한다.
	var returned := {"둘다": with_optional, "점수": float(bundle["점수"])}
	_check(
		checks == expected and results == [returned],
		"종료 집합에 대응하는 완전한 묶음을 한 번 반환한다: %s / %s" % [checks, results]
	)
	_check(
		(
			view._module_call == null
			and view._history.current.get("state") == bundle
			and view.status.text == "엔딩"
			and view._history.current["event"]["값"] == ("둘다확인" if with_optional else "필수확인")
		),
		"키보드만으로 선언된 후속 엔딩에 도착한다: " + view.status.text
	)
	view.free()


func _close_slots(view: View) -> void:
	_tap_key(KEY_ESCAPE)
	var button: Button = view.get_node("HistoryControls/OpenSlots")
	for press in range(16):
		if button.has_focus():
			break
		_tap_key(KEY_TAB)
	_check(button.has_focus(), "조사 루트에서 Tab으로 공통 슬롯 버튼에 접근한다")
	_tap_key(KEY_ENTER)
	await process_frame
	var slots: Window = view.get_node("Slots")
	_check(slots.visible, "키보드로 슬롯을 연다")
	slots.get_node("Margin/Layout/Close").grab_focus()
	_tap_key(KEY_ENTER)
	_check(not slots.visible, "Enter로 슬롯을 닫는다")


func _key(code: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _tap_key(code: Key) -> void:
	for pressed: bool in [true, false]:
		Input.parse_input_event(_key(code, pressed))
		Input.flush_buffered_events()


func _mouse(point: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


func _input_frames() -> void:
	for frame in range(3):
		await physics_frame
		await process_frame
	await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
