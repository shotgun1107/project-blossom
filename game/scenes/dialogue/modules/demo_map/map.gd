extends Control

signal finished(bundle: Dictionary)
signal request_lines(id: String)
signal save_allowed_changed(allowed: bool)

const T = preload("res://scenes/common/blossom_theme.gd")
const Entry = preload("res://scenes/dialogue/modules/module_entry.gd")
const Command = preload("res://scenes/dialogue/modules/module_command.gd")
const BRIEFING := "briefing"
const READING := "reading"
const ROUTES := "routes"
const CLOSED := "closed"

var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _phase := BRIEFING
var _mouse_pressed_on: Button
var _on_trail := false

@onready var _briefing: Button = $Briefing
@onready var _ferry: Button = $Ferry
@onready var _trail: Button = $Trail
@onready var _hint: Label = $Hint


func _ready() -> void:
	theme = _kit
	$Heading.add_theme_font_override("font", _kit.voice)
	$Heading.add_theme_font_size_override("font_size", 25)
	_hint.add_theme_font_size_override("font_size", T.LABEL)
	_hint.add_theme_color_override("font_color", T.MUTED)
	var command := Command.new()
	_briefing.add_child(command)
	command.place(_briefing.text, Rect2(Vector2.ZERO, _briefing.size))
	for button: Button in [_briefing, _ferry, _trail]:
		button.self_modulate = Color.TRANSPARENT
	for button: Button in [_ferry, _trail]:
		var entry := Entry.new()
		entry.text = button.text
		button.add_child(entry)
		entry.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sync_controls()
	# 이전 화면의 버튼 대신 지도에서 Tab을 시작하되, Enter는 플레이 콜백으로 보낸다.
	grab_focus()


func start(_args: Dictionary) -> void:
	_on_trail = false
	_set_phase(BRIEFING)


func cancel() -> void:
	_set_phase(CLOSED)


func handle_play_input(event: InputEvent) -> void:
	if _phase != BRIEFING and _phase != ROUTES:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var target := _button_at(event.position)
		if event.pressed:
			_mouse_pressed_on = target
		else:
			var pressed := _mouse_pressed_on
			_mouse_pressed_on = null
			if target != null and target == pressed:
				_activate(target)
	elif event.is_action_released(&"ui_accept"):
		if _phase == BRIEFING:
			_activate(_briefing)
		else:
			_activate(_trail if _on_trail else _ferry)
	elif (
		_phase == ROUTES
		and (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"))
	):
		_on_trail = not _on_trail
		_sync_controls()
	elif _phase == ROUTES and event is InputEventKey and not event.pressed:
		match event.keycode:
			KEY_1:
				_activate(_ferry)
			KEY_2:
				_activate(_trail)


func _button_at(point: Vector2) -> Button:
	for button: Button in [_briefing, _ferry, _trail]:
		if not button.disabled and button.get_global_rect().has_point(point):
			return button
	return null


func pause_for_lines() -> void:
	focus_mode = FOCUS_NONE
	_set_phase(READING)


func resume_after_lines() -> void:
	_set_phase(ROUTES)
	focus_mode = FOCUS_ALL
	grab_focus()


func can_save() -> bool:
	return _phase == ROUTES


func snapshot() -> Dictionary:
	if _phase == ROUTES and _on_trail:
		return {"phase": ROUTES, "trail": true}
	return {"phase": _phase}


func restore(args: Dictionary, point: Dictionary) -> bool:
	# 진입 사본은 되감기용이며, 슬롯의 현재 사본은 경로 선택 대기 상태만 저장한다.
	var phase: Variant = point.get("phase")
	var trail: Variant = point.get("trail", false)
	if not args.is_empty() or point.size() != 1 + int(point.has("trail")) or not phase is String:
		return false
	if not trail is bool or (point.has("trail") and phase != ROUTES):
		return false
	if phase != BRIEFING and phase != ROUTES:
		return false
	_on_trail = trail
	_phase = phase
	return true


func _activate(button: Button) -> void:
	if button == _briefing:
		request_lines.emit("시연지도안내")
	else:
		_set_phase(CLOSED)
		finished.emit({"노드": "나루" if button == _ferry else "오솔길"})


func _set_phase(phase: String) -> void:
	var was_allowed := can_save()
	_mouse_pressed_on = null
	_phase = phase
	if is_inside_tree():
		_sync_controls()
	if can_save() != was_allowed:
		save_allowed_changed.emit(can_save())


func _sync_controls() -> void:
	_briefing.disabled = _phase != BRIEFING
	_ferry.disabled = _phase != ROUTES
	_trail.disabled = _phase != ROUTES
	_briefing.visible = not _briefing.disabled
	_ferry.visible = not _ferry.disabled
	_trail.visible = not _trail.disabled
	_hint.visible = _phase != READING
	match _phase:
		BRIEFING:
			_hint.text = "클릭하거나 Enter로 갈림길 안내를 읽으세요."
		READING:
			_hint.text = "안내를 읽는 중입니다."
		ROUTES:
			_hint.text = "← → 또는 1 / 2 · Enter로 %s 선택" % ("오솔길" if _on_trail else "나루")
			_ferry.set_pressed_no_signal(not _on_trail)
			_trail.set_pressed_no_signal(_on_trail)
			_ferry.get_child(0).pointed = not _on_trail
			_trail.get_child(0).pointed = _on_trail


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), T.BACKGROUND)
