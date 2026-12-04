extends Window

signal dismissed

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
var _finishing := false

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
	if not visible:
		return
	if _finishing:
		set_input_as_handled()
	elif event is InputEventKey and event.keycode == KEY_ESCAPE:
		set_input_as_handled()
		if not event.pressed:
			_finish(false)


func _finish(accepted: bool) -> void:
	if not visible or _finishing:
		return
	_finishing = true
	if is_instance_valid(_blocked_input):
		_wait_for_input_release(accepted)
	else:
		_dismiss(accepted)


func _wait_for_input_release(accepted: bool, released_frame := -1, released_tick := -1) -> void:
	# 해제의 전역 입력 상태를 읽을 수 있는 동안은 모달이 계속 입력을 소유한다.
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed(&"ui_accept"):
		released_frame = -1
	elif released_frame == -1 or Input.is_action_just_released(&"ui_accept"):
		released_frame = Engine.get_process_frames()
		released_tick = Engine.get_physics_frames() + 1
	if (
		released_frame == -1
		or Engine.get_process_frames() <= released_frame
		or Engine.get_physics_frames() <= released_tick
	):
		get_tree().process_frame.connect(
			_wait_for_input_release.bind(accepted, released_frame, released_tick),
			CONNECT_ONE_SHOT | CONNECT_DEFERRED
		)
		return
	_dismiss(accepted)


func _dismiss(accepted: bool) -> void:
	var accept := _accept
	_accept = Callable()
	if is_instance_valid(_blocked_input):
		# 창이 닫히는 순간부터 다음 제스처의 누름과 해제를 모두 받는다.
		_blocked_input.process_mode = _previous_process_mode
	_blocked_input = null
	_finishing = false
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
