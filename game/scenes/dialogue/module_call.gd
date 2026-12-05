extends "res://scenes/dialogue/wait_point.gd"

const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")

var scene: Node
var resume_auto: bool
var answered := false
var result: Dictionary
var backlog: Array
var lines_playing := false
var line_wait: WaitPoint
var entry: Dictionary = {}
var save_allowed := false
var input_ready := false
var input_presses: Dictionary[Vector3i, bool] = {}


func _init(module_scene: Node, auto_advance: bool, entries: Array) -> void:
	super(1)
	scene = module_scene
	resume_auto = auto_advance
	backlog = entries


func accepts_input(event: InputEvent, button_focused: bool) -> bool:
	# 메뉴에서 시작한 누름의 해제·반복은 창이 닫혀도 플레이 입력이 아니다.
	var press := _press_id(event)
	# BaseButton은 확인 키를 처리해도 누름이 unhandled로 올 수 있다.
	if event.is_action(&"ui_accept") and button_focused:
		input_presses.erase(press)
		return false
	if press == Vector3i.ZERO:
		return true
	if event.is_echo():
		return input_presses.has(press)
	if event.is_pressed():
		input_presses[press] = true
		return true
	return input_presses.erase(press)


func _press_id(event: InputEvent) -> Vector3i:
	if event is InputEventKey:
		var key: int = (
			event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		)
		return Vector3i(1, event.device, key)
	if event is InputEventMouseButton:
		return Vector3i(2, event.device, event.button_index)
	if event is InputEventJoypadButton:
		return Vector3i(3, event.device, event.button_index)
	return Vector3i.ZERO
