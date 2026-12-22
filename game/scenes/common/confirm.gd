extends Window

signal dismissed

const RETURN_TO_TITLE := &"confirm.return_to_title"
const TITLE_QUIT := &"confirm.title_quit"
const QUIT := &"confirm.quit"
const OVERWRITE := &"confirm.overwrite"
const LOAD := &"confirm.load"
const Tokens = preload("res://scenes/common/blossom_theme.gd")
const COPY := {
	RETURN_TO_TITLE: "저장하지 않은 진행이 사라집니다.\n타이틀로 돌아갈까요?",
	TITLE_QUIT: "게임을 종료할까요?",
	QUIT: "게임을 종료할까요? 저장하지 않은 진행은 사라집니다.",
	OVERWRITE: "이 슬롯에 저장된 진행을 덮어쓸까요?",
	LOAD: "저장하지 않은 진행이 사라집니다. 이 슬롯을 불러올까요?",
	&"confirm.title": "확인",
	&"confirm.back": "돌아가기",
	&"confirm.exit": "끝내기",
	&"confirm.reset": "초기화",
	&"confirm.write": "덮어쓰기",
	&"confirm.read": "불러오기",
	&"confirm.no": "취소",
}

var _accept: Callable
var _previous_focus: Control

@onready var _question: Label = $Layout/Question
@onready var _yes: Button = $Layout/Buttons/Yes
@onready var _no: Button = $Layout/Buttons/No


func _ready() -> void:
	for button: Button in [_yes, _no]:
		button.custom_minimum_size = Vector2(Tokens.SLOT_LABEL_WIDTH, Tokens.MENU_ROW)
	_yes.pressed.connect(_finish.bind(true))
	_no.pressed.connect(_finish.bind(false))
	close_requested.connect(_finish.bind(false))


func ask(question: StringName, accept: Callable, host: Node) -> void:
	if visible:
		return
	if get_parent() != host:
		reparent(host)
	_previous_focus = host.get_viewport().gui_get_focus_owner()
	_accept = accept
	title = _text(&"confirm.title")
	match question:
		RETURN_TO_TITLE:
			_yes.text = _text(&"confirm.back")
		TITLE_QUIT, QUIT:
			_yes.text = _text(&"confirm.exit")
		OVERWRITE:
			_yes.text = _text(&"confirm.write")
		LOAD:
			_yes.text = _text(&"confirm.read")
		&"confirm.reset_demo_clues":
			_yes.text = _text(&"confirm.reset")
	_no.text = _text(&"confirm.no")
	_question.text = _text(question)
	if question in [OVERWRITE, LOAD]:
		popup_centered(Tokens.CONFIRM_SIZE)
	else:
		_show_prompt(question)
	_no.grab_focus()


func _show_prompt(question: StringName) -> void:
	# 슬롯과 같은 07 부품을 쓰되 기존 Button의 방향키 이동을 유지한다.
	var panel = load("res://scenes/dialogue/slot_prompt.gd").new()
	var lines := _question.text.split("\n", true, 1)
	var heading := lines[0]
	var risk := ""
	var stay := ""
	if question == RETURN_TO_TITLE and lines.size() == 2:
		heading = lines[1]
		risk = lines[0]
	elif question == QUIT:
		var parts := heading.split("? ", true, 1)
		if parts.size() == 2:
			heading = parts[0] + "?"
			risk = parts[1]
	elif lines.size() == 2:
		stay = lines[1]
	panel.configure(heading, _yes.text, risk, stay)
	panel._actions.hide()
	panel._attach(self, _yes.text)
	panel.set_process_input(false)
	_no.text = _text(&"confirm.no")
	_no.get_child(0).text = _no.text
	min_size = Vector2i(570, 210 if risk or stay else 160)
	popup_centered(min_size)


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or event.keycode != KEY_ESCAPE:
		return
	set_input_as_handled()
	if not event.pressed:
		_finish(false)


func _finish(accepted: bool) -> void:
	if not visible:
		return
	var accept := _accept
	_accept = Callable()
	hide()
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	if accepted:
		accept.call()
	dismissed.emit()


func _text(key: StringName) -> String:
	var translated := tr(key)
	return COPY[key] if translated == key else translated
