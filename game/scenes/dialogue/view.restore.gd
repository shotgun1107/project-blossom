extends RefCounted

const History = preload("res://dialogue/history.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
const ModuleCall = preload("res://scenes/dialogue/module_call.gd")


static func commit_load(
	history: History,
	program: Dictionary,
	store: SlotStore,
	slot: int,
	report: Callable,
	apply: Callable
) -> void:
	var checked := _prepare_approved_load(history, program, store)
	if checked.has("error"):
		report.call("%s · %s" % [SlotStore.slot_label(slot), checked["error"]])
		return
	checked["history"] = history
	apply.call(checked)


static func _prepare_approved_load(
	history: History, program: Dictionary, store: SlotStore
) -> Dictionary:
	# 편의 슬롯은 다시 읽지 않는다. 이미 읽은 사본이 의존하는 파일과 씬만 재검사한다.
	var error := _validate_checkpoint_refs(history, store)
	if error.is_empty():
		error = ModuleCheckpoint.validate_history(program, history.previous)
	if not error.is_empty():
		return {"error": error}
	if not history.current.has("module"):
		return {}

	var entry := ModuleCheckpoint.prepare(program, history.current, "entry")
	if not ModuleCheckpoint.is_prepared(entry.get("prepared")):
		return {"error": "current · " + entry.get("error", ModuleCheckpoint.PREPARE_ERROR)}
	# 실제 장착 씬은 모든 진입 사본의 검증 뒤에 새로 복원한다.
	var checked := ModuleCheckpoint.prepare(program, history.current, "current")
	var prepared: Variant = checked.get("prepared")
	if not ModuleCheckpoint.is_prepared(prepared) or prepared.scene.get_parent() != null:
		return {"error": "current · " + checked.get("error", ModuleCheckpoint.PREPARE_ERROR)}
	return checked


static func _validate_checkpoint_refs(history: History, store: SlotStore) -> String:
	var verified := {}
	var error := _validate_point_refs(history.current, store, verified)
	if not error.is_empty():
		return "current · " + error
	for index in range(history.previous.size()):
		error = _validate_point_refs(history.previous[index], store, verified)
		if not error.is_empty():
			return "history[%d] · %s" % [index, error]
	return ""


static func _validate_point_refs(
	point: Dictionary, store: SlotStore, verified: Dictionary
) -> String:
	var refs: Dictionary = point["checkpoint_refs"]
	for id: String in refs:
		var digest: String = refs[id]
		if verified.get(digest) == id:
			continue
		var loaded := store.load_checkpoint(id, digest)
		if loaded.has("error"):
			return loaded["error"]
		verified[digest] = id
	return ""


static func freeze_save(history: History, call: ModuleCall) -> Dictionary:
	# 승인 전까지 살아 있는 이력·모듈·백로그를 참조하지 않는 저장 사본을 만든다.
	var frozen := History.new()
	frozen.previous = history.previous.duplicate(true)
	frozen.current = history.current.duplicate(true)
	if call != null:
		var snapshot: Variant = ModuleCheckpoint.capture(call.scene)
		if snapshot == null:
			return {"error": "플레이 모듈의 현재 사본은 JSON 객체여야 합니다."}
		if not frozen.current.is_empty():
			frozen.remember_current()
		frozen.current = call.entry.duplicate(true)
		frozen.current["module"]["current"] = snapshot
		frozen.current["module"]["entry_backlog"] = frozen.current["backlog"]
		frozen.current["backlog"] = call.backlog.duplicate(true)
	return {"history": frozen}


static func write_frozen(store: SlotStore, slot: int, frozen: History, report: Callable) -> void:
	report_save(slot, store.save_slot(slot, frozen), report)


static func report_save(slot: int, error: String, report: Callable) -> void:
	var success := "빠른 저장을 마쳤습니다." if slot == SlotStore.QUICK else "슬롯 %d에 저장했습니다." % slot
	report.call(success if error.is_empty() else error)
