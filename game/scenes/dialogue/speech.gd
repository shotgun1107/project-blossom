extends "res://scenes/common/kit/line.gd"

const Wall = preload("res://scenes/dialogue/wall.gd")

var advance_visible: bool:
	get:
		return is_visible_in_tree() and copy.visible_characters == -1


func _init() -> void:
	super()
	hand_em = Wall.HAND_WIDTH
	column_em = Wall.COLUMN
	copy.name = "Body"
	copy.add_theme_color_override("font_color", Wall.FONT)
	_needle.modulate = Wall.CUE / T.ACCENT
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	super()
	$Advance.self_modulate = Color.TRANSPARENT
	$Advance.mouse_filter = MOUSE_FILTER_IGNORE
	$Advance.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	$Speaker.add_theme_color_override("font_color", Wall.INK_NAME)
	$Speaker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$Speaker.minimum_size_changed.connect(refresh)


func present(words: String, who: String) -> void:
	text = words
	$Advance.accessibility_name = (who + " " + words).strip_edges()


func refresh() -> void:
	if is_inside_tree():
		var label: Label = $Speaker
		label.add_theme_font_size_override("font_size", roundi(.79 * em))
		label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_RIGHT if kit.right else HORIZONTAL_ALIGNMENT_LEFT
		)
		label.size = Vector2(maxf(1, size.x - _column()), 0)
		label.position = Vector2(start(_column(), label.size.x), .4 * em)
	super()


func _note_width() -> float:
	return 1.65 * em  # --gut


func _lead() -> float:
	var height := Wall.LEAD * em
	if is_inside_tree() and $Speaker.visible:
		height = maxf(height, $Speaker.get_minimum_size().y + .4 * em)
	return height


func _reading() -> float:
	return maxf(Wall.READING * em, copy.get_line_count() * 1.64 * em)


func _top() -> float:
	return _lead() + (_reading() - maxi(2, copy.get_line_count()) * 1.64 * em) / 2


func _get_minimum_size() -> Vector2:
	return Vector2(_column() + _note_width() + em, _lead() + _reading())


func _draw() -> void:
	if $Speaker.visible:
		var width := _column() - .45 * em
		var p := Vector2(start(0, width), $Speaker.get_rect().get_center().y)
		draw_line(p, p + Vector2(width, 0), Color(Wall.CUE, .7), .07 * em, true)
	if advance_visible:
		var x := start(size.x - .87 * em, 0)
		draw_set_transform(Vector2(x, size.y - 1.19 * em), 0, Vector2(-em if kit.right else em, em))
		polygon([0, 0, .62, .27, 0, .54, 0, .46, .42, .27, 0, .08], Wall.ADVANCE)
