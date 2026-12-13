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
const REGRESSION_DETAILS := {
	"시연수문": ["수문 앞", "시연수문방향", "작은 손잡이 아래의 왼쪽 화살표"],
	"시험문앞": ["두 번 울리는 문 앞", "시험반동", "메아리가 울릴 때 떨어진 종이"],
}
const REPEAT_HINT := "↑ ↓ 방향키로 선택 · Enter로 확정"

var characters: Dictionary
var playback_blocked := false
var instant_text: bool:
	get:
		return _settings.instant_text
	set(value):
		_settings.instant_text = value

var _settings: Playback.Settings
var _read_history: Playback
var _line_key: String
var _revealed := 0.0
var _visible_time := 0.0
var _last_click_frame := -1
var _skip_unread := false
var _choices: VBoxContainer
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
	$Options.resized.connect(_position_regression)
	$Options.visibility_changed.connect(_position_regression)
	_regression.visibility_changed.connect(
		func() -> void:
			regression_visibility_changed.emit(
				_regression_is_failure and _regression.is_visible_in_tree()
			)
	)
	_choose_again.pressed.connect(
		func() -> void: _choose_again.get_node(_choose_again.focus_neighbor_bottom).grab_focus()
	)
	_repeat_hint.focus_entered.connect(func() -> void: _repeat_hint.text = "›  " + tr(REPEAT_HINT))
	_repeat_hint.focus_exited.connect(func() -> void: _repeat_hint.text = tr(REPEAT_HINT))
	_repeat_hint.text = tr(REPEAT_HINT)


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
	_auto.set_pressed_no_signal(_settings.auto_advance)
	_skip_mode.select(_settings.skip_mode)
	var paused := _skip.disabled
	_auto.text = "자동 · " + ("대기" if paused and _settings.auto_advance else _toggle_text(_auto))
	_skip.text = "스킵 · " + ("미독 정지" if _skip_unread else _toggle_text(_skip))
	if _settings.instant_text and $Line.visible:
		_reveal_all()


func set_playback_available(available: bool) -> void:
	for button in [_skip, _auto, _skip_mode]:
		button.disabled = not available
		button.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	sync_playback_controls()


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
	_body.text = Format.render(tr(_line_key), line.get("substitutions", {}))
	_skip_unread = false
	_revealed = 0.0
	_visible_time = 0.0
	var show_all: bool = instant_text or line.get("restored", false)
	_body.visible_characters = -1 if show_all else 0
	_advance.text = "펼치기" if not show_all else "계속 ▸"
	$Line.show()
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
		_on_advance()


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
	_regression.hide()
	_hide_investigation_summary()


func _hide_investigation_summary() -> void:
	_investigation_summary.hide()
	if _summary_tween != null:
		_summary_tween.kill()
		_summary_tween = null


func present_regression(checkpoint: String, clues: Dictionary, previous_options: Array) -> void:
	_before_regression = previous_options
	var details: Array = REGRESSION_DETAILS.get(checkpoint, [])
	var destination := checkpoint if details.is_empty() else str(details[0])
	var memory := PackedStringArray()
	if details.is_empty():
		for id: String in clues:
			memory.append(tr(id))
	elif clues.has(details[1]):
		memory.append(tr(details[2]))
	_show_regression(
		"선택 실패   ·   %s에 돌아왔다" % tr(destination),
		"없음" if memory.is_empty() else ", ".join(memory),
		true
	)


func restore_progress_notice(current: Dictionary, program: Dictionary, clues: Dictionary) -> void:
	clear_progress_notice()
	var id: Variant = current.get("current_checkpoint")
	if (
		not id is String
		or current["event"]["op"] != "선택"
		or not current["checkpoint_refs"].has(id)
		or not Runner._matches_checkpoint(program["scenes"], current["cursor"], id)
	):
		return
	var details: Array = REGRESSION_DETAILS.get(id, [])
	if not details.is_empty() and clues.has(details[1]):
		_show_regression("복귀점   ·   %s" % tr(details[0]), tr(details[2]), false)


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
	_position_regression()
	_regression.show()
	if is_failure:
		_regression_cue = create_tween()
		_regression_cue.tween_property(heading, "self_modulate:a", 1.0, 0.25)


func _position_regression() -> void:
	var bottom: float = $Options.position.y - size.y - 8.0 if $Options.visible else -175.0
	_regression.offset_top = bottom
	_regression.offset_bottom = bottom


func run_options(options: Array) -> int:
	_skip.set_pressed_no_signal(false)
	_skip_unread = false
	set_playback_available(false)
	var choices := VBoxContainer.new()
	$Options/Margin.add_child(choices)
	_choices = choices
	var returned := _regression.visible
	_choice_index = -1 if returned else 0
	var next_choice: Button
	for index in range(options.size()):
		var button := Button.new()
		var text := tr(options[index])
		button.text = Format.render(text, Format.capture(text, characters, tr))
		if returned:
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.clip_text = true
		button.focus_entered.connect(func() -> void: _choice_index = index)
		button.pressed.connect(_finish_options.bind(index, choices))
		choices.add_child(button)
		if returned and _regression_is_failure and options[index] not in _before_regression:
			_mark_new_choice(button)
			if next_choice == null:
				next_choice = button
	$Options.show()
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


func _mark_new_choice(button: Button) -> void:
	var badge := Label.new()
	badge.text = "새 선택"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_constant_override("outline_size", 4)
	badge.add_theme_color_override("font_outline_color", Color.BLACK)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(badge)
	badge.anchor_top = 0.5
	badge.anchor_bottom = 0.5
	badge.offset_top = -12.0
	badge.offset_bottom = 12.0
	badge.offset_left = 8.0
	badge.offset_right = 72.0
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		var style: StyleBox = button.get_theme_stylebox(state).duplicate()
		style.set_content_margin(SIDE_LEFT, badge.offset_right + 8.0)
		button.add_theme_stylebox_override(state, style)


func cancel_options() -> void:
	if _choices != null:
		_finish_options(-1, _choices)


func _finish_options(index: int, choices: VBoxContainer) -> void:
	if choices != _choices:
		return
	if index >= 0 and (playback_blocked or not $Options.is_visible_in_tree()):
		return
	_choices = null
	_regression.hide()
	_hide_investigation_summary()
	$Options.hide()
	choices.get_parent().remove_child(choices)
	choices.queue_free()
	option_confirmed.emit(index)
