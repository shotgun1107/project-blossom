extends RefCounted

const History = preload("res://dialogue/history.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
const ModuleCall = preload("res://scenes/dialogue/module_call.gd")
const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")


static func read_slot(
	slot: int, store: SlotStore, program: Dictionary, clues: Dictionary
) -> Dictionary:
	var result := ModuleCheckpoint.load_slot(store, program, slot)
	if result.has("error"):
		return result
	var history: History = result["history"]
	var error := SlotRestore.refresh_choice(program, history.current, clues)
	if not error.is_empty():
		return {"error": "%s · %s" % [SlotStore.slot_label(slot), error]}
	return result


static func commit_load(
	history: History, program: Dictionary, slot: int, report: Callable, apply: Callable
) -> void:
	var result := {"history": history}
	if history.current.has("module"):
		# 사전 검사 씬을 쓰지 않고 질문을 열 때 읽은 사본으로 승인 시점에 복원한다.
		var checked := ModuleCheckpoint.prepare(program, history.current, "current")
		var prepared: Variant = checked.get("prepared")
		if not ModuleCheckpoint.is_prepared(prepared) or prepared.scene.get_parent() != null:
			var error: String = checked.get("error", ModuleCheckpoint.PREPARE_ERROR)
			report.call("%s · current · %s" % [SlotStore.slot_label(slot), error])
			return
		result["prepared"] = prepared
	apply.call(result)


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
