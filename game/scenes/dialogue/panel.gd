extends "res://scenes/dialogue/part.gd"

signal line_confirmed
signal option_confirmed(index: int)
signal quick_save_requested
signal quick_load_requested
signal setting_changed(key: String, value: Variant)

const Format = preload("res://dialogue/format.gd")
const Playback = preload("res://dialogue/playback.gd")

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

@onready var _speaker: Label = $Line/Margin/Text/Speaker
@onready var _body: Label = $Line/Margin/Text/Body
@onready var _advance: Button = $Line/Margin/Text/Advance
@onready var _skip: Button = $PlaybackControls/Skip
@onready var _auto: Button = $PlaybackControls/Auto
@onready var _skip_mode: OptionButton = $PlaybackControls/SkipMode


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
	line_confirmed.emit()


func focus_current() -> bool:
	if $Line.visible:
		_advance.grab_focus()
	elif _choices != null:
		_choices.get_child(_choice_index).grab_focus()
	else:
		return false
	return true


func _reveal_all() -> void:
	_body.visible_characters = -1
	_advance.text = "계속 ▸"


func run_options(options: Array) -> int:
	_skip.set_pressed_no_signal(false)
	_skip_unread = false
	set_playback_available(false)
	var choices := VBoxContainer.new()
	$Options/Margin.add_child(choices)
	_choices = choices
	_choice_index = 0
	for index in range(options.size()):
		var button := Button.new()
		var text := tr(options[index])
		button.text = Format.render(text, Format.capture(text, characters, tr))
		button.focus_entered.connect(func() -> void: _choice_index = index)
		button.pressed.connect(_finish_options.bind(index, choices))
		choices.add_child(button)
	$Options.show()
	choices.get_child(0).grab_focus()
	var index: int = await option_confirmed
	return index


func cancel_options() -> void:
	if _choices != null:
		_finish_options(-1, _choices)


func _finish_options(index: int, choices: VBoxContainer) -> void:
	if choices != _choices:
		return
	if index >= 0 and (playback_blocked or not $Options.is_visible_in_tree()):
		return
	_choices = null
	$Options.hide()
	choices.get_parent().remove_child(choices)
	choices.queue_free()
	option_confirmed.emit(index)
