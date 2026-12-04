extends Node

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)
signal cancelled

const SUCCESS := {"점수": 1, "발견": true}

var initial_args: Dictionary
var cancellations := 0


func start(args: Dictionary) -> void:
	initial_args = args.duplicate()
	args["층"] = -1
	save_allowed_changed.emit(true)
	if args["즉시"]:
		finished.emit(SUCCESS)
		finished.emit(SUCCESS)


func cancel() -> void:
	cancellations += 1
	cancelled.emit()
	emit_late()


func emit_late() -> void:
	finished.emit(SUCCESS)
	save_allowed_changed.emit(true)
