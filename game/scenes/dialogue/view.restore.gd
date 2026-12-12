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
	var error := store.validate_checkpoint_refs(history)
	if not error.is_empty():
		return {"error": error}
	# 확인 창을 연 뒤 바뀐 조사 대본도 다시 읽어 이력과 장착할 씬을 함께 검사한다.
	var checked := ModuleCheckpoint.prepare_load(program, history)
	if checked.has("error") or not history.current.has("module"):
		return checked
	var prepared: Variant = checked.get("prepared")
	if not ModuleCheckpoint.is_prepared(prepared) or prepared.scene.get_parent() != null:
		return {"error": "current · " + ModuleCheckpoint.PREPARE_ERROR}
	return checked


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
