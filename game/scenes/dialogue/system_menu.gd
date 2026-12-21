extends Control

const Tokens = preload("res://scenes/common/blossom_theme.gd")
const UI_THEME = preload("res://scenes/common/blossom_theme.tres")
const Backlog = preload("res://scenes/dialogue/backlog.gd")
const Entry = preload("res://scenes/dialogue/pause_entry.gd")
const DEBUG_UI := "blossom/debug_ui"

var _origin: Control
var _return_item: Button
var _kit: Tokens = UI_THEME

@onready var _quick: Control = $"../Dialogue/QuickControls"
@onready var _play: Control = $"../Dialogue/PlaybackControls"
@onready var _main := [$Resume, $Write, $OpenSlots, $OpenBacklog, $OpenSettings, $ReturnToTitle]
@onready var _extra := [$QuickSave, $QuickLoad, $Rewind, $Quit]

@onready var _view = get_parent()
@onready var _quick_menu: Button = $"../Dialogue/QuickControls/Menu"


func configure() -> void:
	theme = UI_THEME
	$"../MenuHint".visible = OS.is_debug_build() and ProjectSettings.get_setting(DEBUG_UI, false)
	$"../SystemShade".color = Color(Tokens.INK, .22)
	for button: Button in _main:
		Entry.attach(button)
	for button: Button in _main + _extra:
		button.theme_type_variation = &"FocusMenuItem"
		button.gui_input.connect(
			func(event: InputEvent) -> void:
				if event is InputEventMouseMotion and not button.disabled and not event.button_mask:
					button.grab_focus()
		)
	_kit.changed.connect(_layout)
	resized.connect(_layout)
	for bar: Control in [_play, _quick]:
		for button: Button in bar.get_children():
			_style_quick(button)
	_quick.get_node("OpenBoard").visibility_changed.connect(_layout)
	_quick.get_node("Save").visibility_changed.connect(_layout)
	_layout.call_deferred()
	$QuickSave.pressed.connect(
		func() -> void:
			close()
			_view._quick_save()
	)
	$OpenSlots.pressed.connect(_open_slots.bind(false))
	$Write.pressed.connect(_open_slots.bind(true))
	_quick.get_node("Write").pressed.connect(_open_slots.bind(true))
	_quick.get_node("Read").pressed.connect(_open_slots.bind(false))
	_quick.get_node("Preferences").pressed.connect(_view._open_settings)
	_quick_menu.pressed.connect(open)
	$"../Dialogue/QuickControls/Backlog".pressed.connect(_view._open_backlog)
	get_node("Resume").pressed.connect(close)
	get_node("Quit").pressed.connect(_view.request_quit)
	get_node("QuickLoad").pressed.connect(
		func() -> void:
			close()
			_view._quick_load()
	)


func _open_slots(saving: bool) -> void:
	enter_page()
	$"../Slots".open(saving)


func _style_quick(button: Button) -> void:
	button.theme_type_variation = &"MenuItem"
	button.add_theme_font_size_override("font_size", Tokens.DETAIL)
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		var box := Tokens.box(Color.TRANSPARENT, Color.TRANSPARENT, 9, 4)
		if state == "focus":
			box.border_width_bottom = 1
			box.border_color = Tokens.ACCENT
		button.add_theme_stylebox_override(state, box)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		button.add_theme_color_override("font_" + state + "_color", Tokens.ACCENT)


