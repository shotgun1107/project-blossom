extends Node

const TITLE := preload("res://scenes/title/title.tscn")
const VIEW := preload("res://scenes/dialogue/view.gd")
const SITE := preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const SIZE := Vector2i(1920, 1080)
const LINE := "Dialogue/Line/Margin/Text"

var _title: Control
@onready var _root := get_tree().root


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3 or DisplayServer.get_name() == "headless":
		_fail("그래픽 화면과 데이터 폴더, 경로 JSON, 출력 PNG가 필요합니다.")
		return
	var steps: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not steps is Array or steps.is_empty():
		_fail("캡처 경로를 읽을 수 없습니다.")
		return
	_root.gui_embed_subwindows = true
	TranslationServer.set_locale("ko")
	# 커뮤니티 버튼은 주소가 있는 배포 상태를 별도로 찍는다.
	if args[2].get_file() == "community.png":
		ProjectSettings.set_setting("blossom/community_url", "https://example.invalid/")
	_title = TITLE.instantiate()
	_title.data_directory = args[0]
	add_child(_title)
	await RenderingServer.frame_post_draw
	for step: Array in steps:
		if not await _step(step[0], step[1]):
			_fail("단계 실패 · %s %s" % [step[0], str(step[1])])
			return
	await get_tree().create_timer(0.55).timeout
	await RenderingServer.frame_post_draw
	var frame := _root.get_texture().get_image()
	if frame == null or frame.get_size() != SIZE:
		_fail("뷰포트에서 1920×1080 화면을 읽을 수 없습니다.")
	elif frame.save_png(args[2]) != OK:
		_fail("PNG를 저장할 수 없습니다.")
	else:
		_title.queue_free()
		await get_tree().process_frame
		get_tree().quit()


func _fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)


func _view() -> VIEW:
	return _title.get_node_or_null("DialogueView") as VIEW


func _module() -> Control:
	var view := _view()
	if view != null and view._module_call != null and view._module_call.can_play():
		return view._module_call.scene as Control
	return null


func _wait(ready: Callable) -> bool:
	var until := Time.get_ticks_msec() + 4000
	while not ready.call():
		if Time.get_ticks_msec() >= until:
			return false
		await get_tree().process_frame
	return true


func _step(op: String, arg: Variant) -> bool:
	match op:
		"restore_start":
			var error := preload("res://tests/dialogue/main_route.gd").restore_start(_view())
			return error.is_empty() and await _line(arg, false)
		"line", "advance":
			return await _line(arg, op == "advance")
		"saved":
			return preload("res://dialogue/slots.gd").has_slot(_view().slots_path, int(arg))
		"key":
			await _key(OS.find_keycode_from_string(arg))
			return true
		"choose", "choice", "click", "enabled", "visible", "hidden":
			return await _control_step(op, arg)
		_:
			return await _module_step(op, arg)


func _line(id: String, advance: bool) -> bool:
	var ready := func() -> bool:
		var view := _view()
		return (
			view != null
			and view.get_node("Dialogue/Line").visible
			and view.get_node("Dialogue")._line_key == id
		)
	if not await _wait(ready):
		return false
	var view := _view()
	var body: Label = view.get_node(LINE + "/Body")
	var button: Button = view.get_node(LINE + "/Advance")
	if body.visible_characters != -1:
		await _click_button(button)
	if body.visible_characters != -1:
		return false
	if advance:
		await _click_button(button)
	return true


func _control(path: String) -> Node:
	# 설정 탭과 콘텐츠는 실행 중 이름 없는 컨테이너 아래에 배치된다.
	var parts := path.split("/**/", true, 1)
	var parent := _title.get_node_or_null(NodePath(parts[0]))
	if parent == null or parts.size() == 1:
		return parent
	return parent.find_child(parts[1], true, false)


func _control_step(op: String, id: String) -> bool:
	var choice := op in ["choose", "choice"]
	var find := _choice.bind(id) if choice else _control.bind(id)
	var ready := func() -> bool:
		var node: Node = find.call()
		if node is Window:
			return node.visible == (op != "hidden")
		if not node is Control or node.is_visible_in_tree() != (op != "hidden"):
			return false
		return (
			op not in ["choose", "choice", "click", "enabled"]
			or (node is BaseButton and not node.disabled)
		)
	if not await _wait(ready):
		return false
	if op in ["choose", "click"]:
		await _click_button(find.call())
	return true


func _choice(id: String) -> Button:
	var view := _view()
	if view == null or not view.get_node("Dialogue/Options").visible:
		return null
	for button: Button in view.get_node("Dialogue")._choices.get_children():
		if button.text == view.tr(id):
			return button
	return null


func _module_step(op: String, arg: Variant) -> bool:
	var ready := func() -> bool:
		var scene := _module()
		if scene == null:
			return false
		match op:
			"module":
				return _view()._module_call.entry["module"]["id"] == arg
			"area":
				return (
					scene is SITE
					and arg in scene.get_area_ids()
					and scene.get_area_rect(arg).has_area()
				)
			"checked":
				return scene is SITE and scene.get_checked_ids() == ([] if arg == "" else [arg])
		return false
	if not await _wait(ready):
		return false
	var scene := _module()
	if op == "area":
		await _mouse(scene.get_area_rect(arg).get_center())
	return true


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


func _click_button(button: BaseButton) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var window := button.get_window()
	if window != _root:
		point += Vector2(window.position)
	await _mouse(point)


func _mouse(point: Vector2) -> void:
	# 루트의 논리 좌표를 사용해 내장된 창에도 실제 GUI 입력 경로로 전달한다.
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	_root.push_input(motion, true)
	await get_tree().process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_root.push_input(event, true)
		await get_tree().process_frame
