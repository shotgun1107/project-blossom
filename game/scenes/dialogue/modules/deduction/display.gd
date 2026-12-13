extends Control

const Board = preload("res://scenes/dialogue/modules/deduction/board.gd")
const INK := Color("101921")
const PANEL := Color("17232f")
const EDGE := Color("3a5060")
const PAPER := Color("f4ecdb")
const MUTED := Color("afbec6")
const GOLD := Color("ffd088")
const JADE := Color("82dfc6")
const TITLES := {"A": "두 번의 울림", "B": "빗장이 풀릴 때", "C": "문턱을 넘는 법", "D": "문틈의 종이", "E": "반동의 기억"}
const NOTES := {
	"A": ["문을 한 번 두드렸는데", "소리는 두 번 돌아왔다."],
	"B": ["문에 귀를 대니 울림에 맞춰", "빗장이 미끄러지는 소리가 났다."],
	"C": ["빗장이 풀리는 순간을 짚어", "발을 내디딜 때를 정하자."],
	"D": ["첫소리가 그친 뒤에도", "종이는 문틈에 끼어 있었다."],
	"E": ["문에 밀려난 뒤 메아리가 울렸다.", "그제야 종이가 떨어졌다."],
}

var _pulse: Tween
var _light := {}

@onready var board := get_parent() as Board


func _ready() -> void:
	board.slots_changed.connect(_highlight)


func _highlight(before: Array, after: Array) -> void:
	if _pulse != null:
		_pulse.kill()
	_light.clear()
	_pulse = create_tween().set_parallel()
	for i in 3:
		if before[i] != after[i]:
			_pulse.tween_method(_flash.bind("ABC"[i]), 1.0, 0.0, 0.32).set_delay(i * 0.09)


func _flash(value: float, id: String) -> void:
	_light[id] = value
	queue_redraw()


func _text(at: Vector2, text: String, height := 16, color := PAPER) -> void:
	draw_string(get_theme_default_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color)


func _box(rect: Rect2, fill: Color, stroke := EDGE, thickness := 1) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(8)
	style.set_border_width_all(thickness)
	style.border_color = stroke
	draw_style_box(style, rect)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), INK)
	_text(Vector2(26, 85), "추리 권능", 17, JADE)
	_text(Vector2(121, 86), "두 번 울리는 문", 23)
	_text(Vector2(310, 84), "초행" if board.page == 0 else "복기", 15, GOLD)
	_box(Rect2(24, 108, 612, 330), PANEL)
	_text(Vector2(42, 139), _hint(), 16, GOLD)
	var slots := board.slots()
	for id: String in TITLES:
		_card(id, slots)
	for edge: String in Board.THREADS:
		if edge != "EC" or board.page == 1:
			_thread(edge)
	_text(Vector2(42, 338), "실 묶기", 16, GOLD)
	_text(Vector2(42, 365), "A → B → C    연쇄", 15)
	_text(Vector2(42, 389), "D → B    대조", 15, JADE)
	_text(
		Vector2(42, 413),
		"E → C    대조" if board.page else "E    미확인",
		15,
		JADE if board.page else MUTED
	)
	_notes(slots)
	_box(Rect2(24, 449, 912, 71), PANEL)
	var status := "통과 수칙"
	if "AB" not in board.threads or "BC" not in board.threads:
		status = "연결 미완료"
	elif slots[0] == "":
		status = "조각 누락 · A 기준 소리"
	_text(Vector2(43, 478), status, 15, JADE if board.can_register() else GOLD)
	_text(Vector2(43, 503), _rule(slots), 18)
	_button("등록", "가설 등록", board.can_register())


func _hint() -> String:
	if board.link_error != "":
		return board.link_error + ("   ·   %s를 선택하세요." % _destination() if board.pending else "")
	if board.pending != "":
		var destination := _destination()
		var action := "풀기" if board.pending + destination in board.threads else "묶기"
		return "%s → %s 선택으로 실 %s    ·    출발점 다시 선택 / Esc 취소" % [board.pending, destination, action]
	if board.page == 1 and board.focus_id == "A":
		return "지난 가설: 첫소리에 바로 건넌다.   E의 새 기억을 살펴보세요."
	if "AB" not in board.threads:
		return "A → B 순서로 선택해 실을 묶으세요.    ← → 이동 / Enter 선택"
	if "BC" not in board.threads:
		return "B → C 순서로 선택해 실을 묶으세요.    ← → 이동 / Enter 선택"
	return "오른쪽 A에서 기준 소리 조각을 고르세요." if board.piece == "" else "통과 수칙을 읽고 가설을 등록하세요."


func _destination() -> String:
	return {"A": "B", "B": "C", "D": "B", "E": "C"}.get(board.pending, "")


func _rule(slots: Array) -> String:
	if "AB" not in board.threads or "BC" not in board.threads:
		return "A → B → C가 이어지면 소리에서 건너는 법을 추리합니다."
	if slots[0] == "":
		return "기준 소리를 고르면 B와 C의 빈 조각이 채워집니다."
	return "첫소리에 바로 발을 내딛는다." if slots[2] == "내딛기" else "메아리가 울릴 때까지 기다렸다가 건넌다."


