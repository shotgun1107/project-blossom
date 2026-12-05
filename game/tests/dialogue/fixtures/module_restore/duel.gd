extends Node

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)
signal request_lines(id: String)

const WIN := {"호감": 1, "승패": "승리"}
const LOSE := {"호감": 0, "승패": "패배"}

static var detached_expirations := 0

var progress := {"turn": 1, "phase": "entry"}
var starts := 0
var restores := 0
var cancellations := 0
var resumed_lines := 0
var play_events := 0
var snapshot_calls := 0


func start(_args: Dictionary) -> void:
	starts += 1


func set_phase(phase: String, turn: int) -> void:
	progress["phase"] = phase
	progress["turn"] = turn
	save_allowed_changed.emit(can_save())


func handle_play_input(event: InputEvent) -> void:
	if event.is_action(&"ui_accept"):
		play_events += 1
		if not event.is_pressed():
			finished.emit(WIN)


func can_save() -> bool:
	return progress["phase"] == "between"


func snapshot() -> Dictionary:
	snapshot_calls += 1
	return progress


func restore(args: Dictionary, point: Dictionary) -> bool:
	var turn: Variant = point.get("turn")
	var discard := is_same(point.get("discard"), true)
	var expire := is_same(point.get("expire_detached"), true)
	if (
		not is_same(args.get("층"), 2)
		or point.size() != 2 + int(point.has("rng")) + int(discard) + int(expire)
		or (not turn is int and not turn is float)
		or turn != int(turn)
		or turn < 1
		or point.get("phase") not in ["entry", "between", "timing"]
	):
		return false
	progress = {"turn": int(turn), "phase": point["phase"]}
	if point.has("rng"):
		var rng: Variant = point["rng"]
		if (not rng is int and not rng is float) or rng != int(rng):
			return false
		progress["rng"] = int(rng)
	restores += 1
	if discard:
		queue_free()
	elif expire:
		_expire_detached.call_deferred()
	return true


func _expire_detached() -> void:
	if not is_inside_tree():
		detached_expirations += 1
		queue_free()


func cancel() -> void:
	cancellations += 1
	finished.emit(WIN)
	save_allowed_changed.emit(true)


func pause_for_lines() -> void:
	pass


func resume_after_lines() -> void:
	resumed_lines += 1
