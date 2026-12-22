extends "res://scenes/dialogue/part.gd"

signal line_confirmed
signal option_confirmed(index: int)
signal quick_save_requested
signal quick_load_requested
signal setting_changed(key: String, value: Variant)
signal regression_visibility_changed(shown: bool)

const Format = preload("res://dialogue/format.gd")
const Playback = preload("res://dialogue/playback.gd")
const Runner = preload("res://dialogue/runner.gd")
const Progress = preload("res://scenes/dialogue/view.progress.gd")
const Tokens = preload("res://scenes/common/blossom_theme.gd")
const Replies = preload("res://scenes/dialogue/replies.gd")
const Wall = preload("res://scenes/dialogue/wall.gd")
const CHOICE_TOP := 0.6
const CHOICE_SPLIT := 0.365
const DEMO_MEMORY := {"시연수문": "시연수문방향", "시연강호대응": "시연강공박자"}
const REPEAT_HINT := "↑ ↓ 방향키로 선택 · Enter로 확정"

var characters: Dictionary
var playback_blocked := false
var instant_text: bool:
	get:
		return _settings.instant_text
	set(value):
		_settings.instant_text = value

var _kit: Tokens = preload("res://scenes/common/blossom_theme.tres")
var _art_only := false
var _settings: Playback.Settings
var _read_history: Playback
var _line_key: String
var _revealed := 0.0
var _visible_time := 0.0
var _last_click_frame := -1
var _skip_unread := false
var _choices: VBoxContainer
var _options: ScrollContainer
var _context_panel: ScrollContainer
var _choice_question: Label
var _choice_range := Label.new()
var _return_range := Label.new()
var _choice_previous: Label
var _choice_index := 0
var _before_regression: Array
var _regression_is_failure := false
var _regression_cue: Tween
var _summary_tween: Tween

@onready var _speaker: Label = $Line/Margin/Text/Speaker
@onready var _body: Label = $Line/Margin/Text/Body
@onready var _advance: Button = $Line/Margin/Text/Advance
@onready var _skip: Button = $PlaybackControls/Skip
@onready var _auto: Button = $PlaybackControls/Auto
@onready var _skip_mode: OptionButton = $PlaybackControls/SkipMode
@onready var _regression: PanelContainer = $Regression
@onready var _choose_again: Button = $Regression/Details/ChooseAgain
@onready var _repeat_hint: Label = $Regression/Details/RepeatHint
@onready var _investigation_summary: Label = $InvestigationSummary


func _ready() -> void:
	set_process(false)
	_advance.pressed.connect(_on_advance)
	_skip.toggled.connect(_on_skip_toggled)
	_auto.toggled.connect(
		func(enabled: bool) -> void: setting_changed.emit("auto_advance", enabled)
	)
	_skip_mode.item_selected.connect(
		func(index: int) -> void: setting_changed.emit("skip_mode", index)
	)
	$Line.gui_input.connect(_on_line_input)
	$QuickControls/Save.pressed.connect(quick_save_requested.emit)
	$QuickControls/Load.pressed.connect(quick_load_requested.emit)
	_build_choice_layout()
	$"../Settings".ready.connect(_bind_reading)
	$Line.visibility_changed.connect(_update_shade)
	$Line.resized.connect(_update_shade)
	_options.resized.connect(_update_shade)
	_context_panel.resized.connect(_update_shade)
	_options.visibility_changed.connect(_update_shade)
	_regression.resized.connect(_update_shade, CONNECT_DEFERRED)
	_regression.visibility_changed.connect(_update_shade)
	_regression.visibility_changed.connect(
		func() -> void: regression_visibility_changed.emit(_regression.is_visible_in_tree())
	)
	_choose_again.pressed.connect(
		func() -> void: _choose_again.get_node(_choose_again.focus_neighbor_bottom).grab_focus()
	)
	_repeat_hint.focus_entered.connect(func() -> void: _repeat_hint.text = "›  " + tr(REPEAT_HINT))
	_repeat_hint.focus_exited.connect(func() -> void: _repeat_hint.text = tr(REPEAT_HINT))
	_repeat_hint.text = tr(REPEAT_HINT)
	_style_notices()


