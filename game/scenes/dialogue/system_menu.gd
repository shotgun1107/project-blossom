extends Control

const Wall = preload("res://scenes/dialogue/wall.gd")
const Tokens = preload("res://scenes/common/blossom_theme.gd")
const UI_THEME = preload("res://scenes/common/blossom_theme.tres")
const Backlog = preload("res://scenes/dialogue/backlog.gd")
const Entry = preload("res://scenes/dialogue/pause_entry.gd")
const DEBUG_UI := "blossom/debug_ui"


# 보드는 대화 뷰를 정지시키고 독점 창은 입력을 따로 받으므로 각 화면에서 취소한다.
class PadBack:
	extends Node

	var close_page: Callable

	static func attach(page: Node, close: Callable) -> void:
		var handler := PadBack.new()
		handler.close_page = close
		page.add_child(handler)

	func _input(event: InputEvent) -> void:
		if not event is InputEventJoypadButton or event.button_index != JOY_BUTTON_B:
			return
		if not event.pressed or not get_parent().visible:
			return
		var modal := get_viewport().get_last_exclusive_window()
		if modal != null and modal != get_window():
			return
		get_viewport().set_input_as_handled()
		close_page.call()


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
	PadBack.attach(_view._board, _view._board.close)
	PadBack.attach($"../Backlog", _view._close_backlog)
	for window: Window in [$"../Slots", $"../Settings", _view._confirm]:
		PadBack.attach(window, window.close_requested.emit)
	$"../MenuHint".visible = OS.is_debug_build() and ProjectSettings.get_setting(DEBUG_UI, false)
	$"../SystemShade".color = Color(Tokens.INK, .22)
	for button: Button in _main:
		Entry.attach(button)
	for button: Button in _main + _extra:
		button.gui_input.connect(_pad_accept.bind(button))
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
	_layout.call_deferred()
	$QuickSave.pressed.connect(
		func() -> void:
			close()
			_view._quick_save()
	)
	$OpenSlots.pressed.connect(_open_slots.bind(false))
	$Write.pressed.connect(_open_slots.bind(true))
	_quick_menu.pressed.connect(open)
	$"../Dialogue/QuickControls/Backlog".pressed.connect(_view._open_backlog)
	get_node("Resume").pressed.connect(close)
	get_node("Quit").pressed.connect(_view.request_quit)
	get_node("QuickLoad").pressed.connect(
		func() -> void:
			close()
			_view._quick_load()
	)


func _pad_accept(event: InputEvent, button: Button) -> void:
	# ui_accept에 패드가 없는 환경에서도 초점을 가진 명령만 실행한다.
	if not event is InputEventJoypadButton or event.button_index != JOY_BUTTON_A:
		return
	if event.is_action(&"ui_accept") or button.disabled or not button.has_focus():
		return
	button.accept_event()
	if event.pressed:
		if button.toggle_mode:
			button.button_pressed = not button.button_pressed
		button.pressed.emit()


func _open_slots(saving: bool) -> void:
	enter_page()
	$"../Slots".open(saving)


func _style_quick(button: Button) -> void:
	button.gui_input.connect(_pad_accept.bind(button))
	button.theme_type_variation = &"MenuItem"
	button.add_theme_font_size_override("font_size", Wall.LABEL)
	button.draw.connect(_draw_command.bind(button))
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		var active: bool = button.toggle_mode and state in ["pressed", "hover_pressed"]
		var box := Tokens.box(Wall.CUE if active else Color.TRANSPARENT, Color.TRANSPARENT, 7, 4)
		box.content_margin_left += 17
		var color := Wall.DIM if state == "normal" else Wall.FOCUS
		if active:
			color = Wall.SHEET
		elif state == "disabled":
			color = Wall.OFF
		elif state == "focus":
			box.border_width_bottom = 2
			box.border_color = Wall.CUE
		button.add_theme_color_override("font_" + state + "_color", color)
		button.add_theme_stylebox_override(state, box)


func _draw_command(button: Button) -> void:
	var origin := Vector2(7, button.size.y / 2 - 5)
	var color := Wall.DIM if not button.disabled else Wall.OFF
	if button.button_pressed:
		color = Wall.SHEET
	elif button.has_focus() or button.is_hovered():
		color = Wall.FOCUS
	button.draw_set_transform(origin)
	match button.name:
		&"OpenBoard":
			button.draw_rect(Rect2(0, 2, 4, 4), color, false)
			button.draw_rect(Rect2(6, 5, 4, 4), color, false)
			button.draw_line(Vector2(4, 4), Vector2(6, 7), color)
		&"Backlog":
			button.draw_polyline(
				[
					Vector2(1, 1),
					Vector2(9, 1),
					Vector2(9, 7),
					Vector2(4, 7),
					Vector2(1, 9),
					Vector2(1, 1)
				],
				color,
				1,
				true
			)
			button.draw_line(Vector2(3, 4), Vector2(7, 4), color)
		&"Auto", &"Skip":
			var count := 2 if button.name == &"Skip" else 1
			for i in count:
				var x := 1 + i * 5
				button.draw_polyline(
					[Vector2(x, 1), Vector2(x + 8.0 / count, 5), Vector2(x, 9), Vector2(x, 1)],
					color,
					1,
					true
				)
		&"Menu":
			button.draw_line(Vector2(-9, 0), Vector2(-9, 10), Color(Wall.DIM, .48))
			for y in [3, 7]:
				button.draw_line(Vector2(0, y), Vector2(10, y), color)
	button.draw_set_transform(Vector2.ZERO)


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
	# 엔딩 복귀 시 Ending._sync가 다시 표시하는 이전 명령은 하단에서 제외한다.
	for action in ["Save", "Write", "Read", "Preferences"]:
		_quick.get_node(action).hide()
	var left := [_quick.get_node("OpenBoard"), _quick.get_node("Backlog")]
	var right := [_play.get_node("Auto"), _play.get_node("Skip"), _quick_menu]
	var margin := size.x * Wall.SIDE - 7
	var width_available := maxf(1, size.x - 2 * margin)
	var total := 32.0
	for button: Button in left + right:
		if button.visible:
			button.size = Vector2(button.get_combined_minimum_size().x, 33)
			total += button.size.x + 8
	var zoom := minf(1.75 if tall else 1.0, width_available / total)
	_place_group(left, 0)
	right.reverse()
	_place_group(right, width_available / zoom, true)
	for bar: Control in [_play, _quick]:
		bar.scale = Vector2.ONE * zoom
		bar.position = Vector2(margin, size.y - 35 * zoom)
	queue_redraw()


func _place_group(buttons: Array, edge: float, from_right := false) -> void:
	for button: Button in buttons:
		if button.visible:
			button.position = Vector2(edge - button.size.x if from_right else edge, 0)
			edge += (button.size.x + 8) * (-1 if from_right else 1)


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
	if not event.is_pressed() or _view._popup.point != null:
		return
	if not _view.get_node("Dialogue").visible or _view._confirm.visible:
		return
	if event is InputEventJoypadButton:
		if visible and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
			get_viewport().set_input_as_handled()
			close()
		elif event.button_index == JOY_BUTTON_START and not _view._module_owns_input():
			get_viewport().set_input_as_handled()
			open()
		return
	if not event is InputEventMouseButton:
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
		item.focus_neighbor_left = item.focus_previous if item in _extra else NodePath(".")
		item.focus_neighbor_right = item.focus_next if item in _extra else NodePath(".")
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
	$QuickSave.tooltip_text = ("빠른 저장 (F5)" if can_save else _view._save_block_reason())
	$QuickSave.disabled = not can_save
	$Write.disabled = not can_save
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
