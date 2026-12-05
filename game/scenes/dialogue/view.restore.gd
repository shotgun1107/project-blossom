extends RefCounted

const ClueStore = preload("res://dialogue/clues.gd")
const History = preload("res://dialogue/history.gd")
const Runner = preload("res://dialogue/runner.gd")
const SlotStore = preload("res://dialogue/slots.gd")


static func read_slot_start(path: String, directory: String, slot: int) -> Dictionary:
	var data := read_program(path)
	if data.has("error"):
		return data
	var program: Dictionary = data["program"]
	var store := SlotStore.new(directory, program, data["hash"])
	var saved := store.load_slot(slot)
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
	return {
		"program": program,
		"store": store,
		"history": history,
		"clue_store": clue_store,
		"clues": clues
	}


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


static func read_slot(
	slot: int, store: SlotStore, program: Dictionary, clues: Dictionary
) -> Dictionary:
	var result := store.load_slot(slot)
	if result.has("error"):
		return result
	var history: History = result["history"]
	var error := refresh_choice(program, history.current, clues)
	if not error.is_empty():
		return {"error": "%s · %s" % [SlotStore.slot_label(slot), error]}
	return result


static func refresh_choice(program: Dictionary, snapshot: Dictionary, clues: Dictionary) -> String:
	if snapshot["event"]["op"] != "선택":
		return ""
	var step := Runner.step(program, snapshot["cursor"], snapshot["state"], null, clues)
	if not step["ok"]:
		return step["error"]
	snapshot["event"] = step["event"]
	return ""