func _style_notices() -> void:
	var heading: Label = $Regression/Details/Destination
	var memory: Label = $Regression/Details/Memory
	for label: Label in [heading, memory, _repeat_hint, _investigation_summary]:
		label.add_theme_color_override("font_color", Tokens.TEXT)
		label.add_theme_color_override("font_outline_color", Tokens.INK)
		label.add_theme_constant_override("outline_size", 3)
		label.add_theme_font_size_override("font_size", Tokens.COMMAND)
	for label: Label in [heading, _investigation_summary]:
		label.add_theme_font_override("font", _kit.voice)
		label.add_theme_font_size_override("font_size", Tokens.SPEECH)
	heading.add_theme_color_override("font_color", Wall.INK_NAME)
	memory.add_theme_color_override("font_color", Wall.DIM)
	_repeat_hint.add_theme_font_size_override("font_size", Tokens.LABEL)
	_repeat_hint.add_theme_color_override("font_color", Tokens.MUTED)
	_repeat_hint.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_repeat_hint.focus_entered.connect(
		_repeat_hint.add_theme_color_override.bind("font_color", Tokens.ACCENT)
	)
	_repeat_hint.focus_exited.connect(
		_repeat_hint.add_theme_color_override.bind("font_color", Tokens.MUTED)
	)
	preload("res://scenes/title/pen.gd").attach(_choose_again)
	_choose_again.custom_minimum_size = _choose_again.get_child(0).get_minimum_size()
	_choose_again.focus_entered.connect(_clear_answer_marker)
	_repeat_hint.focus_entered.connect(_clear_answer_marker)


func _clear_answer_marker() -> void:
	var replies := _choices as Replies
	if replies == null or replies._index < 0:
		return
	var row := replies.rows[replies._index]
	row.current = false
	row.queue_redraw()
	replies._index = -1
	replies._dial.hide()


func _bind_reading() -> void:
	# 설정 화면이 공용 크기와 동작 줄이기를 적용한 뒤 대화판 전용 치수로 맞춘다.
	_kit.changed.connect(_fit_reading)
	$Line.visibility_changed.connect(_fit_reading)
	_options.visibility_changed.connect(_fit_reading)
	get_parent().resized.connect(_fit_reading, CONNECT_DEFERRED)


func _fit_reading() -> void:
	if not $Line.visible and not _options.visible:
		return
	var base := 36 if size.x <= 1.2 * size.y else Wall.WORDS
	var speech: Control = $Line/Margin/Text
	speech.em = roundi(base * 1.15) if get_parent()._system_settings.large else base
	$Line.offset_bottom = -Wall.toolbar(size) - roundi(Wall.GAP * speech.em)
	$Line.offset_top = $Line.offset_bottom
	_update_shade()
	if _choices is Replies:
		var count := _choices.get_child_count()
		_layout_replies(count)
		if _regression.visible:
			return
		# 여섯 갈래까지 있는 견본에서도 인물을 가리지 않고 각 답을 누를 수 있게 한다.
		# 문맥을 함께 보일 때는 긴 답이 두 줄이 되는 여유를 남긴다.
		var room := (_options.get_rect().end.y - _choice_min_top(count)) / (2.4 * maxi(count, 1))
		for row: Control in _choices.rows:
			row.em = clampi(floori(room), Tokens.DETAIL, speech.em)


func _update_shade() -> void:
	var wall: Wall = $Shade
	wall.visible = $Line.visible or _options.visible
	wall.em = $Line/Margin/Text.em
	var top: float = $Line.position.y if $Line.visible else _options.position.y
	if not $Line.visible:
		if _context_panel.visible:
			top = minf(top, _context_panel.position.y)
		wall.source = -1
	if _regression.visible and wall.visible:
		_position_regression(top, wall.em)
		top = _regression.position.y
	# 대사에는 이미 윗여백이 있다. 안내나 선택이 첫 줄이면 판에서 한 번만 더한다.
	if _regression.visible or not $Line.visible:
		top -= roundi(Wall.LEAD * wall.em)
	wall.offset_top = top - size.y
	wall.queue_redraw()


