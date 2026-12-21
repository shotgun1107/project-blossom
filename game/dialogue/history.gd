extends RefCounted

const LIMIT := 128
const EMPTY_BOARD := {"threads": [], "choices": {}}

var current: Dictionary = {}
var previous: Array[Dictionary] = []


func arrive(
	cursor: Dictionary,
	next_cursor: Variant,
	state: Dictionary,
	stage: Dictionary,
	event: Dictionary
) -> void:
	var backlog: Array = current.get("backlog", []).duplicate()
	if event["op"] == "대사":
		append_line(backlog, event)
	var context := checkpoint_context(current)
	current = {
		"cursor": cursor.duplicate(),
		"next_cursor": next_cursor.duplicate() if next_cursor != null else null,
		"state": state.duplicate(true),
		"stage": stage.duplicate(true),
		"event": event.duplicate(true),
		"backlog": backlog,
	}
	current.merge(context)


static func append_line(backlog: Array, line: Dictionary) -> void:
	var entry := {
		"name_key": line["name_key"],
		"text_key": line["글"],
		"substitutions": line.get("substitutions", {}).duplicate(true),
	}
	backlog.append(entry)
	if backlog.size() > LIMIT:
		backlog.pop_front()


static func checkpoint_context(point: Dictionary) -> Dictionary:
	return {
		"board": point.get("board", EMPTY_BOARD).duplicate(true),
		"current_checkpoint": point.get("current_checkpoint"),
		"checkpoint_refs": point.get("checkpoint_refs", {}).duplicate(),
	}


func remember_current() -> void:
	previous.append(current)
	if previous.size() > LIMIT:
		previous.pop_front()


func rewind() -> bool:
	if previous.is_empty():
		return false
	current = previous.pop_back()
	return true
