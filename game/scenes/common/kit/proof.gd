extends Control

const T = preload("res://scenes/common/blossom_theme.gd")
const Command = preload("res://scenes/common/kit/command.gd")
const Entry = preload("res://scenes/common/kit/entry.gd")
const SliderPart = preload("res://scenes/common/kit/slider.gd")
const SwitchPart = preload("res://scenes/common/kit/switch.gd")
const Line = preload("res://scenes/common/kit/line.gd")
const Answers = preload("res://scenes/common/kit/answers.gd")
const Prompt = preload("res://scenes/common/kit/prompt.gd")
const Tabs = preload("res://scenes/common/kit/tabs.gd")
const Slot = preload("res://scenes/common/kit/slot.gd")

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var command: Command = preload("command.tscn").instantiate()
var entry: Entry = preload("entry.tscn").instantiate()
var slider: SliderPart = preload("slider.tscn").instantiate()
var toggle: SwitchPart = preload("switch.tscn").instantiate()
var line: Line = preload("line.tscn").instantiate()
var answers: Answers = preload("answers.tscn").instantiate()
var prompt: Prompt = preload("prompt.tscn").instantiate()
var tabs: Tabs = preload("tabs.tscn").instantiate()
var slot: Slot = preload("slot.tscn").instantiate()
var _printing: Tween
var _status := Label.new()


func _ready() -> void:
	theme = kit
	_place(_status, 32, 12, 890)
	_status.text = "공용 부품     /     Tab  이동     ·     Enter  실행     ·     X  좌우 전환"
	_status.theme_type_variation = &"Hint"
	command.text = "확인 창 열기"
	command.pressed.connect(_open.bind(command))
	_place(command, 26, 52, 190)
	entry.text = "대사 기록"
	entry.current = true
	entry.pressed.connect(func() -> void: entry.current = not entry.current)
	_place(entry, 218, 48, 200)
	tabs.add_tab("읽기")
	tabs.add_tab("진행")
	tabs.add_tab("소리")
	_place(tabs, 40, 117, 360)
	slider.accessibility_name = "글자 속도"
	slider.unit = "자/초"
	slider.min_value = 5
	slider.max_value = 100
	slider.step = 5
	slider.initial = 40
	slider.value = slider.initial
	_place(slider, 40, 195, 360)
	toggle.text = "즉시 출력"
	toggle.changed.connect(_instant)
	_place(toggle, 40, 335, 360)
	slot.present("01", "비어 있음", "", "", "저장")
	slot.pressed.connect(_open.bind(slot))
	_place(slot, 40, 423, 360)
	line.text = "이곳에 본문이 표시됩니다."
	line.speaker = "화자"
	line.pressed.connect(_read)
	_place(line, 454, 47, 474)
	answers.add_answer("첫 번째 답", "지난 선택")
	answers.add_answer("두 번째 답")
	answers.chosen.connect(func(i: int) -> void: _status.text = "%d번째 답을 골랐습니다." % (i + 1))
	_place(answers, 454, 141, 474)
	_configure(prompt)
	_place(prompt, 454, 283, 570)
	prompt.scale = Vector2.ONE * .83
	prompt.answered.connect(_report)
	command.grab_focus()


func _place(item: Control, x: int, y: int, w: int) -> void:
	item.position = Vector2(x, y)
	item.size.x = w
	add_child(item)
	item.minimum_size_changed.connect(_fit.bind(item))
	_fit(item)


func _fit(item: Control) -> void:
	item.size.y = item.get_combined_minimum_size().y


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), T.BACKGROUND)
	draw_line(Vector2(428, 48), Vector2(428, 505), T.LINE, .5)
	draw_line(Vector2(32, 39), Vector2(928, 39), T.LINE, .5)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event.keycode == KEY_X:
		kit.right = not kit.right


func _instant(on: bool) -> void:
	slider.reason = "즉시 출력을 끄면 조절할 수 있습니다." if on else ""


func _read() -> void:
	if _printing and _printing.is_running():
		_printing.kill()
		line.copy.visible_characters = -1
		return
	line.copy.visible_characters = -1 if toggle.on else 0
	if not toggle.on:
		_printing = create_tween()
		_printing.tween_property(
			line.copy, "visible_characters", line.text.length(), line.text.length() / slider.value
		)


func _configure(panel: Prompt) -> void:
	panel.configure("설정을 초기화할까요?", "초기화", "변경한 설정이 사라집니다.", "견본에서 실제 설정은 바뀌지 않습니다.")


func _open(origin: Control) -> void:
	var panel := Prompt.new()
	if origin == slot:
		panel.configure("빈 칸에 저장할까요?", "저장", "", "견본에서는 저장 파일을 만들지 않습니다.")
	else:
		_configure(panel)
	panel.answered.connect(_report)
	panel.ask(origin)


func _report(accepted: bool) -> void:
	_status.text = "확인을 선택했습니다." if accepted else "취소했습니다."
