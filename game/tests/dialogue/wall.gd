extends SceneTree

const Scene = preload("res://scenes/dialogue/view.tscn")

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for resolution: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = resolution
		var view: Control = Scene.instantiate()
		view.autostart = false
		root.add_child(view)
		await _read(view.get_node("Stage"), view.get_node("Dialogue"))
		view.free()
	quit(1 if _failed else 0)


func _read(stage: Control, panel: Control) -> void:
	var wall: Control = panel.get_node("Shade")
	var speech: Control = panel.get_node("Line/Margin/Text")
	var label: Label = speech.get_node("Speaker")
	var body: Label = speech.copy
	panel.instant_text = false
	panel.run_line({"글": "첫 문장이 끝나기 전에 넘김 표식이 없어야 한다.", "name_key": ""})
	await process_frame
	_check(wall.visible and not label.visible and wall.source < 0, "서술에서 출처 숨김")
	_check(not speech.advance_visible, "출력 중 넘김 숨김")
	panel._advance.pressed.emit()
	_check(speech.advance_visible, "출력 후 넘김 표시")
	panel.cancel_line()
	for id in ["가", "나", "다"]:
		stage.run_stage({"op": "등장", "값": {"인물": id, "표정": "기본"}, "name_key": id})
	for id in ["가", "나", "다"]:
		panel.run_line(
			{"글": "끝까지 읽을 수 있는 긴 문장입니다. ".repeat(9), "name_key": id.repeat(64), "인물": id}
		)
		await process_frame
		await process_frame
		var actor: Control = stage._actors[id]["label"]
		_check(
			is_equal_approx(wall.source * stage.size.x, actor.get_rect().get_center().x), "화자 위치"
		)
		_check(label.visible and label.position.x == body.position.x, "이름과 본문의 시작축")
		_check(label.get_rect().end.y <= body.position.y, "긴 이름과 본문 분리")
		_check(panel.get_rect().encloses(wall.get_rect()), "판 전체 표시")
		for part: Label in [label, body]:
			_check(wall.get_global_rect().encloses(part.get_global_rect()), "판 안에 글 표시")
			_check(part.get_line_count() == part.get_visible_line_count(), "모든 줄 표시")
		panel.cancel_line()
	panel.run_options(["첫째", "둘째", "셋째", "넷째", "다섯째", "여섯째"])
	await process_frame
	var choices: Control = panel._choices
	_check(wall.visible and wall.source < 0 and not label.is_visible_in_tree(), "선택에서 출처 숨김")
	_check(not speech.advance_visible and choices._dial.visible, "선택 바늘만 표시")
	for button: Button in choices.get_children():
		button.grab_focus()
		await process_frame
		_check(wall.get_global_rect().encloses(button.get_global_rect()), "초점 항목을 판 안에 표시")
		_check(choices.rows[button.get_index()].current, "초점과 밑줄 일치")
	panel.cancel_options()
	panel.present_regression({"current_checkpoint": "시연수문"}, {"시연수문방향": true}, [])
	panel.run_options(["첫째", "둘째"])
	await process_frame
	await process_frame
	var edge: float = wall.position.y - wall.SHUTTER * wall.em
	var notice: Rect2 = panel._regression.get_rect()
	_check(edge < notice.position.y and wall.get_rect().encloses(notice), "차음선이 회귀 안내를 가리지 않는다")
	_check(notice.end.y <= panel._options.position.y, "복귀 안내와 답이 겹치지 않는다")
	panel.cancel_options()
	for use_pad in [false, true]:
		await _check_fresh_focus(panel, wall, use_pad)


func _check_fresh_focus(panel: Control, wall: Control, use_pad: bool) -> void:
	panel.present_regression({"current_checkpoint": "시연수문"}, {"시연수문방향": true}, ["첫째"])
	panel.run_options(["첫째", "둘째"])
	await process_frame
	await process_frame
	var choices: Control = panel._choices
	var badge: Label = choices.get_child(1).get_child(0)
	_check(panel._choose_again.has_focus() and not choices._dial.visible, "안내에서 답 바늘 숨김")
	for index in [1, 0]:
		var answer: Button = choices.get_child(index)
		for down in [true, false]:
			if use_pad:
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_DPAD_DOWN if index == 1 else JOY_BUTTON_DPAD_UP
				pad.pressed = down
				root.push_input(pad, true)
			else:
				var key := InputEventKey.new()
				key.keycode = KEY_ENTER if index == 1 else KEY_UP
				key.pressed = down
				root.push_input(key, true)
		await process_frame
		_check(
			answer.has_focus() and choices._dial.visible and choices.rows[index].current,
			"초점과 바늘·밑줄 일치"
		)
		_check(not choices.rows[1 - index].current, "다른 답에 밑줄 없음")
		_check(wall.get_global_rect().encloses(answer.get_global_rect()), "회귀 선택을 판 안에 표시")
		_check(badge.is_visible_in_tree() and badge.text == "새 선택", "초점과 무관하게 새 선택 유지")
		_check(wall.get_global_rect().encloses(badge.get_global_rect()), "새 선택 표시도 판 안에 유지")
	panel.cancel_options()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