func _layout() -> void:
	var tall := size.x <= 1.2 * size.y
	var em := minf(size.x * .0538, size.y * .041) if tall else float(Tokens.ENTRY)
	var height := (2.8 if tall else 2.4) * em
	var width := 10.5 * em
	var inset := (.084 if tall else .108) * size.x
	var x := inset - em
	var y := size.y / 2 - _main.size() * height * .57
	for item: Button in _main:
		item.size = Vector2(width, height)
		item.position = Vector2(size.x - x - width if _kit.right else x, y)
		item.get_child(0).em = roundi(em)
		item.get_child(0).queue_redraw()
		y += item.size.y
	var edge := inset - 10
	var extras := _extra.duplicate()
	if _kit.right:
		extras.reverse()
	for item: Button in extras:
		if not item.visible:
			continue
		item.add_theme_font_size_override("font_size", 20 if tall else Tokens.DETAIL)
		item.reset_size()
		item.position = Vector2(size.x - edge - item.size.x if _kit.right else edge, size.y * .9)
		edge += item.size.x + Tokens.SM
	_quick.get_node("Read").visible = not tall
	_quick.get_node("Preferences").visible = not tall
	var items := [
		_quick.get_node("OpenBoard"),
		_quick.get_node("Backlog"),
		_play.get_node("Auto"),
		_play.get_node("Skip"),
		_quick.get_node("Save"),
		_quick.get_node("Write"),
		_quick.get_node("Read"),
		_quick.get_node("Preferences"),
		_quick_menu
	]
	var total := 0.0
	for button: Button in items:
		if button.visible:
			button.size = Vector2(button.get_combined_minimum_size().x, 33)
			button.position = Vector2(total, 0)
			total += button.size.x + 5
	var zoom := minf(1.75 if tall else 1.0, (size.x - 92) / maxf(1, total))
	var left := 46.0 if _kit.right else size.x - total * zoom - 46
	for bar: Control in [_play, _quick]:
		bar.scale = Vector2.ONE * zoom
		bar.position = Vector2(left, size.y - 41 * zoom)
	queue_redraw()


func _draw() -> void:
	var near := Color(Tokens.INK, .94)
	var far := Color(Tokens.INK, .04)
	var x := size.x if _kit.right else 0.0
	var end := size.x - x
	draw_polygon(
		[Vector2(x, 0), Vector2(end, 0), Vector2(end, size.y), Vector2(x, size.y)],
		[near, far, Color(Tokens.INK, .48), near]
	)


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or _view._popup.point != null:
		return
	if not _view.get_node("Dialogue").visible or _view._confirm.visible:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()
	elif event.button_index == MOUSE_BUTTON_WHEEL_UP and not visible and not $OpenBacklog.disabled:
		if not _view._module_owns_input() and not _view.get_node("Dialogue/Options").visible:
			get_viewport().set_input_as_handled()
			_view._open_backlog()


func open() -> void:
	if visible or _view._popup.point != null:
		return
	_origin = get_viewport().gui_get_focus_owner()
	$"../SystemShade".show()
	$"../Dialogue".modulate.a = 0
	_layout()
	show()
	_view._sync_menu_pause()
	# Tab과 방향키가 가려진 장면으로 빠지지 않게 활성 항목끼리 잇는다.
	var order := _main + _extra
	if _view._module_owns_input():
		order.erase($Rewind)
		order.insert(1, $Rewind)
	var items := order.filter(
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
	$"../Dialogue".modulate.a = 1
	_view._sync_menu_pause()
	if restore_focus:
		if _view._module_owns_input() and _view._module_call.scene is Control:
			_view._module_call.scene.grab_focus()
		elif is_instance_valid(_origin) and _origin != _quick_menu and _origin.is_visible_in_tree():
			_origin.grab_focus()
		else:
			$"../Dialogue".focus_current()
	_origin = null


func enter_page() -> void:
	# 모듈 조작 중에는 닫자마자 원래 모듈이 다음 입력을 받는다.
	if visible and not _view._module_owns_input():
		_return_item = get_viewport().gui_get_focus_owner() as Button
	close(false)


func leave_page() -> bool:
	if not is_instance_valid(_return_item):
		return false
	open()
	if not _return_item.disabled and _return_item.is_visible_in_tree():
		_return_item.grab_focus()
	_return_item = null
	return true


func forget_page() -> void:
	_return_item = null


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
	$ReturnToTitle.visible = (
		not module_owns_input and not _view.title_requested.get_connections().is_empty()
	)
	$QuickSave.visible = not module_owns_input
	$QuickLoad.visible = not module_owns_input
	_quick.get_node("Save").visible = not module_owns_input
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
	$QuickSave.disabled = not can_save
	$Write.disabled = not can_save
	_quick.get_node("Write").disabled = not can_save
	_quick.get_node("Read").disabled = not slots_enabled
	_quick.get_node("Preferences").disabled = $OpenSettings.disabled
	for group: Control in [self, $"../Dialogue/QuickControls"]:
		var focus_allowed := not module_owns_input or group == self
		for child: Node in group.get_children():
			if not child is Button:
				continue
			var button := child as Button
			var can_focus := focus_allowed or button == _quick_menu
			button.focus_mode = (
				Control.FOCUS_ALL
				if can_focus and button.visible and not button.disabled
				else Control.FOCUS_NONE
			)
	$"../Slots".set_special_load_allowed(not module_owns_input)