func _card(id: String, slots: Array) -> void:
	var rect: Rect2 = Board.TARGETS[id]
	var p := rect.position
	if id == "E" and board.page == 0:
		_box(rect, INK)
		_text(p + Vector2(22, 59), "E   ·   미확인", 17, MUTED)
		return
	var main := id in "ABC"
	var accent := GOLD if main else JADE
	var active := board.focus_id == id
	var marker := ""
	if board.pending == id:
		marker = "출발점"
	elif _destination() == id:
		marker = "연결 가능"
	elif id == "E":
		marker = "새 기억 · 문에 밀려난 뒤"
	var fill := Color("2e4050").lerp(accent, _light.get(id, 0.0) * 0.35)
	_box(
		rect,
		fill if board.pending != id else Color("47565b"),
		PAPER if active else EDGE,
		2 if active else 1
	)
	_text(p + Vector2(13, 29), id, 18, accent)
	_text(p + Vector2(38, 29), TITLES[id], 15)
	draw_line(p + Vector2(13, 42), p + Vector2(143, 42), EDGE)
	if main:
		var value: String = slots["ABC".find(id)]
		var empty: String = {"A": "조각 선택", "B": "A와 연결", "C": "B와 연결"}[id]
		if value == "" and id != "A" and ("AB" if id == "B" else "BC") in board.threads:
			empty = "조각 대기"
		_text(
			p + Vector2(14, 82), empty if value == "" else value, 19, MUTED if value == "" else GOLD
		)
	elif id == "D":
		_text(
			p + Vector2(13, 64),
			"첫소리 뒤에도" if marker == "" else marker,
			15,
			accent if marker != "" else PAPER
		)
		_text(p + Vector2(13, 88), "종이가 끼어 있다", 15, JADE)
	else:
		_text(p + Vector2(13, 64), marker, 13, JADE)
		_text(p + Vector2(13, 88), "종이가 떨어졌다", 15, JADE)
	if main and marker != "":
		_text(p + Vector2(13, 61), marker, 13, accent)


func _thread(edge: String) -> void:
	var horizontal := edge == "AB" or edge == "BC"
	var a: Rect2 = Board.TARGETS[edge[0]]
	var b: Rect2 = Board.TARGETS[edge[1]]
	var start := (
		Vector2(a.end.x, a.get_center().y)
		if horizontal
		else Vector2(a.get_center().x, a.position.y)
	)
	var end := Vector2(b.position.x, start.y) if horizontal else Vector2(start.x, b.end.y)
	var color := GOLD if horizontal else JADE
	var linked := edge in board.threads
	if linked:
		draw_line(start, end, color, 3.0, true)
	else:
		color = color if board.pending == edge[0] else Color("647a85")
		draw_dashed_line(start, end, color, 1.5, 5.0)
	draw_circle(start, 4, color)
	var delta := start.direction_to(end) * 8
	for side in [-1, 1]:
		draw_line(end, end - delta + delta.orthogonal() * 0.65 * side, color, 2.0, true)


func _notes(slots: Array) -> void:
	_box(Rect2(652, 108, 284, 330), PANEL)
	var id: String = (
		board.focus_id if board.focus_id in TITLES else ("C" if board.focus_id == "등록" else "A")
	)
	_text(Vector2(678, 142), "관찰 기록    /    " + id, 15, JADE)
	_text(Vector2(678, 175), TITLES[id], 21)
	for i in 2:
		_text(Vector2(678, 204 + 22 * i), NOTES[id][i], 15)
	if id in "BD" and "DB" in board.threads:
		_text(Vector2(678, 261), "D  첫소리 뒤에도 끼인 종이", 15, JADE)
		_text(Vector2(678, 284), "B  빗장  ·  " + (slots[1] if slots[1] else "미정"), 16, GOLD)
	elif id in "CE" and "EC" in board.threads:
		_text(Vector2(678, 261), "E  메아리와 함께 떨어진 종이", 15, JADE)
		_text(Vector2(678, 284), "C  행동  ·  " + (slots[2] if slots[2] else "미정"), 16, GOLD)
	else:
		_text(Vector2(678, 270), "관찰과 해석을 실로 대조하세요.", 15, MUTED)
	draw_line(Vector2(678, 309), Vector2(912, 309), EDGE)
	_text(Vector2(678, 346), "A    기준이 될 소리", 16, GOLD)
	for key: String in Board.TIMING:
		_button(key, key, board.piece == key)


func _button(id: String, label: String, chosen: bool) -> void:
	var rect: Rect2 = Board.TARGETS[id]
	var focus := board.focus_id == id and (id != "등록" or chosen)
	var accent := JADE if id == "등록" else GOLD
	_box(rect, accent if chosen else INK, PAPER if focus else EDGE, 3 if focus else 1)
	var pos := Vector2(rect.position.x, rect.position.y + 29)
	draw_string(
		get_theme_default_font(),
		pos,
		label,
		HORIZONTAL_ALIGNMENT_CENTER,
		rect.size.x,
		17,
		INK if chosen else (MUTED if id == "등록" else PAPER)
	)