func _input(event: InputEvent) -> void:
	if playback_blocked or (not $Line.visible and not _options.visible):
		return
	var view: Control = get_parent()
	if not _art_only and (not is_visible_in_tree() or view._module_owns_input()):
		return
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	var toggle: bool = key and key.keycode == KEY_H and not key.get_modifiers_mask()
	if _art_only:
		get_viewport().set_input_as_handled()
		if not (
			toggle
			or event.is_action_pressed("ui_accept")
			or event.is_action_pressed("ui_cancel")
			or (click and click.pressed)
		):
			return
	elif not toggle:
		return
	if event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		_art_only = not _art_only
		visible = not _art_only
		if visible:
			focus_current()


func _unhandled_input(event: InputEvent) -> void:
	if not $Line.is_visible_in_tree() or playback_blocked or get_parent()._module_call != null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		_advance.pressed.emit()


func configure_playback(settings: Playback.Settings, read_history: Playback) -> void:
	_settings = settings
	_read_history = read_history


func enable_quick_controls(enabled: bool) -> void:
	$QuickControls/Save.disabled = not enabled
	$QuickControls/Load.disabled = not enabled


func stop_playback() -> void:
	_skip.set_pressed_no_signal(false)
	_auto.set_pressed_no_signal(false)
	_settings.auto_advance = false
	_skip_unread = false
	sync_playback_controls()


func sync_playback_controls() -> void:
	_auto.set_pressed_no_signal(_settings.auto_advance and not _auto.disabled)
	_skip_mode.select(_settings.skip_mode)
	var paused := _skip.disabled
	_auto.text = "자동"
	_auto.tooltip_text = "대기" if paused and _settings.auto_advance else _toggle_text(_auto)
	_skip.text = "넘기기"
	_skip.tooltip_text = "미독 정지" if _skip_unread else _toggle_text(_skip)
	if _settings.instant_text and $Line.visible:
		_reveal_all()


func set_playback_available(available: bool) -> void:
	for button in [_skip, _auto, _skip_mode]:
		button.disabled = not available
		button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	_link_quick_controls(available)
	sync_playback_controls()


func _link_quick_controls(available: bool) -> void:
	var row := [$QuickControls/Backlog, _auto, _skip, $QuickControls/Menu]
	if $QuickControls/OpenBoard.visible:
		row.push_front($QuickControls/OpenBoard)
	_advance.focus_neighbor_bottom = _advance.get_path_to(row.front())
	_advance.focus_next = _advance.focus_neighbor_bottom
	_advance.focus_previous = _advance.get_path_to(row.back())
	for index in row.size():
		var button: Button = row[index]
		var previous: Button = row[index - 1]
		var following: Button = row[(index + 1) % row.size()]
		button.focus_neighbor_left = button.get_path_to(previous) if available else NodePath()
		button.focus_neighbor_right = button.get_path_to(following) if available else NodePath()
		button.focus_neighbor_top = button.get_path_to(_advance) if $Line.visible else NodePath()
		button.focus_previous = (
			button.focus_neighbor_left if index > 0 else button.focus_neighbor_top
		)
		button.focus_next = (
			button.focus_neighbor_right if index + 1 < row.size() else button.focus_neighbor_top
		)


func _on_skip_toggled(_enabled: bool) -> void:
	_skip_unread = false
	sync_playback_controls()


func _toggle_text(button: Button) -> String:
	return "켜짐" if button.button_pressed else "꺼짐"


