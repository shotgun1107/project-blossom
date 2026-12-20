extends "res://scenes/common/kit/part.gd"

const Dial = preload("res://scenes/common/kit/dial.gd")

# 엔진은 본문 Label의 visible_characters로 출력량을 조절한다.
var copy := Label.new()
var speaker := "":
	set(value):
		speaker = value
		refresh()
var thought := false:
	set(value):
		thought = value
		refresh()
var history := ""
var answer := false
var current := false
var _needle := Dial.new()
var _name := TextParagraph.new()


func _init() -> void:
	em = T.SPEECH
	copy.mouse_filter = MOUSE_FILTER_IGNORE
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	copy.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	add_child(copy)
	_needle.single = true
	add_child(_needle)


func _ready() -> void:
	super()
	refresh()


func refresh() -> void:
	super()
	if not is_inside_tree():
		return
	copy.text = text
	copy.add_theme_font_override("font", kit.voice)
	copy.add_theme_font_size_override("font_size", em)
	copy.add_theme_constant_override("line_spacing", roundi(1.64 * em - kit.voice.get_height(em)))
	copy.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT if kit.right else HORIZONTAL_ALIGNMENT_LEFT
	)
	copy.size.x = maxf(1, size.x - _column() - _note_width())
	copy.size.y = copy.get_minimum_size().y
	_name = wrapped(speaker, copy.size.x, roundi(.78 * em))
	update_minimum_size()
	copy.position = Vector2(
		start(_column(), copy.size.x), _top() + (1.64 * em - kit.voice.get_height(em)) / 2
	)
	_needle.visible = not answer
	_needle.size = Vector2.ONE * minf(58, _column() - .46 * em)
	_needle.position = Vector2(
		start(0, _needle.size.x), _top() + .82 * em - _needle.size.x * 60 / 162
	)
	_needle.queue_redraw()


func _note_width() -> float:
	var note := reason if reason else history
	return width_of(note, T.DETAIL, kit.default_font) + em if note else 0.0


func _column() -> float:
	return 3.65 * em


func _top() -> float:
	return (.38 if answer else .5) * em + (_name.get_size().y if speaker else 0.0)


func _get_minimum_size() -> Vector2:
	var height := _top() + copy.get_line_count() * 1.64 * em + (.38 if answer else .5) * em
	return Vector2(_column() + _note_width() + em, maxf((2.4 if answer else 3.4) * em, height))


func _draw() -> void:
	var color := Color("#e2e4e8") if thought else T.TEXT
	if answer:
		color = tone(T.ACCENT if current else T.TEXT)
	else:
		_needle.modulate = T.TOUCH / T.ACCENT if get_draw_mode() == DRAW_PRESSED else Color.WHITE
	if copy.get_theme_color("font_color") != color:
		copy.add_theme_color_override("font_color", color)
	if speaker:
		_name.draw(get_canvas_item(), Vector2(copy.position.x, .5 * em), T.ACCENT)
	if answer and current and not disabled:
		var flags := (
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		)
		var width := (
			kit
			. voice
			. get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, copy.size.x, em, -1, flags)
			. x
		)
		var x := size.x - _column() if kit.right else _column()
		fade(x, size.y - .26 * em, -width if kit.right else width, Color(color, .68))
	var note := reason if reason else history
	if note:
		write(
			note,
			start(size.x - _note_width() + em, _note_width() - em),
			size.y / 2,
			T.DETAIL,
			T.MUTED,
			kit.default_font
		)
