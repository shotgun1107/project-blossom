extends "res://dialogue/global_ids.gd"

const Board = preload("res://dialogue/board.gd")
# 대본에서 뺀 카드. 기록에 남아 있어도 읽을 때 건너뛰고 다음 획득을 저장할 때 지운다.
const RETIRED := ["감정가표", "감정서", "숟가락"]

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


func _validate_ids(fields: Dictionary) -> Dictionary:
	if fields["cards"] is Array:
		fields["cards"] = fields["cards"].filter(
			func(id: Variant) -> bool: return _definitions.has(id) or id not in RETIRED
		)
	return super(fields)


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


# 진행 중인 모듈 슬롯에서만 현재 편집과 되감기용 진입 편집을 함께 둔다.
func module_save_point(entry: Dictionary) -> Dictionary:
	var point := entry.duplicate()
	point["module"] = entry.module.duplicate()
	point.module["entry_board"] = entry.board
	point["board"] = board.snapshot()
	return point


static func validate(draft: Dictionary, point: Dictionary) -> String:
	if draft.has("error"):
		return draft.error
	var module: Dictionary = point.get("module", {})
	if module.has("current"):
		var error := _validate_edits(draft.board, module.get("entry_board"))
		if not error.is_empty():
			return "모듈 진입 · " + error
	elif module.has("entry_board"):
		return "모듈 이력에 추가 진입 보드가 있습니다."
	return _validate_edits(draft.board, point.get("board"))


static func _validate_edits(model: Board, edits: Variant) -> String:
	if not edits is Dictionary:
		return "보드 사본이 없거나 형식이 잘못되었습니다."
	var failure := model.restore(edits)
	if not failure.is_empty():
		return "보드 · " + failure.error
	# 이력과 모듈 진입 사본도 이후 저장할 때 해제된 참조를 다시 쓰지 않는다.
	var normalized := model.snapshot()
	if normalized.choices.size() != edits.choices.size():
		edits.choices = normalized.choices
	if edits.has("positions"):
		edits.erase("positions")
		if normalized.has("positions"):
			edits.positions = normalized.positions
	return ""
