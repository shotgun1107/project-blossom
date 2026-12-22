extends Control

signal finished(bundle: Dictionary)
signal save_allowed_changed(allowed: bool)

enum Phase { CLOSED, PICK, PARRY, BETWEEN, RESULT }
# 앞 네 칸은 화면 순서대로 초식 두 장, 심법 두 장이다.
enum Target { NONE = -1, CONFIRM = 4, TIMING, ENTER }

const Rules = preload("res://scenes/dialogue/modules/duel/duel_rules.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const HIT_START := 0.4
const HIT_END := 0.65
const TIMEOUT := 0.8
const CONFIRM := Rect2(668, 265, 228, 158)
const TOGGLE := Rect2(548, 464, 348, 48)
const STRIP := Rect2(64, 282, 832, 160)
const T = preload("res://scenes/common/blossom_theme.gd")
const Entry = preload("res://scenes/dialogue/modules/module_entry.gd")
const Command = preload("res://scenes/dialogue/modules/module_command.gd")

# 슬롯에는 지난 합의 보정만 남기고, 다음 합은 현재 설정으로 진행한다.
var timing_enabled: bool:
	get:
		return _system_settings.value("duel_timing")

var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _cards: Array[Entry] = []
var _rules := Rules.new()
var _phase := Phase.CLOSED
var _elapsed := 0.0
var _parry_note := ""
var _row := 0
var _choice: Array[int] = [0, 0]
var _pressed: int = Target.NONE

@onready var _command := Command.new()
@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings


func _ready() -> void:
	theme = _kit
	_kit.changed.connect(queue_redraw)
	add_child(_command)
	_command.hide()
	for index in Target.CONFIRM:
		var entry := Entry.new()
		_cards.append(entry)
		add_child(entry)
		entry.hide()
		var box := _card_rect(index)
		entry.position = box.position
		entry.size = Vector2(box.size.x, 44)
	_system_settings.settings_changed.connect(queue_redraw)
	set_process(false)
	grab_focus()


func start(args: Dictionary) -> void:
	if not Rules.accepts(args):
		push_error("시험대련의 인자가 잘못되었습니다.")
		return
	_rules = Rules.new(int(args["덱"]), int(args["상대"]))
	_parry_note = ""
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
	_parry_note = ""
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
			if _elapsed < HIT_START:
				_resolve(0, "× 빠름")
			elif _elapsed >= HIT_END:
				_resolve(0, "× 늦음")
			else:
				_resolve(2, "✓ 성공 · 방어 +2")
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
	if _phase == Phase.RESULT:
		if target in [Target.ENTER, Target.CONFIRM]:
			var result := _rules.result()
			cancel()
			finished.emit({"판정": result})
		return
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
		_resolve(0, "× 놓침")
	queue_redraw()


func _resolve(bonus: int, parry_note := "") -> void:
	_parry_note = parry_note
	_rules.resolve(_rules.hand[0][_choice[0]], _rules.hand[1][_choice[1]], bonus)
	_set_phase(Phase.BETWEEN if _rules.result().is_empty() else Phase.RESULT)


func _text(x: float, y: float, width: float, value: String, pixels: int, color: Color) -> void:
	draw_string(
		_kit.voice if pixels >= T.SPEECH else _kit.default_font,
		Vector2(x, y),
		value,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		pixels,
		color
	)


func _draw() -> void:
	for entry in _cards:
		entry.visible = _phase == Phase.PICK
	_command.visible = _phase in [Phase.PICK, Phase.BETWEEN, Phase.RESULT]
	if _phase == Phase.CLOSED:
		return
	draw_rect(Rect2(Vector2.ZERO, size), T.BACKGROUND)
	_text(749 if _kit.right else 75, 78, 136, "일대일 비무", 22, T.TEXT)
	_health(64, "나", _rules.health, Rules.HEALTH, T.COPY)
	var rival: Dictionary = Rules.OPPONENTS[_rules.opponent]
	_health(558, rival["이름"], _rules.rival, rival["체력"], T.DANGER)
	_text(211, 78, 538, _deck_hint(), T.LABEL, T.MUTED)
	var turn := _rules.history.size()
	var resolved := _phase in [Phase.BETWEEN, Phase.RESULT]
	_text(405, 156, 150, "제 %d 합" % (turn if resolved else turn + 1), 25, T.TEXT)
	var context := _match_context()
	if context != "":
		_text(64, 195, 832, context, 17, T.MUTED)
	if _phase == Phase.PARRY:
		_draw_parry()
		return
	if resolved:
		var last: Dictionary = _rules.history.back()
		var heading := "턴 사이   ·   지금 저장할 수 있습니다"
		if _phase == Phase.RESULT:
			heading = _result_text()
		_text(64, 235, 832, heading, 21, T.DANGER if _rules.result() == "패배" else T.TEXT)
		_text(64, 308, 574, "%s  +  %s" % [last["초식"], last["심법"]], 24, T.TEXT)
		_text(64, 354, 574, _rules.report, 22, T.MUTED)
		if _rules.intent(turn - 1) != "일반":
			var fallback: String = ["방어 보정 +0", "자동 방어 +1", "✓ 성공 · 방어 +2"][int(last["보정"])]
			var note := fallback if _parry_note.is_empty() else _parry_note
			_text(
				64,
				398,
				574,
				"합 쳐내기   ·   " + note,
				18,
				T.DANGER if note.begins_with("×") else T.COPY
			)
		_command.place("계속" if _phase == Phase.RESULT else "다음 합", Rect2(668, 296, 228, 66))
	else:
		_draw_hand(turn)
	_text(668, 391, 228, "Enter", T.LABEL, T.MUTED)
	if _phase == Phase.RESULT:
		return
	var mode := "켜짐" if timing_enabled else "꺼짐 · 강공/필살 자동 방어 +1"
	_text(TOGGLE.position.x, 485, TOGGLE.size.x, "T · 쳐내기 " + mode, T.LABEL, T.TEXT)


func _match_context() -> String:
	return ""


func _result_text() -> String:
	if _rules.health == 0:
		return "패배 · 양쪽 체력이 0" if _rules.rival == 0 else "패배 · 내 체력이 0"
	if _rules.rival == 0:
		return "승리 · 상대 체력이 0"
	return "패배 · 마지막 합까지 상대가 버텼습니다"


func _health(x: float, who: String, value: int, total: int, color: Color) -> void:
	_text(x, 139, 338, "%s     %d / %d" % [who, value, total], 21, T.TEXT)
	draw_rect(Rect2(x, 154, 338, 3), T.LINE)
	draw_rect(Rect2(x, 154, 338.0 * value / total, 3), color)


func _draw_hand(turn: int) -> void:
	var attack := "상대의 수   ·   %s %d" % [_rules.intent(turn), _rules.power()]
	if _rules.heavy():
		attack += "    /    확정 뒤 Enter 또는 클릭으로 쳐내기" if timing_enabled else "    /    자동 방어 +1"
	_text(64, 236, 832, attack, 21, T.DANGER if _rules.heavy() else T.TEXT)
	for row in 2:
		var y := 265 + row * 84
		_text(60, y + 44, 92, "초식" if row == 0 else "심법", 20, T.ACCENT if row == _row else T.MUTED)
		for col in 2:
			var index := row * 2 + col
			var entry := _cards[index]
			entry.text = _rules.hand[row][col]
			entry.current = col == _choice[row]
			entry.pointed = entry.current and row == _row
			var x := entry.position.x
			var hint := _card_hint(entry.text)
			var w := (
				_kit.default_font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, T.LABEL).x
			)
			var edge := 1.04 * entry.em
			_text(
				x + (entry.size.x - w - edge if _kit.right else edge),
				y + 61,
				w,
				hint,
				T.LABEL,
				T.MUTED
			)
	var stats := _rules.effect(_rules.hand[0][_choice[0]], _rules.hand[1][_choice[1]])
	_command.place("패 확정", Rect2(668, 268, 228, 60))
	_text(668, 351, 228, "공격 %d   방어 %d" % [stats.x, stats.y], 19, T.TEXT)
	if _rules.heavy() and timing_enabled:
		_text(64, 451, 574, "쳐내기 예시   ·   흰 선이 금빛 구간에 닿으면 Enter / 클릭", 16, T.MUTED)
		_draw_gauge(Rect2(668, 439, 228, 10), HIT_START)
	_text(64, 485, 472, "방향키 또는 클릭으로 초식과 심법을 고르세요.", T.LABEL, T.MUTED)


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
	_text(64, 237, 832, "합 쳐내기", 25, T.TEXT)
	draw_rect(STRIP, T.PANEL)
	_draw_gauge(Rect2(112, 333, 736, 16), _elapsed)
	_text(64, 406, 832, "흰 선이 금빛 구간에 닿으면 Enter 또는 이곳을 클릭", 18, T.TEXT)


func _draw_gauge(bar: Rect2, elapsed: float) -> void:
	var scale_x := bar.size.x / TIMEOUT
	draw_rect(bar, T.LINE)
	draw_rect(
		Rect2(
			bar.position + Vector2(HIT_START * scale_x, 0),
			Vector2((HIT_END - HIT_START) * scale_x, bar.size.y)
		),
		T.ACCENT
	)
	draw_rect(
		Rect2(
			bar.position + Vector2(elapsed * scale_x - 2, -bar.size.y / 2),
			Vector2(4, bar.size.y * 2)
		),
		T.TEXT
	)