func run_line(line: Dictionary) -> void:
	var name_key: String = line["name_key"]
	_speaker.visible = not name_key.is_empty()
	_speaker.text = tr(name_key) if _speaker.visible else ""
	_line_key = line["글"]
	$Line/Margin/Text.present(
		Format.render(tr(_line_key), line.get("substitutions", {})), _speaker.text
	)
	_skip_unread = false
	_revealed = 0.0
	_visible_time = 0.0
	var show_all: bool = instant_text or line.get("restored", false)
	_body.visible_characters = -1 if show_all else 0
	_advance.text = "펼치기" if not show_all else "계속 ▸"
	$Line.show()
	if _speaker.visible:
		$Shade.source = $"../Stage".speaker_position(line.get("인물"))
	else:
		$Shade.source = -1
	$Line/Margin/Text.queue_redraw()
	set_playback_available(true)
	_advance.grab_focus()
	set_process(true)
	await line_confirmed


func _process(delta: float) -> void:
	if (
		playback_blocked
		or not $Line.is_visible_in_tree()
		or _last_click_frame == Engine.get_process_frames()
	):
		return
	if _skip.button_pressed:
		if _read_history.has_read(_line_key) or _settings.skip_mode == Playback.SkipMode.ALL_LINES:
			_finish_line(false)
			return
		_skip.set_pressed_no_signal(false)
		_skip_unread = true
		sync_playback_controls()
	if _body.visible_characters != -1:
		_revealed += _settings.characters_per_second * delta
		if _revealed >= _body.get_total_character_count():
			_reveal_all()
		else:
			_body.visible_characters = int(_revealed)
		return
	_visible_time += delta
	if _settings.auto_advance and _visible_time >= _settings.auto_delay:
		_finish_line(true)


func _on_line_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_advance.pressed.emit()


func _on_advance() -> void:
	var frame := Engine.get_process_frames()
	if playback_blocked or not $Line.is_visible_in_tree() or frame == _last_click_frame:
		return
	_last_click_frame = frame
	if _body.visible_characters != -1:
		_reveal_all()
		return
	_skip_unread = false
	_finish_line(true)


func reset_line_input() -> void:
	_last_click_frame = -1


func cancel_line() -> void:
	_last_click_frame = Engine.get_process_frames()
	if $Line.visible:
		_finish_line(false)


func _finish_line(confirmed: bool) -> void:
	_last_click_frame = Engine.get_process_frames()
	$Line.hide()
	set_playback_available(false)
	set_process(false)
	if confirmed:
		_read_history.confirm(_line_key)
	_regression.hide()
	line_confirmed.emit()


func focus_current() -> bool:
	if $Line.visible:
		_advance.grab_focus()
	elif _choices != null:
		if _choice_index == -1:
			var notice_focus: Control = _choose_again if _choose_again.visible else _repeat_hint
			notice_focus.grab_focus()
		else:
			_choices.get_child(_choice_index).grab_focus()
	else:
		return false
	return true


func _reveal_all() -> void:
	_body.visible_characters = -1
	_advance.text = "계속 ▸"
	$Line/Margin/Text.queue_redraw()


func show_investigation_summary(site: String, checked: Array[String]) -> void:
	_hide_investigation_summary()
	var names := PackedStringArray()
	for id in checked:
		names.append(tr(id))
	_investigation_summary.text = "%s · 조사 완료   ·   %s 확인" % [tr(site), ", ".join(names)]
	_investigation_summary.show()
	_summary_tween = create_tween()
	_summary_tween.tween_interval(2.5)
	_summary_tween.tween_callback(_investigation_summary.hide)


func clear_progress_notice() -> void:
	_return_range.hide()
	_regression.hide()
	_hide_investigation_summary()


func _hide_investigation_summary() -> void:
	_investigation_summary.hide()
	if _summary_tween != null:
		_summary_tween.kill()
		_summary_tween = null


func present_regression(current: Dictionary, clues: Dictionary, previous_options: Array) -> void:
	_before_regression = previous_options
	var checkpoint: String = current["current_checkpoint"]
	var keys := clues.keys()
	if DEMO_MEMORY.has(checkpoint):
		var key: String = DEMO_MEMORY[checkpoint]
		keys = [key] if clues.has(key) else []
	# 이 대기점에 보인 글 키만 기록한다. 이후 얻은 단서는 과거 안내에 덧붙이지 않는다.
	current["regression_notice"] = keys
	_show_regression("선택 실패   ·   %s에 돌아왔다" % tr(checkpoint), _memory_text(keys), true)


