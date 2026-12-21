extends SceneTree

const Scene = preload("res://scenes/dialogue/view.tscn")

var _view := Scene.instantiate()
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(5).timeout.connect(quit.bind(2))
	_view.program_path = "res://tests/dialogue/fixtures/slots/program.json"
	root.add_child(_view)
	var panel: Control = _view.get_node("Dialogue")
	await process_frame
	var body: Label = panel.get_node("Line/Margin/Text/Body")
	_key(KEY_H)
	_check(not body.is_visible_in_tree(), "H로 본문 숨김")
	var count := body.visible_characters
	panel._process(1)
	_check(body.visible_characters == count, "숨긴 동안 출력 정지")
	_key(KEY_H)
	_key(KEY_ENTER)
	_check(body.is_visible_in_tree() and body.visible_characters == -1, "첫 입력은 출력만 완성")
	await process_frame
	_key(KEY_SPACE)
	await process_frame
	var options: Control = panel.get_node("Options")
	_check(options.visible and panel._auto.disabled and panel._skip.disabled, "응답 대기")
	_key(KEY_DOWN)
	var second := root.gui_get_focus_owner()
	var settings := _view.get_node("Settings")
	_key(KEY_O)
	settings._large.pressed.emit()
	settings._reduce_shake_flash.button_pressed = true
	settings.hide()
	_check(panel._choices.rows[0].em > 21 and second.has_focus(), "현재 응답 확대와 초점 유지")
	_key(KEY_UP)
	_check(panel._choices._dial.angles == Vector2(-6, -30), "동작 줄이기는 첫 답으로 즉시 이동한다")
	_key(KEY_DOWN)
	_check(panel._choices._dial.angles == Vector2(6, 30), "두 번째 답으로도 즉시 이동한다")
	var motion: Tween = panel._choices._dial._motion
	_check(not motion or not motion.is_running(), "초점 이동 애니메이션이 남지 않는다")
	_key(KEY_H)
	_key(KEY_ESCAPE)
	_check(options.is_visible_in_tree() and not _view._menu.visible, "그림에서 한 단계만 복귀")
	_check(second == root.gui_get_focus_owner() and panel._choice_index == 1, "선택 위치 복원")
	_key(KEY_ENTER)
	_check(_view._history.current.cursor.scene == "직행", "같은 대답으로 진행")
	_view.queue_free()
	await _check_badges()
	await create_timer(.3).timeout
	quit(1 if _failed else 0)


func _check_badges() -> void:
	var view := Scene.instantiate()
	view.autostart = false
	view.clues_path = "user://reading-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(view)
	var data: Dictionary = view.SlotRestore.read_program(view.PROGRAM_PATH)
	data.program.entry = "시연나루"
	view.playback_settings.instant_text = true
	view.play(data.program)
	var panel: Control = view.get_node("Dialogue")
	panel._advance.pressed.emit()
	var replies: Control = panel._choices
	for right: bool in [false, true]:
		replies.kit.right = right
		await process_frame
		var row: Control = replies.rows[1]
		_check(row.em > 21, "이후 선택지의 양쪽 배치에 큰 글자 적용")
		var button := row.get_parent()
		var mark: Label = button.get_child(0)
		_check(row.history.is_empty() and button.get_child_count() == 1, "표식을 한 번만 그린다")
		_check(mark.is_visible_in_tree() and mark.text == "단서로 열린 길", "단서 표식 표시")
		_check(not mark.get_global_rect().intersects(row.copy.get_global_rect()), "답과 표식 분리")
		_check(row.copy.get_line_count() == row.copy.get_visible_line_count(), "답 전체를 표시")
	replies.kit.right = false
	view.queue_free()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true
