extends Panel

const ModuleCall = preload("res://scenes/dialogue/module_call.gd")


# 독점 창의 입력은 루트 뷰포트에 도달하지 않는다.
class BoardShortcut:
	extends Node

	var handle: Callable

	func _input(event: InputEvent) -> void:
		handle.call(event, get_viewport())


var _layer: Window
var _origin: Control
var _mouse_press := false
var _mode: ProcessMode
var _held: Dictionary[Vector3i, bool] = {}

@onready var _view: Control = get_parent()
@onready var _opener: Button = $"../Dialogue/QuickControls/OpenBoard"


func configure() -> void:
	for host: Node in [$"../Slots", $"../Settings", _view._confirm]:
		var shortcut := BoardShortcut.new()
		shortcut.handle = _route_input
		host.add_child(shortcut)
	_opener.pressed.connect(_open)
	$Close.pressed.connect(close)


func _available() -> bool:
	if not _opener.visible or not _view.is_visible_in_tree() or _view._leaving or _view._restoring:
		return false
	var call: ModuleCall = _view._module_call
	return call == null or call.can_play() or call.line_wait != null


func _open(host: Node = _view) -> void:
	if visible or not _available():
		return
	if not _mouse_press:
		_origin = host.get_viewport().gui_get_focus_owner()
	# 보드 직전에 누른 키와 열기 버튼도 닫힌 뒤의 새 입력과 구분한다.
	for press: Vector3i in _held:
		_held[press] = true
	if _view._module_call != null:
		_view._module_call.forget_presses()
	# 조각을 끝내거나 대기점을 다시 만들지 않고 모듈의 Timer와 무대 Tween까지 멈춘다.
	_mode = _view.process_mode
	process_mode = PROCESS_MODE_ALWAYS
	_view.process_mode = PROCESS_MODE_DISABLED
	if host is Window:
		# 독점 창은 일반 Control보다 위에 그려진다. 기존 창을 숨기지 않고 그 위에 띄운다.
		_layer = Window.new()
		_layer.transient = true
		_layer.exclusive = true
		_layer.borderless = true
		_layer.unresizable = true
		_layer.hide()
		host.add_child(_layer)
		_layer.close_requested.connect(close)
		reparent(_layer, false)
		_layer.popup_centered(Vector2i(_view.size))
	if has_node("Content"):
		$Content.display(_view.board)
	show()
	$Close.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	if _layer != null:
		reparent(_view, false)
		_layer.hide()
		_layer.queue_free()
		_layer = null
	_view.process_mode = _mode
	process_mode = PROCESS_MODE_INHERIT
	if is_instance_valid(_origin) and _origin.is_visible_in_tree():
		_origin.grab_focus()
	_origin = null


func _input(event: InputEvent) -> void:
	_route_input(event, get_viewport())


func _route_input(event: InputEvent, viewport: Viewport) -> void:
	var press := ModuleCall.press_id(event)
	if press != Vector3i.ZERO:
		if event.is_pressed() and not event.is_echo():
			_held[press] = visible
		else:
			var blocked: bool = _held.get(press, false)
			if not event.is_echo():
				_held.erase(press)
			if blocked and not visible:
				viewport.set_input_as_handled()
				return

	# GUI가 열기 버튼에 포커스를 주기 전에 선택지나 모듈의 기존 포커스를 보관한다.
	_mouse_press = not visible and event is InputEventMouseButton and event.pressed
	if _mouse_press:
		_origin = viewport.gui_get_focus_owner()
	if (
		event is InputEventKey
		and KEY_B in [event.keycode, event.physical_keycode]
		and (visible or _available())
	):
		viewport.set_input_as_handled()
		if event.pressed and not event.echo:
			if visible:
				close()
			else:
				_open(_view if viewport == _view.get_viewport() else viewport)
	elif visible and not event is InputEventMouse:
		viewport.set_input_as_handled()
		if event.is_action_pressed(&"ui_cancel") and has_node("Content"):
			$Content.cancel()
		elif event.is_action_pressed(&"ui_focus_next", false, true):
			_move_focus(viewport, 1)
		elif event.is_action_pressed(&"ui_focus_prev", false, true):
			_move_focus(viewport, -1)
		elif event.is_action_pressed(&"ui_accept", false, true):
			var focus := viewport.gui_get_focus_owner()
			if focus is Button and is_ancestor_of(focus) and not focus.disabled:
				focus.pressed.emit()


func _move_focus(viewport: Viewport, step: int) -> void:
	var buttons := find_children("*", "Button", true, false).filter(
		func(button: Button) -> bool: return button.is_visible_in_tree() and not button.disabled
	)
	var index := buttons.find(viewport.gui_get_focus_owner())
	buttons[posmod(index + step, buttons.size())].grab_focus()
