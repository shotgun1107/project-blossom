extends Control

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)

enum Phase { CLOSED, PICK, PARRY, BETWEEN }
# 앞 네 칸은 화면 순서대로 초식 두 장, 심법 두 장이다.
enum Target { NONE = -1, CONFIRM = 4, TIMING, ENTER }

const Rules = preload("res://scenes/dialogue/modules/duel/duel_rules.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const HIT_START := 0.4
const HIT_END := 0.65
const TIMEOUT := 0.8
const CONFIRM := Rect2(668, 265, 228, 158)
const TOGGLE := Rect2(642, 464, 254, 48)
const STRIP := Rect2(64, 282, 832, 160)
const INK := Color("10222b")
const PAPER := Color("fff4dd")
const SOFT := Color("bad1d6")
const JADE := Color("76e1bf")
const CORAL := Color("ff9986")
const GOLD := Color("f5ca86")

# 슬롯에는 지난 합의 보정만 남기고, 다음 합은 현재 설정으로 진행한다.
var timing_enabled: bool:
	get:
		return _system_settings.value("duel_timing")

var _rules := Rules.new()
var _phase := Phase.CLOSED
var _elapsed := 0.0
var _row := 0
var _choice: Array[int] = [0, 0]
var _pressed: int = Target.NONE

@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings


func _ready() -> void:
	_system_settings.settings_changed.connect(queue_redraw)
	set_process(false)
	grab_focus()


func start(args: Dictionary) -> void:
	if not Rules.accepts(args):
		push_error("시험대련의 인자가 잘못되었습니다.")
		return
	_rules = Rules.new(int(args["덱"]), int(args["상대"]))
	_set_phase(Phase.PICK)


func cancel() -> void:
	_set_phase(Phase.CLOSED)


func can_save() -> bool:
	return _phase == Phase.BETWEEN


func snapshot() -> Dictionary:
	if can_save() or (_phase == Phase.PICK and _rules.history.is_empty()):
		return _rules.snapshot()
	return {}


func restore(args: Dictionary, point: Dictionary) -> bool:
	if not Rules.accepts(args):
		return false
	var restored := Rules.new(int(args["덱"]), int(args["상대"]))
	if not restored.replay(point):
		return false
	_rules = restored
	_set_phase(Phase.PICK if _rules.history.is_empty() else Phase.BETWEEN)
	return true


func _set_phase(next: Phase) -> void:
	var allowed := can_save()
	_pressed = Target.NONE
	_phase = next
	_elapsed = 0.0
	if next == Phase.PICK:
		_choice = [0, 0]
		_row = 0
	set_process(next == Phase.PARRY)
	queue_redraw()
	if allowed != can_save():
		save_allowed_changed.emit(can_save())


func _card_rect(index: int) -> Rect2:
	return Rect2(156 + index % 2 * 250, 265 + (index >> 1) * 84, 236, 74)


func _target(point: Vector2) -> int:
	if _phase == Phase.PICK:
		for i in Target.CONFIRM:
			if _card_rect(i).has_point(point):
				return i
	if CONFIRM.has_point(point):
		return Target.CONFIRM
	return Target.TIMING if TOGGLE.has_point(point) else Target.NONE


func handle_play_input(event: InputEvent) -> void:
	if _phase == Phase.CLOSED or event.is_echo():
		return
	var enter: bool = event is InputEventKey and event.keycode in [KEY_ENTER, KEY_KP_ENTER]
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if _phase == Phase.PARRY:
		if (
			event.is_pressed()
			and (enter or (click and STRIP.has_point(make_input_local(event).position)))
		):
			_resolve(2 if _elapsed >= HIT_START and _elapsed < HIT_END else 0)
	elif click or enter:
		var target := _target(make_input_local(event).position) if click else Target.ENTER
		if event.is_pressed():
			_pressed = target
		elif target != Target.NONE and target == _pressed:
			_activate(target)
		if not event.is_pressed():
			_pressed = Target.NONE
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_T:
			_activate(Target.TIMING)
		elif _phase == Phase.PICK:
			match event.keycode:
				KEY_UP, KEY_DOWN:
					_row = 0 if event.keycode == KEY_UP else 1
				KEY_LEFT, KEY_RIGHT:
					_choice[_row] = 0 if event.keycode == KEY_LEFT else 1
			queue_redraw()


func _activate(target: int) -> void:
	if target < Target.CONFIRM:
		_row = target >> 1
		_choice[_row] = target % 2
	elif target == Target.TIMING:
		_system_settings.change("duel_timing", not timing_enabled)
	elif can_save():
		_set_phase(Phase.PICK)
	elif timing_enabled and _rules.heavy():
		_set_phase(Phase.PARRY)
	else:
		_resolve(1 if _rules.heavy() else 0)
	queue_redraw()


func _process(delta: float) -> void:
	# 슬롯·확인 창이 입력을 받는 동안에는 판정 시계도 멈춘다.
	if _phase != Phase.PARRY or get_window().get_last_exclusive_window() != get_window():
		return
	_elapsed += delta
	if _elapsed >= TIMEOUT:
		_resolve(0)
	queue_redraw()


func _resolve(bonus: int) -> void:
	_rules.resolve(_rules.hand[0][_choice[0]], _rules.hand[1][_choice[1]], bonus)
	var result := _rules.result()
	if result.is_empty():
		_set_phase(Phase.BETWEEN)
	else:
		_set_phase(Phase.CLOSED)
		finished.emit({"판정": result})


func _text(x: float, y: float, width: float, value: String, pixels: int, color: Color) -> void:
	draw_string(
		get_theme_default_font(),
		Vector2(x, y),
		value,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		pixels,
		color
	)


func _draw() -> void:
	if _phase == Phase.CLOSED:
		return
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(64, 61, 4, 22), GOLD)
	_text(75, 79, 136, "일대일 비무", 22, GOLD)
	draw_line(Vector2(64, 101), Vector2(896, 101), Color("36515a"))
	_health(64, "나", _rules.health, Rules.HEALTH, JADE)
	var rival: Dictionary = Rules.OPPONENTS[_rules.opponent]
	_health(558, rival["이름"], _rules.rival, rival["체력"], CORAL)
	_text(211, 78, 386, _deck_hint(), 16, JADE)
	var turn := _rules.history.size()
	_text(405, 156, 150, "제 %d 합" % (turn if can_save() else turn + 1), 25, GOLD)
	if _phase == Phase.PARRY:
		_draw_parry()
		return
	draw_rect(CONFIRM, JADE)
	if can_save():
		var last: Dictionary = _rules.history.back()
		var note: String = (
			["놓침", "자동 방어 +1", "성공  ·  방어 +2"][int(last["보정"])]
			if _rules.intent(turn - 1) != "일반"
			else ""
		)
		_text(64, 235, 832, "턴 사이   ·   지금 저장할 수 있습니다", 21, GOLD)
		_text(64, 308, 574, "%s  +  %s" % [last["초식"], last["심법"]], 24, PAPER)
		_text(64, 354, 574, _rules.report, 22, SOFT)
		if not note.is_empty():
			_text(64, 398, 574, "합 쳐내기   ·   " + note, 18, JADE)
		_text(668, 340, 228, "다음 합", 26, INK)
	else:
		_draw_hand(turn)
	_text(668, 392, 228, "Enter", 18, INK)
	draw_rect(TOGGLE, Color("1d343f"))
	var mode := "켜짐" if timing_enabled else "꺼짐"
	_text(642, 494, 254, "T   ·   합 쳐내기  %s" % mode, 18, JADE if timing_enabled else PAPER)


