extends "res://tests/dialogue/fixtures/module_session/stub.gd"


class AcceptProbe:
	var presses := 0
	var releases := 0


var input_paused := false
var accept := AcceptProbe.new()
var pauses := 0
var resumes := 0
var inputs := 0
var releases := 0
var quick_key_events := 0
var _remaining := 0.0
var _result_timer: Timer


func handle_play_input(event: InputEvent) -> void:
	assert(not input_paused, "대사 조각을 재생하는 동안 플레이 입력을 받지 않는다.")
	if event.is_action(&"quick_save") or event.is_action(&"quick_load"):
		quick_key_events += 1
	elif event is InputEventKey and event.is_action(&"ui_accept"):
		if event.pressed:
			accept.presses += 1
		else:
			accept.releases += 1
			finished.emit(SUCCESS)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			inputs += 1
		else:
			releases += 1
			finished.emit(SUCCESS)


func schedule_result(delay: float) -> Timer:
	_result_timer = Timer.new()
	_result_timer.one_shot = true
	add_child(_result_timer)
	_result_timer.timeout.connect(finished.emit.bind(SUCCESS))
	_result_timer.start(delay)
	return _result_timer


func cancel() -> void:
	if _result_timer != null:
		_result_timer.stop()
	super.cancel()


func pause_for_lines() -> void:
	pauses += 1
	input_paused = true
	if _result_timer != null:
		_result_timer.paused = true
	if _timer != null:
		_remaining = _timer.time_left
		get_tree().process_frame.disconnect(turn.on_frame)
		_timer.timeout.disconnect(turn.on_timeout)
		_timer = null


func resume_after_lines() -> void:
	resumes += 1
	input_paused = false
	if _result_timer != null:
		_result_timer.paused = false
	if _remaining > 0.0:
		get_tree().process_frame.connect(turn.on_frame)
		_timer = get_tree().create_timer(_remaining)
		_timer.timeout.connect(turn.on_timeout)
		_remaining = 0.0
