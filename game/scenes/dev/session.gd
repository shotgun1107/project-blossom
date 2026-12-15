extends RefCounted

const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const ClueStore = preload("res://dialogue/clues.gd")
const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")
const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")


# 이미 방문한 복귀점은 기존 해시로 읽되, 편집 뒤 만든 사본은 메모리에서만 찾는다.
class PreviewSlots:
	extends "res://dialogue/slots.gd"

	var _copies: Dictionary[String, String] = {}

	func _write_file(path: String, contents: String) -> String:
		_copies[path] = contents
		return ""

	func _checkpoint_text(path: String, digest: String) -> Dictionary:
		if _copies.has(path):
			return {"text": _copies[path]}
		return super._checkpoint_text(path, digest)


static func isolate(view: Control) -> void:
	if view._slot_store is PreviewSlots:
		return
	var program: Dictionary = view._program
	var directory: String = view.slots_path if view._slots_available() else "user://dev-jump"
	var digest: String = (
		view._slot_store._script_hash
		if view._slot_store != null
		else JSON.stringify(program).sha256_text()
	)
	view._slot_store = PreviewSlots.new(directory, program, digest)
	view.slots_path = ""
	view.autosave_enabled = false
	view._clue_store = ClueStore.new("", program.get("clues", {}))
	view._read_history = Playback.new("")
	view.get_node("Dialogue").configure_playback(view.playback_settings, view._read_history)
	view.get_node("Title").text = "개발 · 저장 안 함"
	view._update_history_controls()


static func apply(
	view: Control, point: Dictionary, scene: String, state: Dictionary, clues: Dictionary
) -> String:
	if scene.is_empty() and not point.has("module"):
		var edited := point.duplicate(true)
		edited["state"] = state
		var error := SlotRestore.refresh_choice(view._program, edited, clues)
		if not error.is_empty():
			return error
		isolate(view)
		view._clues = clues
		view._history.current = edited
		view._restore_current()
		return ""

	isolate(view)
	var wait: WaitPoint = view._wait
	view._stop_progress()
	if wait != null:
		wait.invalidated = true
		view.get_node("Dialogue").cancel_line()
		if wait.is_options:
			for part: Node in view.parts:
				part.cancel_options()
		wait.complete()
	view._leaving = false
	view._clues = clues
	view.get_node("Dialogue").stop_playback()
	view.get_node("SaveMessage").text = ""
	var cursor: Dictionary
	if scene.is_empty():
		cursor = point["cursor"]
	else:
		view._history = History.new()
		view.get_node("Stage").start_game(
			view._program["characters"], view._program.get("stage_defaults", {})
		)
		cursor = {"scene": scene, "index": 0}
	view._start_at(cursor, state)
	return ""
