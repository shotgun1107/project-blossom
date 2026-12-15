extends Label

const MARGIN := 24.0
const MENU_TOP := 24.0

@onready var _view: Control = get_parent_control()
@onready var _title: Label = $"../Title"
@onready var _save_message: Label = $"../SaveMessage"
@onready var _help: Label = $Help


func _ready() -> void:
	var panel := get_theme_stylebox(&"panel", &"TooltipPanel").duplicate() as StyleBox
	panel.set_content_margin(SIDE_TOP, 0.0)
	panel.set_content_margin(SIDE_BOTTOM, 0.0)
	_help.add_theme_stylebox_override(&"normal", panel)
	mouse_entered.connect(set_process.bind(true))
	mouse_exited.connect(_hide_help)
	visibility_changed.connect(_on_visibility_changed)
	set_process(false)


func _get_tooltip(_at_position: Vector2) -> String:
	return ""


func _process(_delta: float) -> void:
	# 메뉴 위 첫 줄을 저장 알림과 함께 쓴다. 알림이 끝나면 설명을 다시 표시한다.
	var window := get_window()
	if (
		tooltip_text.is_empty()
		or not _save_message.text.is_empty()
		or window.get_last_exclusive_window() != window
	):
		_help.hide()
		return
	var left := MARGIN
	if _title.visible and not _title.text.is_empty():
		left = _title.get_rect().end.x + 8.0
	_help.text = tooltip_text
	_help.position = Vector2(left, 0.0) - position
	_help.size = Vector2(_view.size.x - left - MARGIN, MENU_TOP)
	_help.show()


func _hide_help() -> void:
	_help.hide()
	set_process(false)


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		_hide_help()
