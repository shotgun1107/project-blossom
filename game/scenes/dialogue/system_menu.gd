extends VBoxContainer

const Tokens = preload("res://scenes/common/blossom_theme.gd")
const UI_THEME = preload("res://scenes/common/blossom_theme.tres")
const Backlog = preload("res://scenes/dialogue/backlog.gd")
const DEBUG_UI := "blossom/debug_ui"

var _origin: Control

@onready var _view = get_parent()
@onready var _quick_menu: Button = $"../Dialogue/QuickControls/Menu"


func configure() -> void:
	$"../Dialogue".theme = UI_THEME
	theme = UI_THEME
	$"../MenuHint".visible = OS.is_debug_build() and ProjectSettings.get_setting(DEBUG_UI, false)
	$"../SystemShade".color = Tokens.SCRIM
	offset_left = Tokens.TITLE_INSET
	custom_minimum_size.x = Tokens.MENU_WIDTH
	add_theme_constant_override("separation", Tokens.SM)
	for button: Button in get_children().filter(func(node: Node) -> bool: return node is Button):
		button.theme_type_variation = &"FocusMenuItem"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = Tokens.MENU_ROW
		button.gui_input.connect(
			func(event: InputEvent) -> void:
				if event is InputEventMouseMotion and not button.disabled:
					button.grab_focus()
		)
	$"../Dialogue/PlaybackControls".offset_left = Tokens.GUTTER
	$"../Dialogue/QuickControls".offset_left = -Tokens.GUTTER - Tokens.MENU_WIDTH
	$"../Dialogue/QuickControls".offset_right = -Tokens.GUTTER
	for bar: Control in [$"../Dialogue/PlaybackControls", $"../Dialogue/QuickControls"]:
		bar.offset_top = -Tokens.MENU_ROW
	_quick_menu.pressed.connect(open)
	$"../Dialogue/QuickControls/Backlog".pressed.connect(_view._open_backlog)
	get_node("Resume").pressed.connect(close)
	get_node("Quit").pressed.connect(_view.request_quit)
	get_node("QuickLoad").pressed.connect(
		func() -> void:
			close()
			_view._quick_load()
	)


func open() -> void:
	if visible or _view._popup.point != null:
		return
	_origin = get_viewport().gui_get_focus_owner()
	$"../SystemShade".show()
	show()
	_view._sync_menu_pause()
	# Tab과 방향키가 가려진 장면으로 빠지지 않게 활성 항목끼리 잇는다.
	var items := get_children().filter(
		func(node: Node) -> bool: return node is Button and node.visible and not node.disabled
	)
	for index in items.size():
		var item: Button = items[index]
		item.focus_next = item.get_path_to(items[(index + 1) % items.size()])
		item.focus_previous = item.get_path_to(items[index - 1])
		item.focus_neighbor_bottom = item.focus_next
		item.focus_neighbor_top = item.focus_previous
		item.focus_neighbor_left = NodePath(".")
		item.focus_neighbor_right = NodePath(".")
	get_node("Resume").grab_focus()


func close(restore_focus := true) -> void:
	if not visible:
		return
	hide()
	$"../SystemShade".hide()
	_view._sync_menu_pause()
	if restore_focus:
		if _view._module_owns_input() and _view._module_call.scene is Control:
			_view._module_call.scene.grab_focus()
		elif is_instance_valid(_origin) and _origin != _quick_menu and _origin.is_visible_in_tree():
			_origin.grab_focus()
		else:
			$"../Dialogue".focus_current()
	_origin = null


func update_actions() -> void:
	var blocked: bool = (
		_view._clue_store == null or _view._waiting_for_clue_retry or _view._popup.point != null
	)
	var in_module: bool = _view._module_call != null
	var use_current: bool = in_module or _view._history.current.has("module")
	$Rewind.disabled = (
		blocked
		or (
			_view._history.current.is_empty() if use_current else _view._history.previous.is_empty()
		)
	)
	var backlog := Backlog.visible_point(_view._history.current, _view._module_call)
	var entries: Array = backlog.get("backlog", [])
	var has_history := not entries.is_empty() or not Backlog.marks_from(backlog).is_empty()
	$OpenBacklog.disabled = blocked or not has_history
	$"../Dialogue/QuickControls/Backlog".disabled = $OpenBacklog.disabled
	var module_owns_input: bool = _view._module_owns_input()
	$OpenSettings.disabled = in_module or _view._popup.point != null
	$OpenSettings.tooltip_text = "플레이가 끝나면 설정을 열 수 있습니다." if in_module else ""
	$ReturnToTitle.disabled = module_owns_input
	$ReturnToTitle.visible = not _view.title_requested.get_connections().is_empty()
	$"../MenuHint".tooltip_text = (
		"플레이가 끝나면 지난 대사·설정·타이틀 복귀를 사용할 수 있습니다." if module_owns_input else ""
	)
	var slots_enabled: bool = not blocked and _view._slots_available()
	$OpenSlots.disabled = not slots_enabled
	$QuickLoad.disabled = not slots_enabled
	$"../Dialogue".enable_quick_controls(slots_enabled)
	var can_save: bool = (
		slots_enabled
		and not (_view._history.current.is_empty() or _view._history.current.has("module"))
	)
	var playing: bool = in_module and _view._module_call.can_play()
	if in_module:
		can_save = slots_enabled and playing and _view._module_call.save_allowed
	# 저장판이 없는 대역은 기존처럼 저장 요청을 받아 거절 이유를 표시한다.
	var legacy_request: bool = playing and _view._module_call.entry.is_empty()
	$"../Slots".set_save_enabled(can_save or (slots_enabled and legacy_request))
	$"../Dialogue/QuickControls/Save".disabled = not can_save
	$"../Dialogue/QuickControls/Save".tooltip_text = (
		"빠른 저장 (F5)" if can_save else _view._save_block_reason()
	)
	for group: Control in [self, $"../Dialogue/QuickControls"]:
		var focus_allowed := not module_owns_input or group == self
		for child: Node in group.get_children():
			if not child is Button:
				continue
			var button := child as Button
			var can_focus := focus_allowed or button == _quick_menu
			button.focus_mode = (
				Control.FOCUS_ALL if can_focus and not button.disabled else Control.FOCUS_NONE
			)
	$"../Slots".set_special_load_allowed(not module_owns_input)