func _memory_text(keys: Array) -> String:
	var memory := PackedStringArray()
	for key: String in keys:
		memory.append(tr(key))
	return "없음" if memory.is_empty() else ", ".join(memory)


func restore_progress_notice(current: Dictionary, program: Dictionary, clues: Dictionary) -> void:
	clear_progress_notice()
	var id: Variant = current.get("current_checkpoint")
	if (
		not current.has("regression_notice")
		or not id is String
		or not current["checkpoint_refs"].has(id)
		or not Runner._matches_checkpoint(program["scenes"], current["cursor"], id)
	):
		return
	var saved: Array = current["regression_notice"]
	var keys := saved.filter(func(key: String) -> bool: return clues.has(key))
	if not saved.is_empty() and keys.is_empty():
		return
	_show_regression("복귀점   ·   %s" % tr(id), _memory_text(keys), false)


func _show_regression(destination: String, memory: String, is_failure: bool) -> void:
	_regression_is_failure = is_failure
	var heading: Label = $Regression/Details/Destination
	if _regression_cue != null:
		_regression_cue.kill()
		_regression_cue = null
	heading.text = destination
	heading.self_modulate.a = 0.3 if is_failure else 1.0
	$Regression/Details/Memory.text = "남은 기억   ·   %s" % memory
	_choose_again.hide()
	_repeat_hint.hide()
	_regression.show()
	if is_failure:
		_regression_cue = create_tween()
		_regression_cue.tween_property(heading, "self_modulate:a", 1.0, 0.25)


func _position_regression(bottom: float, em: int) -> void:
	if not $Line.visible and _choices is Replies and not _choices.rows.is_empty():
		em = _choices.rows[0].em
	var inset := roundi(Wall.COLUMN * em)
	_regression.set_anchor_and_offset(SIDE_LEFT, Wall.SIDE, inset)
	_regression.set_anchor_and_offset(SIDE_RIGHT, 1 - Wall.SIDE, -inset)
	_regression.offset_bottom = bottom - size.y
	_regression.offset_top = _regression.offset_bottom
	var align := HORIZONTAL_ALIGNMENT_RIGHT if _kit.right else HORIZONTAL_ALIGNMENT_LEFT
	for label: Label in [$Regression/Details/Destination, $Regression/Details/Memory, _repeat_hint]:
		label.horizontal_alignment = align
	_choose_again.size_flags_horizontal = SIZE_SHRINK_END if _kit.right else SIZE_SHRINK_BEGIN


func _build_choice_layout() -> void:
	var original: PanelContainer = $Options
	var style := StyleBoxEmpty.new()
	_options = _choice_scroll("Options", style)
	original.replace_by(_options)
	original.free()
	var option_margin: MarginContainer = $Options/Margin
	option_margin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	option_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_context_panel = _choice_scroll("ChoiceContext", style)
	add_child(_context_panel)
	_context_panel.set_anchor_and_offset(SIDE_LEFT, 0.0, Tokens.GUTTER)
	_context_panel.set_anchor_and_offset(SIDE_RIGHT, CHOICE_SPLIT, -Tokens.MD)
	_context_panel.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -Tokens.HUD_CLEARANCE)
	_context_panel.set_anchor_and_offset(SIDE_TOP, CHOICE_TOP, Tokens.MD)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Tokens.LG)
	_context_panel.add_child(margin)
	var text := VBoxContainer.new()
	margin.add_child(text)
	_choice_question = Label.new()
	_choice_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_question.theme_type_variation = &"ScreenHeading"
	_return_range.theme_type_variation = &"RecordMark"
	_return_range.hide()
	$Regression/Details.add_child(_return_range)
	_choice_range.theme_type_variation = &"RecordMark"
	_choice_range.hide()
	text.add_child(_choice_range)
	text.add_child(_choice_question)
	_choice_previous = Label.new()
	_choice_previous.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_choice_previous.theme_type_variation = &"RecordMark"
	text.add_child(_choice_previous)


