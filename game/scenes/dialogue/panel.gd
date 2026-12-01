extends "res://scenes/dialogue/part.gd"

signal line_confirmed
signal option_confirmed(index: int)

@export_range(5.0, 100.0) var characters_per_second := 30.0
@export var instant_text := false

var _revealed := 0.0
var _last_click_frame := -1
var _choices: VBoxContainer

@onready var _speaker: Label = $Line/Margin/Text/Speaker
@onready var _body: Label = $Line/Margin/Text/Body
@onready var _advance: Button = $Line/Margin/Text/Advance


func _ready() -> void:
	set_process(false)
	_advance.pressed.connect(_on_advance)
	$Line.gui_input.connect(_on_line_input)


func run_line(line: Dictionary) -> void:
	var name_key: String = line["name_key"]
	_speaker.visible = not name_key.is_empty()
	_speaker.text = tr(name_key) if _speaker.visible else ""
	var text := tr(line["글"])
	var substitutions: Dictionary = line.get("substitutions", {})
	_body.text = text if substitutions.is_empty() else String(text).format(substitutions)
	_revealed = 0.0
	var show_all: bool = instant_text or line.get("restored", false)
	_body.visible_characters = -1 if show_all else 0
	$Line.show()
	_advance.grab_focus()
	set_process(not show_all)
	await line_confirmed


func _process(delta: float) -> void:
	_revealed += characters_per_second * delta
	if _revealed >= _body.get_total_character_count():
		_reveal_all()
	else:
		_body.visible_characters = int(_revealed)


func _on_line_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_on_advance()


func _on_advance() -> void:
	var frame := Engine.get_process_frames()
	if not $Line.is_visible_in_tree() or frame == _last_click_frame:
		return
	_last_click_frame = frame
	if _body.visible_characters != -1:
		_reveal_all()
		return
	$Line.hide()
	line_confirmed.emit()


func cancel_line() -> void:
	_last_click_frame = Engine.get_process_frames()
	if $Line.visible:
		$Line.hide()
		set_process(false)
		line_confirmed.emit()


func focus_current() -> bool:
	if $Line.visible:
		_advance.grab_focus()
	elif _choices != null:
		_choices.get_child(0).grab_focus()
	else:
		return false
	return true


func _reveal_all() -> void:
	_body.visible_characters = -1
	set_process(false)


func run_options(options: Array) -> int:
	var choices := VBoxContainer.new()
	$Options/Margin.add_child(choices)
	_choices = choices
	for index in range(options.size()):
		var button := Button.new()
		button.text = tr(options[index])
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
	if choices != _choices or (index >= 0 and not $Options.is_visible_in_tree()):
		return
	_choices = null
	$Options.hide()
	choices.get_parent().remove_child(choices)
	choices.queue_free()
	option_confirmed.emit(index)
