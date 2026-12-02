extends RefCounted

const LIMIT := 128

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
		(
			backlog
			. append(
				{
					"name_key": event["name_key"],
					"text_key": event["글"],
					"substitutions": event.get("substitutions", {}).duplicate(true),
				}
			)
		)
		if backlog.size() > LIMIT:
			backlog.pop_front()
	current = {
		"cursor": cursor.duplicate(),
		"next_cursor": next_cursor.duplicate() if next_cursor != null else null,
		"state": state.duplicate(true),
		"stage": stage.duplicate(true),
		"event": event.duplicate(true),
		"backlog": backlog,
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