func _choice_scroll(node_name: String, style: StyleBox) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_theme_stylebox_override("panel", style)
	scroll.hide()
	return scroll


func _layout_options(returned: bool) -> void:
	# 새 컨테이너는 오른쪽 앵커가 0이므로 왼쪽보다 먼저 확장한다.
	_options.set_anchor_and_offset(
		SIDE_RIGHT, 1 - Wall.SIDE if returned else 1.0, 0.0 if returned else -Tokens.GUTTER
	)
	_options.set_anchor_and_offset(SIDE_LEFT, Wall.SIDE if returned else CHOICE_SPLIT, 0.0)
	_options.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -Tokens.HUD_CLEARANCE)
	_options.set_anchor_and_offset(
		SIDE_TOP,
		1.0 if returned else CHOICE_TOP,
		-Tokens.CHOICE_RETURN_HEIGHT if returned else Tokens.MD
	)
	var margin: MarginContainer = $Options/Margin
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 0 if returned else 16)
	margin.add_theme_constant_override("margin_top", Tokens.XL if returned else Tokens.SM)
	margin.add_theme_constant_override("margin_bottom", Tokens.XL if returned else Tokens.SM)


func _show_choice_context() -> Dictionary:
	var view: Control = get_parent()
	var context := Progress.choice_context(view._history.current, view._program, view._clues, tr)
	_choice_question.text = context["question"]
	_choice_previous.text = context["previous"]
	_choice_previous.visible = not _choice_previous.text.is_empty()
	_context_panel.scroll_vertical = 0
	_context_panel.show()
	return context["badges"]


func _show_range(first: int, last: int, total: int) -> void:
	var indicator := _return_range if _regression.visible else _choice_range
	indicator.visible = total > 4 or first > 1 or last < total
	indicator.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT if _kit.right else HORIZONTAL_ALIGNMENT_LEFT
	)
	indicator.text = "%d–%d / %d%s" % [first, last, total, "  ↓" if last < total else ""]


func _choice_min_top(count: int) -> float:
	# 확대된 답을 줄이지 않고 줄바꿈으로 필요한 만큼만 판을 위로 늘린다.
	if count <= 4 and get_parent()._system_settings.large:
		return ceilf(Wall.LEAD * $Line/Margin/Text.em) + Tokens.MD
	return size.y * CHOICE_TOP


func _layout_replies(count: int) -> void:
	if _regression.visible:
		_options.offset_bottom = -Wall.toolbar(size)
		_options.set_anchor_and_offset(SIDE_TOP, 1.0, -Tokens.CHOICE_RETURN_HEIGHT)
		_choices.fit_window(_options, size.y * CHOICE_TOP)
		return
	# 별도 질문이 있는 견본 분기와 덱 선택은 기존 문맥도 함께 보여 준다.
	var context := count > 2 or _choice_question.text != tr("어떻게 할까요?")
	_context_panel.visible = context
	_context_panel.offset_bottom = -Wall.toolbar(size)
	if context:
		var edge := 1.0 - CHOICE_SPLIT if _kit.right else CHOICE_SPLIT
		_context_panel.set_anchor_and_offset(SIDE_LEFT, edge if _kit.right else 0.0, Tokens.GUTTER)
		_context_panel.set_anchor_and_offset(SIDE_RIGHT, 1.0 if _kit.right else edge, -Tokens.MD)
		_options.set_anchor_and_offset(SIDE_LEFT, 0.0 if _kit.right else edge, 0.0)
		_options.set_anchor_and_offset(SIDE_RIGHT, edge if _kit.right else 1.0, -Tokens.GUTTER)
		var align := HORIZONTAL_ALIGNMENT_RIGHT if _kit.right else HORIZONTAL_ALIGNMENT_LEFT
		_choice_question.horizontal_alignment = align
		_choice_previous.horizontal_alignment = align
		_options.set_anchor_and_offset(SIDE_TOP, CHOICE_TOP, Tokens.MD)
	else:
		var em: int = $Line/Margin/Text.em
		_options.set_anchor_and_offset(SIDE_LEFT, Wall.SIDE, 0)
		_options.set_anchor_and_offset(SIDE_RIGHT, 1 - Wall.SIDE, 0)
		_options.set_anchor_and_offset(
			SIDE_TOP, 1, -Wall.toolbar(size) - roundi((Wall.READING + Wall.GAP) * em)
		)
	_options.offset_bottom = -Wall.toolbar(size) - roundi(Wall.GAP * $Line/Margin/Text.em)
	for side in ["left", "right"]:
		$Options/Margin.add_theme_constant_override("margin_" + side, 16 if context else 0)
	$Options/Margin.add_theme_constant_override("margin_bottom", 0)
	$Options/Margin.add_theme_constant_override("margin_top", 0)
	_choices.fit_window(_options, _choice_min_top(count))


