extends SceneTree

const ViewScene = preload("res://scenes/dialogue/view.tscn")

var _failed := false
var _answers: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	var view: Control = ViewScene.instantiate()
	view.autostart = false
	root.add_child(view)
	var panel: Control = view.get_node("Dialogue")
	var scroll: ScrollContainer = panel.get_node("Options")
	panel.option_confirmed.connect(_answers.append)
	var long_text := "선택지의 여러 줄이 모두 보이는지 확인한다. ".repeat(2)
	var choices := ["첫째 " + long_text, "둘째 " + long_text, "셋째 " + long_text.repeat(2)]
	panel.run_options(choices)
	await process_frame
	await process_frame
	var buttons: Array = panel._choices.get_children()
	_check(scroll.get_v_scroll_bar().visible, "긴 목록의 스크롤 막대")
	_check_page(scroll, buttons, 0)
	await _key(KEY_DOWN)
	_check_page(scroll, buttons, 1)
	await _key(KEY_DOWN)
	_check_page(scroll, buttons, 2)
	await _key(KEY_UP)
	_check_page(scroll, buttons, 1)
	await _key(KEY_UP)
	_check_page(scroll, buttons, 0)

	scroll.scroll_vertical = 1
	await process_frame
	_check(not scroll.get_global_rect().intersects(buttons[0].get_global_rect()), "첫 버튼이 화면 밖으로 이동")
	await _key(KEY_ENTER)
	_check(_answers.is_empty(), "가려진 초점에서 Enter를 눌러도 확정하지 않는다")
	if _answers.is_empty():
		_click(buttons[0])
		_check(_answers.is_empty(), "가려진 버튼을 클릭해도 확정하지 않는다")
		await _key(KEY_DOWN)
		await _key(KEY_DOWN)
		await _key(KEY_ENTER)
		_check(_answers == [2], "보이는 마지막 선택만 확정한다")
	panel.run_options(choices)
	await process_frame
	await process_frame
	_check_page(scroll, panel._choices.get_children(), 0)
	await _key(KEY_ENTER)
	_check(_answers == [2, 0], "다시 열면 첫 항목부터 선택한다")
	await _regression(panel, scroll, long_text)
	view.free()
	if not _failed:
		print("긴 선택지의 스크롤·방향키·Enter·클릭 확인")
	quit(1 if _failed else 0)


func _regression(panel: Control, scroll: ScrollContainer, text: String) -> void:
	var choices := []
	for i in 12:
		choices.append("%d. %s" % [i, text])
	_answers.clear()
	panel.present_regression({"current_checkpoint": "시연수문"}, {"시연수문방향": true}, [])
	panel.run_options(choices)
	await process_frame
	await process_frame
	var buttons: Array = panel._choices.get_children()
	_check(panel._choose_again.has_focus(), "회귀 안내에서 시작한다")
	_check(root.get_visible_rect().encloses(panel._regression.get_global_rect()), "회귀 안내 전체 표시")
	_check(scroll.get_global_rect().encloses(buttons[0].get_global_rect()), "안내 중 첫 답 전체 표시")
	_check(scroll.get_v_scroll_bar().visible, "회귀 선택도 스크롤한다")
	await _key(KEY_ENTER)
	_check_page(scroll, buttons, 0)
	scroll.scroll_vertical = 1
	await process_frame
	_check(not scroll.get_global_rect().intersects(buttons[0].get_global_rect()), "회귀 첫 답을 가린다")
	await _key(KEY_ENTER)
	_check(_answers.is_empty(), "회귀 직후 보이지 않는 답을 확정하지 않는다")
	if not _answers.is_empty():
		return
	_click(buttons[0])
	_check(_answers.is_empty(), "회귀 목록 밖의 답을 클릭해도 확정하지 않는다")
	for i in range(1, choices.size()):
		await _key(KEY_DOWN)
		_check_page(scroll, buttons, i)
	await _key(KEY_ENTER)
	_check(_answers == [11], "회귀 마지막 답을 확정한다")

	panel.present_regression({"current_checkpoint": "시연수문"}, {"시연수문방향": true}, choices)
	panel.run_options(choices)
	await process_frame
	await process_frame
	_check(panel._repeat_hint.has_focus(), "반복 회귀는 방향키 안내에서 시작한다")
	await _key(KEY_UP)
	_check_page(scroll, panel._choices.get_children(), 11)
	await _key(KEY_ENTER)
	_check(_answers == [11, 11], "반복 회귀 안내에서 위 방향으로 이동해 마지막 답을 고른다")


func _check_page(scroll: ScrollContainer, buttons: Array, index: int) -> void:
	var area := scroll.get_global_rect()
	_check(root.get_visible_rect().encloses(area), "목록이 실제 화면 안에 있다")
	_check(buttons[index].has_focus(), "초점 위치 %d" % index)
	_check(area.encloses(buttons[index].get_global_rect()), "초점 항목 전체 표시 %d" % index)
	for button: Button in buttons:
		var rect := button.get_global_rect()
		_check(not area.intersects(rect) or area.encloses(rect), "항목 경계에서만 잘린다")


func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
