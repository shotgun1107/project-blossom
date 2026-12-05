extends RefCounted

const History = preload("res://dialogue/history.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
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
