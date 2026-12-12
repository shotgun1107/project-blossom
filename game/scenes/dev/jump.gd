extends CanvasLayer

const Session = preload("res://scenes/dev/session.gd")
const Runner = preload("res://dialogue/runner.gd")

var _location := LineEdit.new()
var _scenes := OptionButton.new()
var _fields := GridContainer.new()
var _message := Label.new()
var _editors: Dictionary[String, Control] = {}
var _clues: Dictionary[String, CheckBox] = {}
var _point: Dictionary
var _last_scene := ""
var _last_state: Dictionary
var _mode: ProcessMode
var _focus: Control

@onready var _view: Control = get_parent()


func _ready() -> void:
	name = "DevJump"
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var shade := ColorRect.new()
	shade.color = Color("192432")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	shade.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 28)
	body.add_theme_constant_override("separation", 12)
	var header := HBoxContainer.new()
	body.add_child(header)
	var title := _label(header, "개발 도구   ·   F12")
	title.add_theme_color_override("font_color", Color("ffce85"))
	title.add_theme_font_size_override("font_size", 20)
	_location.editable = false
	_location.add_theme_color_override("font_uneditable_color", Color.WHITE)
	_location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_location)
	_button(header, "위치 복사", _copy_location)
	_scenes.fit_to_longest_item = false
	body.add_child(_scenes)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	body.add_child(scroll)
	_fields.columns = 2
	_fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_fields)
	_message.add_theme_color_override("font_color", Color("ffce85"))
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_message)
	var actions := HBoxContainer.new()
	body.add_child(actions)
	_label(actions, "적용 후 타이틀에 돌아갈 때까지 일반 저장과 불러오기가 꺼집니다.")
	_button(actions, "취소", _close)
	_button(actions, "적용", _apply)


func _label(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.tooltip_text = text
	parent.add_child(label)
	return label


func _button(parent: Node, text: String, action: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(96, 36)
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_F12 and not (visible and event.keycode == KEY_ESCAPE):
		return
	get_viewport().set_input_as_handled()
	if visible:
		_close()
	elif _view.is_visible_in_tree() and not _view._program.is_empty():
		_open()


func _open() -> void:
	# 확인 창은 호출한 슬롯·설정 창의 자식으로 옮겨진 뒤 그곳에서 숨겨진다.
	if _view._confirm.visible:
		return
	for path in ["Slots", "Settings", "Backlog", "PropPopup"]:
		if _view.get_node(path).visible:
			return
	if _view._restoring or _view._leaving or _view._waiting_for_clue_retry or _view._stage_wait():
		return
	var call: Variant = _view._module_call
	_point = _view._history.current if call == null else call.entry
	if _point.is_empty() and (_view._running or _last_scene.is_empty()):
		return
	if call != null:
		call.forget_presses()
	_mode = _view.process_mode
	_focus = get_viewport().gui_get_focus_owner()
	_view.process_mode = Node.PROCESS_MODE_DISABLED
	_scenes.clear()
	if _point.is_empty():
		# 첫 선택 조건이 맞지 않으면 대기점이 없다. 입력을 고쳐 다시 들어갈 수 있게 한다.
		_location.text = "진입 실패 · " + _last_scene
		_scenes.add_item(_last_scene + " 다시 시도")
	else:
		var cursor: Dictionary = _point["cursor"]
		_location.text = (
			"%s:%d · %s" % [cursor["scene"], int(cursor["index"]) + 1, _point["event"]["op"]]
		)
		_scenes.add_item("현재 위치 유지" if call == null else "현재 모듈 처음부터")
	var program: Dictionary = _view._program
	var scenes: Array = program["scenes"].keys()
	for module: Dictionary in program.get("modules", {}).values():
		for fragment: String in module.get("대사조각", []):
			scenes.erase(fragment)
	scenes.sort()
	for scene: String in scenes:
		_scenes.add_item(scene)
	_fill(program, _point.get("state", _last_state))
	_message.text = _view.status.text if _point.is_empty() else "장면을 고르면 무대와 이력을 지우고 첫 명령부터 실행합니다."
	show()
	_scenes.grab_focus()


func _toggle(enabled: bool) -> CheckBox:
	var check := CheckBox.new()
	check.text = "꺼짐"
	check.toggled.connect(func(on: bool) -> void: check.text = "켜짐" if on else "꺼짐")
	check.button_pressed = enabled
	return check


func _fill(program: Dictionary, state: Dictionary) -> void:
	_editors.clear()
	_clues.clear()
	for child: Node in _fields.get_children():
		child.free()
	for id: String in program["variables"]:
		var spec: Dictionary = program["variables"][id]
		var value: Variant = state[id]
		var editor: Control
		var label := id
		match spec["타입"]:
			"논리":
				editor = _toggle(value)
			"문자열열거":
				editor = OptionButton.new()
				for item: String in spec["허용값"]:
					editor.add_item(item)
				editor.select(spec["허용값"].find(value))
			"정수":
				editor = LineEdit.new()
				editor.text = str(int(value))
				label += "   (%d ~ %d)" % [spec["최소"], spec["최대"]]
		_label(_fields, label)
		editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fields.add_child(editor)
		_editors[id] = editor
	for id: String in program.get("clues", {}):
		_label(_fields, "전역 단서 · " + id)
		var check := _toggle(_view._clues.has(id))
		_fields.add_child(check)
		_clues[id] = check


func _copy_location() -> void:
	_location.grab_focus()
	_location.select_all()
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(_location.text)
		_message.text = "현재 위치를 복사했습니다."
	else:
		_message.text = "클립보드를 사용할 수 없어 위치를 선택했습니다."


func _close() -> void:
	hide()
	_view.process_mode = _mode
	if is_instance_valid(_focus) and _focus.is_visible_in_tree():
		_focus.grab_focus()


func _apply() -> void:
	var changes := {}
	for id: String in _editors:
		var editor := _editors[id]
		if editor is CheckBox:
			changes[id] = editor.button_pressed
		elif editor is OptionButton:
			changes[id] = editor.get_item_text(editor.selected)
		else:
			if not editor.text.is_valid_int():
				_message.text = "%s에 정수를 입력하세요." % id
				return
			changes[id] = editor.text.to_int()
	var state := {}
	var error := Runner._apply_changes(_view._program["variables"], state, changes, false)
	if not error.is_empty():
		_message.text = error
		return
	var clues := {}
	for id: String in _clues:
		if _clues[id].button_pressed:
			clues[id] = true
	var scene := _last_scene if _point.is_empty() else ""
	if _scenes.selected > 0:
		scene = _scenes.get_item_text(_scenes.selected)
	if not scene.is_empty():
		_last_scene = scene
		_last_state = state.duplicate()
	error = Session.apply(_view, _point, scene, state, clues)
	if error.is_empty():
		_focus = null
		_close()
	else:
		_message.text = error
