extends "res://scenes/dialogue/modules/duel/duel.gd"

# 상대 2의 시연도 상대 1의 덱·수치·순서를 쓴다. 첫 강공의 봉쇄 여부만 다르다.
const BASE_ARGS := {"상대": 1, "덱": 1, "간파": false}

var _seen := false
@onready var _accept := preload("res://scenes/dialogue/modules/module_command.gd").new()


func _ready() -> void:
	theme = _accept.kit
	super()
	add_child(_accept)
	_accept.place("확인", Rect2(668, 290, 228, 70))


func _valid(args: Dictionary) -> bool:
	return (
		args.size() == 3
		and Rules.Condition.is_script_integer(args.get("상대"))
		and args["상대"] == 2
		and Rules.Condition.is_script_integer(args.get("덱"))
		and args["덱"] == 1
		and args.get("간파") is bool
	)


func _blocked(seen: bool, turn: int) -> bool:
	return not seen and Rules.PATTERN[turn] == "강공"


func start(args: Dictionary) -> void:
	if not _valid(args):
		push_error("시연 결전의 인자가 잘못되었습니다.")
		return
	_seen = args["간파"]
	super.start(BASE_ARGS)


func snapshot() -> Dictionary:
	var point := super.snapshot()
	if not point.is_empty():
		point["인자"] = {"상대": 2, "덱": 1, "간파": _seen}
	return point


func restore(args: Dictionary, point: Dictionary) -> bool:
	var records: Variant = point.get("기록")
	if not _valid(args) or not point.get("인자") is Dictionary or not _valid(point["인자"]):
		return false
	if (
		point["인자"]["간파"] != args["간파"]
		or not records is Array
		or records.size() >= Rules.PATTERN.size()
	):
		return false
	# 다음 합 예고는 아직 보지 않았다. 정산했다고 적힌 합만 봉쇄를 검사한다.
	for index in records.size():
		if _blocked(args["간파"], index):
			return false
	if not super.restore(BASE_ARGS, point.merged({"인자": BASE_ARGS}, true)):
		return false
	_seen = args["간파"]
	return true


func _activate(target: int) -> void:
	if _phase == Phase.PICK and _blocked(_seen, _rules.history.size()):
		if target in [Target.ENTER, Target.CONFIRM]:
			cancel()
			finished.emit({"판정": "막힘"})
		return
	super._activate(target)


func _match_context() -> String:
	if not _seen:
		return "선공 · 첫 울림에 공격합니다"
	if _rules.history.size() == 1 and _phase in [Phase.PICK, Phase.PARRY]:
		return "반격 · 두 번째 울림에 강공을 받아칩니다"
	return "반격 · 두 번째 울림을 기다립니다"


func _draw() -> void:
	_accept.visible = _phase == Phase.PICK and _blocked(_seen, _rules.history.size())
	if not _accept.visible:
		super._draw()
		return
	var kit := _accept.kit
	draw_rect(Rect2(Vector2.ZERO, size), kit.BACKGROUND)
	_text(64, 152, 832, "결전   ·   강공", 25, kit.TEXT)
	_text(64, 195, 832, _match_context(), kit.COMMAND, kit.MUTED)
	_text(64, 328, 574, "강공에 막혀", kit.SPEECH, kit.TEXT)
	_text(64, 365, 574, "다음 합을 이어갈 수 없습니다.", kit.SPEECH, kit.TEXT)
	_text(668, 388, 228, "Enter", kit.LABEL, kit.MUTED)