func _health(x: float, who: String, value: int, total: int, color: Color) -> void:
	_text(x, 139, 338, "%s     %d / %d" % [who, value, total], 21, PAPER)
	draw_rect(Rect2(x, 154, 338, 9), Color("334a52"))
	draw_rect(Rect2(x, 154, 338.0 * value / total, 9), color)


func _draw_hand(turn: int) -> void:
	var attack := "상대의 수   ·   %s %d" % [_rules.intent(turn), _rules.power()]
	if _rules.heavy():
		attack += "    /    확정 뒤 Enter 또는 클릭으로 쳐내기" if timing_enabled else "    /    자동 방어 +1"
	_text(64, 236, 832, attack, 21, CORAL if _rules.heavy() else PAPER)
	for row in 2:
		var y := 265 + row * 84
		_text(60, y + 44, 92, "초식" if row == 0 else "심법", 20, GOLD if row == _row else SOFT)
		if row == _row:
			draw_rect(Rect2(64, y + 25, 4, 24), GOLD)
		for col in 2:
			var box := _card_rect(row * 2 + col)
			var card: String = _rules.hand[row][col]
			var hint := _card_hint(card)
			var chosen: bool = col == _choice[row]
			draw_rect(box, Color("374544") if chosen else Color("1d343f"))
			if chosen:
				draw_rect(box, GOLD, false, 2)
			_text(box.position.x, y + 30, box.size.x, card, 21, GOLD if chosen else PAPER)
			_text(box.position.x, y + 58, box.size.x, hint, 16, SOFT)
	var stats := _rules.effect(_rules.hand[0][_choice[0]], _rules.hand[1][_choice[1]])
	_text(668, 312, 228, "패 확정", 25, INK)
	_text(668, 351, 228, "공격 %d   방어 %d" % [stats.x, stats.y], 19, INK)
	_text(64, 494, 472, "방향키 또는 클릭으로 초식과 심법을 고르세요.", 18, SOFT)


func _deck_hint() -> String:
	var name_label: String = Rules.DECKS[_rules.deck]["이름"]
	match _rules.deck:
		2:
			return name_label + "   ·   흘림 다음 합에 되치기 + 연환"
		3:
			return name_label + ("   ·   일섬은 한 번만 사용" if "일섬" in _rules.hand[0] else "   ·   일섬 소멸")
		4:
			return name_label + "   ·   기세는 매 합 공격 +1"
	return name_label + " 덱"


func _card_hint(card: String) -> String:
	match card:
		"축기":
			return "다음 합 공격 +2"
		"일섬":
			return "공격 %d   사용 후 소멸" % Rules.EFFECTS[card].x
		"연환":
			if _rules.chain_ready():
				return "되치기와 함께 공격 +2"
			return "직전 합에 흘림 필요"
		"기세":
			return "이번 합 공격 +%d" % _rules.history.size()
	var value: Vector2i = Rules.EFFECTS[card]
	return "공격 %d   방어 %d" % [value.x, value.y]


func _draw_parry() -> void:
	_text(64, 237, 832, "합 쳐내기", 25, GOLD)
	draw_rect(STRIP, Color("1d343f"))
	draw_rect(Rect2(112, 333, 736, 16), Color("405962"))
	var scale_x := 736.0 / TIMEOUT
	draw_rect(Rect2(112 + scale_x * HIT_START, 333, scale_x * (HIT_END - HIT_START), 16), JADE)
	draw_rect(Rect2(109 + scale_x * _elapsed, 320, 6, 42), PAPER)
	_text(64, 406, 832, "흰 선이 초록 구간에 닿으면 Enter 또는 이곳을 클릭", 18, PAPER)
