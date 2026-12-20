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
	_key(KEY_H)
	_key(KEY_ESCAPE)
	_check(options.is_visible_in_tree() and not _view._menu.visible, "그림에서 한 단계만 복귀")
	_check(second == root.gui_get_focus_owner() and panel._choice_index == 1, "선택 위치 복원")
	_key(KEY_ENTER)
	_check(_view._history.current.cursor.scene == "직행", "같은 대답으로 진행")
	_view.queue_free()
	await create_timer(.3).timeout
	quit(1 if _failed else 0)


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
