extends RefCounted

const History = preload("res://dialogue/history.gd")
const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const ProgramSource = preload("res://scenes/dialogue/program_source.gd")
const Runner = preload("res://dialogue/runner.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const PREPARE_ERROR := "플레이 모듈 복원 씬을 준비할 수 없습니다."


# 검증을 통과한 씬만 진행 중인 트리에 붙인다. 사용하지 않은 씬은 여기서 정리한다.
class Prepared:
	var scene: Node

	func take_scene() -> Node:
		var instance := scene
		scene = null
		return instance

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and is_instance_valid(scene):
			scene.free()


static func instantiate(module: Dictionary, id: String) -> Dictionary:
	var path: String = module["씬"]
	var packed := load(path) as PackedScene if ResourceLoader.exists(path, "PackedScene") else null
	if packed == null or not packed.can_instantiate():
		return {"error": "플레이 모듈 %s의 씬을 열 수 없습니다: %s" % [id, path]}
	var scene := packed.instantiate()
	if not (
		scene.has_method(&"start") and scene.has_method(&"cancel") and scene.has_signal(&"finished")
	):
		scene.free()
		return {"error": "플레이 모듈 %s에 start, cancel 또는 finished가 없습니다." % id}
	if (
		module.has("저장판")
		and not (
			scene.has_signal(&"save_allowed_changed")
			and scene.has_method(&"can_save")
			and scene.has_method(&"snapshot")
			and scene.has_method(&"restore")
		)
	):
		scene.free()
		return {"error": "플레이 모듈 %s의 저장·복원 계약이 구현되지 않았습니다." % id}
	return {"scene": scene}


static func can_save(scene: Node) -> bool:
	return is_same(scene.call(&"can_save"), true)


static func capture(scene: Node) -> Variant:
	var value: Variant = scene.call(&"snapshot")
	return value.duplicate(true) if value is Dictionary and _is_json(value, 0) else null


static func entry_point(
	step: Dictionary,
	stage: Dictionary,
	backlog: Array,
	version: int,
	entry: Dictionary,
	scene_autosave_pending: bool
) -> Dictionary:
	var cursor: Dictionary = step["cursor"]
	var event: Dictionary = step["event"]
	return {
		"cursor": cursor,
		"next_cursor": cursor.duplicate(),
		"state": step["state"],
		"stage": stage,
		"event": event,
		"backlog": backlog,
		"module":
		{
			"id": event["값"]["모듈"],
			"version": version,
			"entry": entry,
			"scene_autosave_pending": scene_autosave_pending,
		},
	}


static func entry_only(point: Dictionary) -> Dictionary:
	var entry := point.duplicate(true)
	var saved: Dictionary = entry["module"]
	if saved.has("current"):
		entry["backlog"] = saved["entry_backlog"]
		entry["backlog_marks"] = saved.get("entry_backlog_marks", [])
		saved.erase("current")
		saved.erase("entry_backlog")
		saved.erase("entry_backlog_marks")
	return entry


static func save_active(
	store: SlotStore,
	slot: int,
	history: History,
	entry: Dictionary,
	scene: Node,
	backlog: Array,
	marks: Array
) -> String:
	var current: Variant = capture(scene)
	if current == null:
		return "플레이 모듈의 현재 사본은 JSON 객체여야 합니다."
	var saved := History.new()
	saved.previous = history.previous.duplicate()
	saved.current = history.current
	set_active_point(saved, entry, current, backlog, marks)
	return store.save_slot(slot, saved)


# 저장용 이력에만 현재 사본을 넣는다. 되감기용 진입 사본과 백로그는 그대로 둔다.
static func set_active_point(
	saved: History, entry: Dictionary, snapshot: Dictionary, backlog: Array, marks: Array
) -> void:
	if not saved.current.is_empty():
		saved.remember_current()
	saved.current = entry.duplicate(true)
	saved.current["module"]["current"] = snapshot
	saved.current["module"]["entry_backlog"] = saved.current["backlog"]
	saved.current["module"]["entry_backlog_marks"] = saved.current.get("backlog_marks", [])
	saved.current["backlog"] = backlog
	saved.current["backlog_marks"] = marks


static func is_prepared(value: Variant) -> bool:
	return (
		value is Prepared
		and is_instance_valid(value.scene)
		and not value.scene.is_queued_for_deletion()
	)


static func load_slot(
	store: SlotStore, program: Dictionary, slot: int, source: ProgramSource = ProgramSource.new()
) -> Dictionary:
	var result := store.load_slot(slot)
	if result.has("error"):
		return result
	var label := SlotStore.slot_label(slot) + " · "
	var history: History = result.get("history")
	if history == null or history.current.is_empty():
		return {"error": label + "슬롯의 대기점을 복원할 수 없습니다."}
	var checked := prepare_load(program, history, source)
	if checked.has("error"):
		return {"error": label + checked["error"]}
	if not checked.has("prepared"):
		return {"error": label + "슬롯의 모듈 검증을 끝내지 못했습니다."}
	if history.current["event"]["op"] == "플레이" and not is_prepared(checked["prepared"]):
		return {"error": label + "current · " + PREPARE_ERROR}
	result.merge(checked)
	return result


static func validate_history(
	program: Dictionary, previous: Array[Dictionary], source: ProgramSource = ProgramSource.new()
) -> String:
	for index in range(previous.size()):
		var point := previous[index]
		if point["event"]["op"] == "플레이":
			var result := prepare(program, point, "entry", source)
			if not is_prepared(result.get("prepared")):
				return "history[%d] · %s" % [index, result.get("error", PREPARE_ERROR)]
	return ""


static func prepare_load(
	program: Dictionary, history: History, source: ProgramSource = ProgramSource.new()
) -> Dictionary:
	var error := validate_history(program, history.previous, source)
	if not error.is_empty():
		return {"error": error}
	if history.current["event"]["op"] != "플레이":
		return {"prepared": null}
	var entry := prepare(program, history.current, "entry", source)
	if not is_prepared(entry.get("prepared")):
		return {"error": "current · " + entry.get("error", PREPARE_ERROR)}
	var current := prepare(program, history.current, "current", source)
	if current.has("error"):
		return {"error": "current · " + current["error"]}
	return current


static func prepare(
	program: Dictionary, point: Dictionary, key: String, source: ProgramSource = null
) -> Dictionary:
	var saved: Dictionary = point["module"]
	var id: String = saved["id"]
	var step := Runner.step(program, point["cursor"], point["state"])
	if not step["ok"]:
		return {"error": step["error"]}
	var created := instantiate(program["modules"][id], id)
	if created.has("error"):
		return created
	var prepared := Prepared.new()
	prepared.scene = created["scene"]
	if prepared.scene is Investigation:
		prepared.scene.restore_source = source
	var args: Dictionary = step["event"]["값"]["인자"]
	if not is_same(prepared.scene.call(&"restore", args, saved[key].duplicate(true)), true):
		var label := "진입" if key == "entry" else "현재"
		return {"error": "플레이 모듈 %s의 %s 사본을 복원할 수 없습니다." % [id, label]}
	if not is_prepared(prepared):
		return {"error": PREPARE_ERROR}
	if key == "current" and not can_save(prepared.scene):
		return {"error": "플레이 모듈 %s의 현재 사본은 저장 가능한 단계가 아닙니다." % id}
	return {"prepared": prepared}


static func _is_json(value: Variant, depth: int) -> bool:
	if depth >= 512:
		return false
	match typeof(value):
		TYPE_DICTIONARY:
			for key: Variant in value:
				if not key is String or not _is_json(value[key], depth + 1):
					return false
		TYPE_ARRAY:
			for element: Variant in value:
				if not _is_json(element, depth + 1):
					return false
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return true
		_:
			return false
	return true
