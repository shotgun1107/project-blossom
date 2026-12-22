extends "res://scenes/dialogue/wait_point.gd"

# start 안에서도 조각이나 결과가 올 수 있다. 입력은 진입 사본을 만든 뒤에만 연다.
enum Phase { STARTING, PLAYING, LINES, ANSWERED }

const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")

var scene: Node
var resume_auto: bool
var result: Dictionary
var backlog: Array
var backlog_marks: Array
var line_wait: WaitPoint
var entry: Dictionary = {}
var save_allowed := false
var input_presses: Dictionary[Vector3i, bool] = {}
var lines_playing: bool:
	get:
		return _phase == Phase.LINES
var answered: bool:
	get:
		return _phase == Phase.ANSWERED

var _view: Control
var _phase := Phase.STARTING


func _init(view: Control, module_scene: Node, auto_advance: bool, entries: Array) -> void:
	super(1)
	_view = view
	scene = module_scene
	resume_auto = auto_advance
	backlog = entries


# 이탈 통지는 트리에서 빠지는 중에도 받아야 한다. 입력과 진행 신호는 트리까지 확인한다.
func is_current() -> bool:
	return is_instance_valid(_view) and _view._module_call == self


func is_live() -> bool:
	if invalidated or done or not is_current():
		return false
	if not is_instance_valid(scene) or not scene.is_inside_tree():
		return false
	var node := scene
	while node != null:
		if node.is_queued_for_deletion():
			return false
		node = node.get_parent()
	return true


func forget_presses() -> void:
	input_presses.clear()


func open_input() -> void:
	if _phase == Phase.STARTING:
		_phase = Phase.PLAYING


func can_play() -> bool:
	return _phase == Phase.PLAYING and is_live()


func begin_lines(id: String, allowed: Array, lines: Array) -> String:
	if id not in allowed:
		return "이 플레이 모듈에 등록되지 않은 대사 조각입니다: %s" % id
	if lines_playing or answered:
		return "대사 조각 재생 또는 결과 반환 중에는 새 조각을 요청할 수 없습니다."
	if not (scene.has_method(&"pause_for_lines") and scene.has_method(&"resume_after_lines")):
		return "대사 조각을 요청하려면 pause_for_lines와 resume_after_lines가 필요합니다."
	if lines.is_empty():
		return "대사 조각에 표시할 줄이 없습니다: %s" % id
	_phase = Phase.LINES
	forget_presses()
	scene.call(&"pause_for_lines")
	return ""


func resume_lines() -> void:
	if not is_live() or not lines_playing or line_wait != null:
		return
	# 재개 중의 동기 반환이나 다음 조각 요청을 허용한다.
	_phase = Phase.PLAYING
	scene.call(&"resume_after_lines")


func claim_result() -> bool:
	if not is_live() or lines_playing or answered:
		return false
	_phase = Phase.ANSWERED
	forget_presses()
	return true


func invalidate() -> bool:
	if invalidated or done:
		return false
	# 조각 취소와 씬 cancel()에서 동기 신호가 와도 다시 들어오지 못하게 한다.
	invalidated = true
	forget_presses()
	if line_wait != null:
		line_wait.invalidated = true
	return true


func forward_input(event: InputEvent, button_focused: bool) -> void:
	if not can_play() or not scene.has_method(&"handle_play_input"):
		return
	if _accepts_input(event, button_focused):
		scene.call(&"handle_play_input", event)


func _accepts_input(event: InputEvent, button_focused: bool) -> bool:
	# 메뉴에서 시작한 누름의 해제·반복은 창이 닫혀도 플레이 입력이 아니다.
	var press := press_id(event)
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


static func press_id(event: InputEvent) -> Vector3i:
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