func run_options(options: Array) -> int:
	_skip.set_pressed_no_signal(false)
	_skip_unread = false
	set_playback_available(false)
	var choices := Replies.new()
	$Options/Margin.add_child(choices)
	_choices = choices
	_choice_range.hide()
	_return_range.hide()
	choices.page_changed.connect(_show_range)
	var returned := _regression.visible
	_layout_options(returned)
	var badges := {} if returned else _show_choice_context()
	if not returned:
		_layout_replies(options.size())
	_choice_index = -1 if returned else 0
	var next_choice: Button
	for index in range(options.size()):
		var button := Button.new()
		button.theme_type_variation = &"ChoiceItem"
		var text := tr(options[index])
		button.text = Format.render(text, Format.capture(text, characters, tr))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.clip_text = true
		button.focus_entered.connect(func() -> void: _choice_index = index)
		button.pressed.connect(_finish_options.bind(index, choices))
		choices.add_child(button)
		if index > 0:
			var previous: Button = choices.get_child(index - 1)
			previous.focus_neighbor_bottom = previous.get_path_to(button)
			button.focus_neighbor_top = button.get_path_to(previous)
		if not returned:
			var note: String = badges.get(options[index], "")
			choices.decorate(button, note)
			if (
				options[_choice_index] in Progress.SHOWCASE_ENDS
				and options[index] not in Progress.SHOWCASE_ENDS
			):
				_choice_index = index
		else:
			var fresh: bool = _regression_is_failure and options[index] not in _before_regression
			choices.decorate(button, tr("새 선택") if fresh else "")
			choices.rows[index].em = Tokens.COMMAND
			if fresh:
				button.get_child(0).add_theme_color_override("font_color", Wall.DIM)
				if next_choice == null:
					next_choice = button
	_options.scroll_vertical = 0
	_options.show()
	if not returned and not options.is_empty():
		choices.get_child(0).focus_neighbor_top = NodePath(".")
		choices.get_child(-1).focus_neighbor_bottom = NodePath(".")
	if returned:
		if next_choice == null:
			_repeat_hint.focus_neighbor_top = _repeat_hint.get_path_to(choices.get_child(-1))
			_repeat_hint.focus_neighbor_bottom = _repeat_hint.get_path_to(choices.get_child(0))
			_repeat_hint.focus_next = _repeat_hint.focus_neighbor_bottom
			_repeat_hint.show()
		else:
			_choose_again.focus_neighbor_bottom = _choose_again.get_path_to(next_choice)
			_choose_again.focus_next = _choose_again.focus_neighbor_bottom
			_choose_again.show()
	focus_current()
	var index: int = await option_confirmed
	return index


func cancel_options() -> void:
	if _choices != null:
		_finish_options(-1, _choices)


func _finish_options(index: int, choices: VBoxContainer) -> void:
	if choices != _choices:
		return
	if index >= 0 and (playback_blocked or not _options.is_visible_in_tree()):
		return
	_choices = null
	_return_range.hide()
	_regression.hide()
	_hide_investigation_summary()
	_options.hide()
	_context_panel.hide()
	choices.get_parent().remove_child(choices)
	choices.queue_free()
	option_confirmed.emit(index)
