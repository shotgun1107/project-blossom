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
var _blocked_input: Node
var _previous_process_mode: ProcessMode
var _input_release_frame: int
var _input_release_tick: int

@onready var _question: Label = $Layout/Question
@onready var _yes: Button = $Layout/Buttons/Yes
@onready var _no: Button = $Layout/Buttons/No


func _ready() -> void:
	_yes.pressed.connect(_finish.bind(true))
	_no.pressed.connect(_finish.bind(false))
	close_requested.connect(_finish.bind(false))


func ask(question: StringName, accept: Callable, host: Node, input_owner: Node = null) -> void:
	if visible:
		return
	if get_parent() != host:
		reparent(host)
	_previous_focus = host.get_viewport().gui_get_focus_owner()
	_accept = accept
	if input_owner != null and _blocked_input == null:
		_blocked_input = input_owner
		_previous_process_mode = input_owner.process_mode
		input_owner.process_mode = Node.PROCESS_MODE_DISABLED
	title = _text(&"confirm.title")
	_yes.text = _text(&"confirm.yes")
	_no.text = _text(&"confirm.no")
	_question.text = _text(question)
	popup_centered()
	_no.grab_focus()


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
	if _blocked_input != null:
		# 모달을 닫은 입력은 해제 이벤트와 그 값을 읽는 프레임·물리 틱까지 모달에 속한다.
		_input_release_frame = Engine.get_process_frames()
		_input_release_tick = Engine.get_physics_frames() + 1
		_release_blocked_input()
	if accepted:
		accept.call()


func _release_blocked_input() -> void:
	if visible or not is_instance_valid(_blocked_input):
		return
	if (
		Engine.get_process_frames() <= _input_release_frame
		or Engine.get_physics_frames() <= _input_release_tick
	):
		if not get_tree().process_frame.is_connected(_release_blocked_input):
			get_tree().process_frame.connect(
				_release_blocked_input, CONNECT_ONE_SHOT | CONNECT_DEFERRED
			)
		return
	_blocked_input.process_mode = _previous_process_mode
	_blocked_input = null


func _text(key: StringName) -> String:
	var translated := tr(key)
	return COPY[key] if translated == key else translated
