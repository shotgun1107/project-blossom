extends Window

const RETURN_TO_TITLE := &"confirm.return_to_title"
const QUIT := &"confirm.quit"
const OVERWRITE := &"confirm.overwrite"
const LOAD := &"confirm.load"
const COPY := {
	RETURN_TO_TITLE: "저장하지 않은 진행이 사라집니다. 타이틀로 돌아갈까요?",
	QUIT: "게임을 종료할까요? 저장하지 않은 진행은 사라집니다.",
	OVERWRITE: "이 슬롯에 저장된 진행을 덮어쓸까요?",
	LOAD: "저장하지 않은 진행이 사라집니다. 이 슬롯을 불러올까요?",
	&"confirm.title": "확인",
	&"confirm.yes": "예",
	&"confirm.no": "아니요",
}

var _accept: Callable
var _previous_focus: Control

@onready var _question: Label = $Layout/Question
@onready var _yes: Button = $Layout/Buttons/Yes
@onready var _no: Button = $Layout/Buttons/No


func _ready() -> void:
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
	_yes.text = _text(&"confirm.yes")
	_no.text = _text(&"confirm.no")
	_question.text = _text(question)
	popup_centered()
	_no.grab_focus()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	if event.keycode not in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		return
	set_input_as_handled()
	if event.pressed and not event.echo:
		_finish(event.keycode != KEY_ESCAPE)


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


func _text(key: StringName) -> String:
	var translated := tr(key)
	return COPY[key] if translated == key else translated
