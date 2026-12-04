extends "res://tests/dialogue/fixtures/module_session/stub.gd"

enum PollMode { NONE, PROCESS, PHYSICS }


class AcceptProbe:
	var presses := 0
	var releases := 0


var poll_mode := PollMode.NONE
var accept := AcceptProbe.new()
var pauses := 0
var resumes := 0
var inputs := 0
var releases := 0
var quick_key_events := 0
var _remaining := 0.0


func _input(event: InputEvent) -> void:
	if event.is_action(&"quick_save") or event.is_action(&"quick_load"):
		quick_key_events += 1
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			inputs += 1
		else:
			releases += 1
			finished.emit(SUCCESS)


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


func _process(_delta: float) -> void:
	_poll_accept()


func _physics_process(_delta: float) -> void:
	_poll_accept()


func _poll_accept() -> void:
	if Input.is_action_just_pressed(&"ui_accept"):
		accept.presses += 1
	if Input.is_action_just_released(&"ui_accept"):
		accept.releases += 1
		finished.emit(SUCCESS)


func pause_for_lines() -> void:
	pauses += 1
	set_process_input(false)
	set_process(false)
	set_physics_process(false)
	if _timer != null:
		_remaining = _timer.time_left
		get_tree().process_frame.disconnect(turn.on_frame)
		_timer.timeout.disconnect(turn.on_timeout)
		_timer = null


func resume_after_lines() -> void:
	resumes += 1
	set_process_input(true)
	set_process(poll_mode == PollMode.PROCESS)
	set_physics_process(poll_mode == PollMode.PHYSICS)
	if _remaining > 0.0:
		get_tree().process_frame.connect(turn.on_frame)
		_timer = get_tree().create_timer(_remaining)
		_timer.timeout.connect(turn.on_timeout)
		_remaining = 0.0
