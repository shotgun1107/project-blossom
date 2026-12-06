extends RefCounted

const ClueStore = preload("res://dialogue/clues.gd")
const History = preload("res://dialogue/history.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
const Runner = preload("res://dialogue/runner.gd")
const SlotStore = preload("res://dialogue/slots.gd")


static func read_start(path: String, directory: String, slot: int) -> Dictionary:
	var data := read_program(path)
	if data.has("error"):
		return data
	var program: Dictionary = data["program"]
	var store := SlotStore.new(directory, program, data["hash"])
	var saved := ModuleCheckpoint.load_slot(store, program, slot)
	if saved.has("error"):
		return saved
	# 타이틀과 같은 사용자 데이터 폴더에서 읽고, 검증을 마치기 전에는 화면을 바꾸지 않는다.
	var clue_path := directory.get_base_dir().path_join("clues.json")
	var clue_store := ClueStore.new(clue_path, program.get("clues", {}))
	var loaded := clue_store.load_clues()
	if loaded.has("error"):
		return loaded
	var history: History = saved["history"]
	var clues: Dictionary = loaded["clues"]
	var error := refresh_choice(program, history.current, clues)
	if not error.is_empty():
		return {"error": "%s · %s" % [SlotStore.slot_label(slot), error]}
	saved.merge({"program": program, "store": store, "clue_store": clue_store, "clues": clues})
	return saved


static func read_program(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "시험 대본을 먼저 변환해 주세요."}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "시험 대본을 읽을 수 없습니다."}
	var hash_context := HashingContext.new()
	if hash_context.start(HashingContext.HASH_SHA256) != OK or hash_context.update(bytes) != OK:
		return {"error": "실행 대본의 해시를 계산할 수 없습니다."}
	return {"program": parser.data, "hash": hash_context.finish().hex_encode()}


static func load_resume(
	store: SlotStore, program: Dictionary, slot: int, clues: Dictionary
) -> Dictionary:
	var saved := ModuleCheckpoint.load_slot(store, program, slot)
	if saved.has("error"):
		return saved
	var error := refresh_choice(program, saved["history"].current, clues)
	return saved if error.is_empty() else {"error": "%s · %s" % [SlotStore.slot_label(slot), error]}


# 다음 대기점을 검증하는 동안 플레이 중인 이력과 참조는 건드리지 않는다.
static func with_next(history: History, point: Dictionary) -> History:
	var next := History.new()
	next.previous = history.previous.duplicate()
	if not history.current.is_empty():
		next.current = history.current
		next.remember_current()
	next.current = point
	return next


static func wait_error(declaration: Dictionary, error: String) -> String:
	if declaration.is_empty():
		return error
	var cursor: Dictionary = declaration["cursor"]
	return (
		"%s:%d 복귀점 %s의 대기점 · %s"
		% [cursor["scene"], int(cursor["index"]) + 1, declaration["event"]["값"], error]
	)


static func capture_checkpoint(
	store: SlotStore, history: History, declaration: Dictionary
) -> String:
	var cursor: Dictionary = declaration["from"]
	var location := "%s:%d 복귀점 · " % [cursor["scene"], int(cursor["index"]) + 1]
	var id: String = declaration["event"]["값"]
	if store == null:
		return location + "복귀점 저장소가 없습니다. (%s)" % id
	var saved := store.save_checkpoint(id, history)
	if saved.has("error"):
		return location + saved["error"]
	history.current["current_checkpoint"] = id
	history.current["checkpoint_refs"][id] = saved["hash"]
	return ""


static func regress(
	cursor: Dictionary,
	state: Dictionary,
	clues: Dictionary,
	program: Dictionary,
	store: SlotStore,
	context: Dictionary
) -> Dictionary:
	var value: Variant = program["scenes"][cursor["scene"]][int(cursor["index"])].get("값")
	var current: Variant = context["current_checkpoint"]
	var refs: Dictionary = context["checkpoint_refs"]
	var history: History
	var points := {}
	var location := "%s:%d 강제회귀" % [cursor["scene"], int(cursor["index"]) + 1]
	if value is Dictionary and value.get("구간") is String and value.get("과거") is bool:
		var id: String = value["구간"]
		if (value["과거"] or current == id) and refs.has(id):
			if store == null:
				return {"error": location + " · 복귀점 저장소가 없습니다. (%s)" % id}
			var loaded := store.load_checkpoint(id, refs[id])
			if loaded.has("error"):
				return {"error": location + " · " + loaded["error"]}
			history = loaded["history"]
			points[id] = history.current
	var step := Runner.step(program, cursor, state, null, clues, current, points)
	if not step["ok"]:
		return {"error": step["error"]}
	var error := _validate_regression_history(program, store, history, refs)
	if error.is_empty():
		error = refresh_choice(program, history.current, clues)
	if not error.is_empty():
		return {"error": "%s (대상 %s): %s" % [location, step["current_checkpoint"], error]}
	history.current["current_checkpoint"] = step["current_checkpoint"]
	history.current["checkpoint_refs"] = refs.duplicate()
	return {"history": history}


static func _validate_regression_history(
	program: Dictionary, store: SlotStore, history: History, refs: Dictionary
) -> String:
	# 대상 사본을 읽을 때 검증하지 않은 방문 참조도 합치기 전에 검사한다.
	var verified: Dictionary = history.current["checkpoint_refs"]
	for id: String in refs:
		if verified.get(id) == refs[id]:
			continue
		var loaded := store.load_checkpoint(id, refs[id])
		if loaded.has("error"):
			return loaded["error"]
	return ModuleCheckpoint.validate_history(program, history.previous)


static func refresh_choice(program: Dictionary, snapshot: Dictionary, clues: Dictionary) -> String:
	if snapshot["event"]["op"] != "선택":
		return ""
	var step := Runner.step(program, snapshot["cursor"], snapshot["state"], null, clues)
	if not step["ok"]:
		return step["error"]
	snapshot["event"] = step["event"]
	return ""
