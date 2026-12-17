extends "res://dialogue/global_ids.gd"

const Board = preload("res://dialogue/board.gd")

var board: Board


func _init(slots: String, program: Dictionary) -> void:
	var path := "" if slots.is_empty() else slots.get_base_dir().path_join("cards.json")
	super(path, program.get("cards", {}), "cards", "추리 카드")


# 새 게임과 타이틀에서의 불러오기는 편집 없이 현재 획득 집합으로 시작한다.
func start() -> String:
	var loaded := load_ids()
	if loaded.has("error"):
		return loaded.error
	board = Board.new(_definitions)
	for id: String in loaded.cards:
		board.acquire(id)
	return ""


func acquire(id: String) -> Dictionary:
	if not _definitions.has(id):
		return {"error": _error("등록되지 않은 카드입니다. " + id)}
	var current := _acquired()
	var next := current.duplicate()
	next[id] = true
	var error := save_ids(current, next)
	return board.acquire(id) if error.is_empty() else {"error": error}


func _acquired() -> Dictionary:
	var ids := {}
	for id: String in board.acquired():
		ids[id] = true
	return ids


# 파일이 바뀌었으면 기존 진행을 보존한다. 모든 사본은 별도 모델에서 검사한다.
func validation_board() -> Dictionary:
	if board == null:
		var error := start()
		if not error.is_empty():
			return {"error": error}
	elif not _path.is_empty():
		var loaded := load_ids()
		if loaded.has("error"):
			return loaded
		if loaded.cards != _acquired():
			return {"error": _error("파일의 ID 목록이 바뀌었습니다.")}
	var draft := Board.new(_definitions)
	for id: String in board.acquired():
		draft.acquire(id)
	return {"board": draft}


static func validate(draft: Dictionary, point: Dictionary) -> String:
	if draft.has("error"):
		return draft.error
	if not point.get("board") is Dictionary:
		return "보드 사본이 없거나 형식이 잘못되었습니다."
	var failure: Dictionary = draft.board.restore(point.board)
	if not failure.is_empty():
		return "보드 · " + failure.error
	return ""
