extends Node

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)
signal request_lines(id: String)

const SUCCESS := {"점수": 1, "발견": true}
const TURN_DELAY := 0.4


class TurnProbe:
	var cancellations := 0
	var cleanups := 0
	var timeouts := 0

	func on_frame() -> void:
		pass

	func on_timeout() -> void:
		timeouts += 1


var initial_args: Dictionary
var turn := TurnProbe.new()
var _timer: SceneTreeTimer


func start(args: Dictionary) -> void:
	initial_args = args.duplicate()
	args["층"] = -1
	if args["타이머"]:
		get_tree().process_frame.connect(turn.on_frame)
		_timer = get_tree().create_timer(TURN_DELAY)
		_timer.timeout.connect(turn.on_timeout)
	save_allowed_changed.emit(true)
	if args["즉시"]:
		finished.emit(SUCCESS)
		finished.emit(SUCCESS)


func cancel() -> void:
	turn.cancellations += 1
	if _timer != null:
		get_tree().process_frame.disconnect(turn.on_frame)
		_timer.timeout.disconnect(turn.on_timeout)
	turn.cleanups += 1
	emit_late()


func _exit_tree() -> void:
	if _timer != null:
		emit_late()


func emit_late() -> void:
	finished.emit(SUCCESS)
	save_allowed_changed.emit(true)
