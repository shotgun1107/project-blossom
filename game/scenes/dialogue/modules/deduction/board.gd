extends Control

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)
signal slots_changed(before: Array, after: Array)

const Condition = preload("res://dialogue/condition.gd")
const Tokens = preload("res://scenes/common/blossom_theme.gd")
const HYPOTHESIS_PANEL := Rect2(24, 444, 912, 540 - Tokens.MENU_ROW - Tokens.SM - 444)

# 「두 번 울리는 문」 시험판. 두 연쇄 실만 슬롯을 쓰고 대조 실은 관찰을 덧붙인다.
const TIMING := {"첫소리": "즉시", "메아리": "한 박자 뒤"}
const STEP := {"즉시": "내딛기", "한 박자 뒤": "기다림"}
const CHAIN := {"AB": TIMING, "BC": STEP}
const HYPOTHESES := {"내딛기": "바로넘기", "기다림": "기다렸다넘기"}
const THREADS := ["AB", "BC", "DB", "EC"]
const TARGETS := {
	"A": Rect2(40, 158, 156, 110),
	"B": Rect2(252, 158, 156, 110),
	"C": Rect2(464, 158, 156, 110),
	"D": Rect2(252, 318, 156, 104),
	"E": Rect2(464, 318, 156, 104),
	"첫소리": Rect2(678, 363, 111, 46),
	"메아리": Rect2(801, 363, 111, 46),
	"등록": Rect2(734, 451, 178, 47),
}

var page := 0
var piece := ""
var threads: Array[String] = []
var focus_id := "A"
var pending := ""
var link_error := ""
var _pressed := ""
var _open := false


func _ready() -> void:
	grab_focus()


func start(args: Dictionary) -> void:
	if not _valid_args(args):
		push_error("시험문 사건·판 번호 또는 연쇄 정의가 잘못되었습니다.")
		return
	page = int(args["판"])
	piece = "첫소리" if page == 1 else ""
	threads.assign(["AB", "BC"] if page == 1 else [])
	focus_id = "A"
	link_error = ""
	_open = true
	$Display.queue_redraw()


func cancel() -> void:
	var allowed := can_save()
	_open = false
	_pressed = ""
	pending = ""
	link_error = ""
	if allowed:
		save_allowed_changed.emit(false)


# 시험 사건의 변환표는 출발점부터 순서대로 선언한다. 대조 실은 전파 대상이 아니다.
static func propagate(value: String, active: Array, chain: Dictionary) -> Dictionary:
	var values := {"A": value, "B": "", "C": ""}
	for edge: String in chain:
		if edge in active and values[edge[0]] != "":
			values[edge[1]] = chain[edge].get(values[edge[0]], "")
	return values


static func has_cascade(chain: Dictionary) -> bool:
	# 두 결과가 달라져도 A→B와 A→C가 병렬이면 한 단계뿐이다.
	if chain.size() != 2 or not chain.has_all(["AB", "BC"]):
		return false
	var first := propagate("첫소리", chain.keys(), chain)
	var echo := propagate("메아리", chain.keys(), chain)
	for id: String in ["B", "C"]:
		if first[id] == "" or echo[id] == "" or first[id] == echo[id]:
			return false
	return true


func slots() -> Array[String]:
	var values := propagate(piece, threads, CHAIN)
	return [piece, values.B, values.C]


func can_register() -> bool:
	return can_save() and slots()[2] in HYPOTHESES


func can_save() -> bool:
	return _open and pending.is_empty()


func snapshot() -> Variant:
	if not can_save():
		return null
	return {
		"case": 1, "page": page, "piece": piece, "threads": threads.duplicate(), "focus": focus_id
	}


func _valid_args(args: Dictionary) -> bool:
	return (
		args.size() == 2
		and has_cascade(CHAIN)
		and Condition.is_script_integer(args.get("사건"))
		and args["사건"] == 1
		and Condition.is_script_integer(args.get("판"))
		and (args["판"] == 0 or args["판"] == 1)
	)


func restore(args: Dictionary, saved: Dictionary) -> bool:
	# 연결자가 트리에 붙이기 전에 진입 사본과 현재 사본을 각각 검사한다.
	if not _valid_args(args) or saved.size() != 5:
		return false
	if not (
		Condition.is_script_integer(saved.get("case"))
		and saved["case"] == args["사건"]
		and Condition.is_script_integer(saved.get("page"))
		and saved["page"] == args["판"]
		and saved.get("piece") is String
		and (saved.piece in TIMING or (saved.page == 0 and saved.piece == ""))
		and saved.get("focus") is String
		and saved.focus in TARGETS
		and (saved.focus != "E" or saved.page == 1)
		and saved.get("threads") is Array
	):
		return false
	var checked: Array[String] = []
	for id: Variant in saved.threads:
		if (
			not id is String
			or id not in THREADS
			or id in checked
			or (id == "EC" and saved.page == 0)
		):
			return false
		checked.append(id)
	page = int(saved.page)
	piece = saved.piece
	threads = checked
	pending = ""
	link_error = ""
	_pressed = ""
	_open = true
	# 예전 저장에서는 등록할 수 없는 상태에서도 등록에 초점이 남았다.
	focus_id = "A" if saved.focus == "등록" and not can_register() else saved.focus
	$Display.queue_redraw()
	return true


func handle_play_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouse:
		var id := _target(get_global_transform_with_canvas().affine_inverse() * event.position)
		if id != "":
			focus_id = id
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressed = id
			else:
				var clicked := id != "" and id == _pressed
				_pressed = ""
				if clicked:
					_activate()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		_move(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		_move(1)
	elif event.is_action_released(&"ui_accept"):
		_activate()
	elif event.is_action_pressed(&"ui_cancel") and pending != "":
		_select("")
	$Display.queue_redraw()


func _target(point: Vector2) -> String:
	for id: String in TARGETS:
		if _focusable(id) and TARGETS[id].has_point(point):
			return id
	return ""


func _focusable(id: String) -> bool:
	return (id != "E" or page == 1) and (id != "등록" or can_register())


func _move(direction: int) -> void:
	var targets := TARGETS.keys().filter(_focusable)
	focus_id = targets[posmod(targets.find(focus_id) + direction, targets.size())]


func _select(id: String) -> void:
	var allowed := can_save()
	pending = id
	link_error = ""
	if allowed != can_save():
		save_allowed_changed.emit(can_save())


func _activate() -> void:
	var before := slots()
	if focus_id == "등록":
		if can_register():
			_open = false
			save_allowed_changed.emit(false)
			finished.emit({"가설": HYPOTHESES[before[2]]})
		return
	if focus_id in TIMING:
		piece = focus_id
		_select("")
	elif pending == "":
		if focus_id != "C":
			_select(focus_id)
		else:
			link_error = "연결 불가 · C로 들어오는 실은 B에서 시작하세요."
	elif pending == focus_id:
		_select("")
	else:
		var id := pending + focus_id
		if id not in THREADS:
			link_error = "연결 불가 · %s → %s" % [pending, focus_id]
			return
		if id in threads:
			threads.erase(id)
		else:
			threads.append(id)
		_select("")
	if before != slots():
		slots_changed.emit(before, slots())
