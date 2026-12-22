extends PanelContainer

const EndingCode = preload("res://dialogue/ending_code.gd")
const T = preload("res://scenes/common/blossom_theme.gd")
const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const Pen = preload("res://scenes/title/pen.gd")
const GUIDE := "커뮤니티에 엔딩을 등록할 때 이 코드를 사용하세요."

var _copy_text: Callable = _copy_to_clipboard
var _kit: T = preload("res://scenes/common/blossom_theme.tres")

@onready var _code: LineEdit = $Layout/Row/Code
@onready var _copy: Button = $Layout/Row/Copy
@onready var _message: Label = $Layout/Message
@onready var _community: Button = $Layout/Actions/Community
@onready var _return: Button = $Layout/Actions/Return
@onready var _to_title: Button = $"../../HistoryControls/ReturnToTitle"
@onready var _title: Node = $"../..".get_parent()
@onready var _heading: Label = $"../../Status"
@onready var _quick: Control = $"../QuickControls"


func _ready() -> void:
	$"../../EndingBackdrop".color = T.BACKGROUND
	for button: Button in [_copy, _community, _return]:
		Pen.attach(button)
		button.custom_minimum_size = button.get_child(0).get_minimum_size()
	for label: Label in [$Layout/Caption, _message]:
		label.add_theme_color_override("font_color", T.MUTED)
		label.add_theme_font_size_override("font_size", T.LABEL)
	for state in ["normal", "read_only", "focus"]:
		_code.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_code.add_theme_color_override("font_uneditable_color", T.COPY)
	_code.add_theme_color_override("selection_color", T.ACCENT)
	_code.add_theme_color_override("font_selected_color", T.INK)
	_code.add_theme_font_size_override("font_size", T.COMMAND)
	_code.focus_entered.connect(_code.select_all)
	_copy.pressed.connect(_copy_code)
	_return.pressed.connect(_ask_return)
	_community.pressed.connect(_open_community)
	visibility_changed.connect(_sync)
	# 시스템 메뉴의 창 크기별 배치가 두 항목을 다시 켜도 엔딩에서는 숨긴다.
	for button: Button in [_quick.get_node("Read"), _quick.get_node("Preferences")]:
		button.visibility_changed.connect(
			func() -> void:
				if visible:
					button.hide()
		)
	_kit.changed.connect(_align)
	_align()


func _align() -> void:
	for row: HBoxContainer in [$Layout/Row, $Layout/Actions]:
		row.layout_direction = LAYOUT_DIRECTION_RTL if _kit.right else LAYOUT_DIRECTION_LTR
	_code.layout_direction = LAYOUT_DIRECTION_LTR


func present(ending_id: String, state: Dictionary) -> void:
	var key := "엔딩제목_%s" % ending_id
	var title := tr(key).strip_edges()
	_heading.text = "엔딩" if title == key or title.is_empty() else "엔딩 · " + title
	_code.text = EndingCode.generate(ending_id, state)
	_code.deselect()
	_message.text = GUIDE
	_return.visible = _to_title.visible
	_community.visible = "_community" in _title and _title._community.visible
	show()
	_copy.grab_focus()


func _sync() -> void:
	$"../../EndingBackdrop".visible = is_visible_in_tree()
	# 시스템 메뉴는 엔딩에서도 마우스로 기록과 슬롯에 들어가는 입구다.
	for action in ["Backlog", "Save", "Write", "Read", "Preferences"]:
		_quick.get_node(action).visible = not visible
	$"../../HistoryControls"._layout()
	$"../PlaybackControls".visible = not visible
	# 되감으면 제목 라벨을 대사 뷰의 오류 안내 자리로 돌려놓는다.
	if visible and _heading.get_parent() != $Layout:
		_heading.reparent($Layout, false)
		$Layout.move_child(_heading, 0)
		_heading.add_theme_font_override("font", _kit.voice)
	elif not visible and _heading.get_parent() == $Layout:
		_heading.reparent($"../..", false)
		_heading.remove_theme_font_override("font")
		_heading.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
		_heading.set_anchor_and_offset(SIDE_TOP, .68, 0)
		_heading.offset_left = 24
		_heading.offset_right = -24


func _open_community() -> void:
	_title._community.pressed.emit()
	_message.text = _title._community_error.text if _title._community_error.visible else GUIDE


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


func _ask_return() -> void:
	_message.text = GUIDE
	var prompt := preload("res://scenes/common/kit/prompt.gd").new()
	prompt.kit = Surface.fixed
	for button: BaseButton in [prompt.cancel, prompt.accept]:
		button.kit = Surface.fixed
		button.menu = true
		button.gui_input.connect(
			func(event: InputEvent) -> void:
				if event is InputEventMouseMotion and not event.button_mask:
					button.grab_focus()
		)
	var stay := "지금 읽던 위치를 자동 저장합니다." if $"../..".autosave_enabled else "저장하지 않은 진행이 사라집니다."
	prompt.configure("타이틀로 돌아갈까요?", "돌아가기", "", stay)
	$Layout.modulate.a = 0
	prompt.answered.connect(
		func(accepted: bool) -> void:
			$Layout.modulate.a = 1
			if accepted:
				$"../.."._return_to_title()
	)
	prompt.ask(_return)
