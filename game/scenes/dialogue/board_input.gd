extends Panel

const ModuleCall = preload("res://scenes/dialogue/module_call.gd")

var _origin: Control
var _mouse_press := false
var _mode: ProcessMode
var _held: Dictionary[Vector3i, bool] = {}

@onready var _view: Control = get_parent()
@onready var _opener: Button = $"../Dialogue/QuickControls/OpenBoard"


func _ready() -> void:
	_opener.pressed.connect(_open)
	$Close.pressed.connect(close)


func _available() -> bool:
	if not _opener.is_visible_in_tree() or _view._leaving or _view._restoring:
		return false
	if _view._confirm.visible or _view._menu.visible or _view._popup.point != null:
		return false
	if $"../Slots".visible or $"../Settings".visible:
		return false
	var call: ModuleCall = _view._module_call
	return call == null or call.can_play() or call.line_wait != null


func _open() -> void:
	if visible or not _available():
		return
	if not _mouse_press:
		_origin = get_viewport().gui_get_focus_owner()
	# 보드 직전에 누른 키와 열기 버튼도 닫힌 뒤의 새 입력과 구분한다.
	for press: Vector3i in _held:
		_held[press] = true
	if _view._module_call != null:
		_view._module_call.forget_presses()
	# 조각을 끝내거나 대기점을 다시 만들지 않고 모듈의 Timer와 무대 Tween까지 멈춘다.
	_mode = _view.process_mode
	process_mode = PROCESS_MODE_ALWAYS
	_view.process_mode = PROCESS_MODE_DISABLED
	show()
	$Close.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	_view.process_mode = _mode
	process_mode = PROCESS_MODE_INHERIT
	if is_instance_valid(_origin) and _origin.is_visible_in_tree():
		_origin.grab_focus()
	_origin = null


func _input(event: InputEvent) -> void:
	var press := ModuleCall.press_id(event)
	if press != Vector3i.ZERO:
		if event.is_pressed() and not event.is_echo():
			_held[press] = visible
		else:
			var blocked: bool = _held.get(press, false)
			if not event.is_echo():
				_held.erase(press)
			if blocked and not visible:
				get_viewport().set_input_as_handled()
				return

	# GUI가 열기 버튼에 포커스를 주기 전에 선택지나 모듈의 기존 포커스를 보관한다.
	_mouse_press = not visible and event is InputEventMouseButton and event.pressed
	if _mouse_press:
		_origin = get_viewport().gui_get_focus_owner()
	if (
		event is InputEventKey
		and KEY_B in [event.keycode, event.physical_keycode]
		and (visible or _available())
	):
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			if visible:
				close()
			else:
				_open()
	elif visible and not event is InputEventMouse:
		get_viewport().set_input_as_handled()
		if $Close.has_focus() and event.is_action_pressed(&"ui_accept", false, true):
			close()
