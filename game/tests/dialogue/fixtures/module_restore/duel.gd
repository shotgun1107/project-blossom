extends Node

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)
signal request_lines(id: String)

const WIN := {"호감": 1, "승패": "승리"}
const LOSE := {"호감": 0, "승패": "패배"}

static var reject_current_restore := false
static var reject_entry_restore := false

var progress := {"turn": 1, "phase": "entry"}
var starts := 0
var restores := 0
var cancellations := 0
var resumed_lines := 0
var play_events := 0
var snapshot_calls := 0
var remaining_on_attach := -1
var restore_line_requests := 0
var paused_lines := 0
var _deadline := -1


func _ready() -> void:
	if _deadline >= 0:
		remaining_on_attach = maxi(0, _deadline - Time.get_ticks_msec())


func _physics_process(_delta: float) -> void:
	if _deadline >= 0 and Time.get_ticks_msec() >= _deadline:
		_deadline = -1
		set_phase("timing", int(progress["turn"]) + 1)


func start(_args: Dictionary) -> void:
	starts += 1


func set_phase(phase: String, turn: int) -> void:
	_deadline = -1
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
	var remaining: Variant = point.get("remaining_ms", -1)
	var pending_line := is_same(point.get("pending_line"), true)
	var optional := int(point.has("rng")) + int(discard) + int(remaining != -1) + int(pending_line)
	if (
		(reject_current_restore and point.get("phase") != "entry")
		or (reject_entry_restore and point.get("phase") == "entry")
		or not is_same(args.get("층"), 2)
		or point.size() != 2 + optional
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
	if remaining != -1:
		_deadline = Time.get_ticks_msec() + int(remaining)
	if pending_line:
		_request_after_restore.call_deferred()
	return true


func _request_after_restore() -> void:
	restore_line_requests += 1
	request_lines.emit("새안내")


func cancel() -> void:
	cancellations += 1
	finished.emit(WIN)
	save_allowed_changed.emit(true)


func pause_for_lines() -> void:
	paused_lines += 1


func resume_after_lines() -> void:
	resumed_lines += 1
