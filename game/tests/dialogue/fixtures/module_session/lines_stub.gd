extends "res://tests/dialogue/fixtures/module_session/stub.gd"

var pauses := 0
var resumes := 0
var inputs := 0
var releases := 0
var _remaining := 0.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			inputs += 1
		else:
			releases += 1
			finished.emit(SUCCESS)


func pause_for_lines() -> void:
	pauses += 1
	set_process_input(false)
	if _timer != null:
		_remaining = _timer.time_left
		get_tree().process_frame.disconnect(turn.on_frame)
		_timer.timeout.disconnect(turn.on_timeout)
		_timer = null


func resume_after_lines() -> void:
	resumes += 1
	set_process_input(true)
	if _remaining > 0.0:
		get_tree().process_frame.connect(turn.on_frame)
		_timer = get_tree().create_timer(_remaining)
		_timer.timeout.connect(turn.on_timeout)
		_remaining = 0.0
