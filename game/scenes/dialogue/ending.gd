extends PanelContainer

const EndingCode = preload("res://dialogue/ending_code.gd")

var _copy_text: Callable = _copy_to_clipboard

@onready var _code: LineEdit = $Layout/Row/Code
@onready var _copy: Button = $Layout/Row/Copy
@onready var _message: Label = $Layout/Message


func _ready() -> void:
	_copy.pressed.connect(_copy_code)


func present(ending_id: String, state: Dictionary) -> void:
	_code.text = EndingCode.generate(ending_id, state)
	_message.text = "커뮤니티에 엔딩을 등록할 때 이 코드를 사용하세요."
	show()
	_copy.grab_focus()


func _copy_code() -> void:
	if _copy_text.call(_code.text):
		_message.text = "엔딩 코드를 복사했습니다."
	else:
		_code.grab_focus()
		_code.select_all()
		_message.text = "자동으로 복사할 수 없습니다. 선택된 코드를 직접 복사해 주세요."


func _copy_to_clipboard(text: String) -> bool:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return false
	DisplayServer.clipboard_set(text)
	return DisplayServer.clipboard_get() == text
