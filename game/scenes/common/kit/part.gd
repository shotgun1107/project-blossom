extends BaseButton

const T = preload("res://scenes/common/blossom_theme.gd")

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var text := "":
	set(value):
		text = value
		accessibility_name = value
		refresh()
var reason := "":
	set(value):
		reason = value
		disabled = not reason.is_empty()
		accessibility_description = value
		refresh()
var em := T.ENTRY:
	set(value):
		em = value
		refresh()


func _ready() -> void:
	kit.changed.connect(refresh)
	resized.connect(refresh)


func refresh() -> void:
	update_minimum_size()
	queue_redraw()


func hot() -> bool:
	return not disabled and has_focus()


func tone(idle := T.COPY) -> Color:
	if disabled:
		return T.DISABLED
	if get_draw_mode() == DRAW_PRESSED:
		return T.TOUCH
	return T.ACCENT if hot() else idle


func width_of(word: String, px: int, font: Font = kit.voice) -> float:
	return font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


# x는 읽기 시작점에서 잰 거리다. 글자 자체는 좌우를 뒤집지 않는다.
func start(x: float, width: float) -> float:
	return size.x - x - width if kit.right else x


func write(word: String, x: float, y: float, px: int, color: Color, font: Font = kit.voice) -> void:
	var baseline := y + (font.get_ascent(px) - font.get_descent(px)) / 2
	draw_string(font, Vector2(x, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func ink(x: float, y: float, width: float, color: Color) -> void:
	draw_set_transform(Vector2(x - .03 * em, y), 0, Vector2.ONE * em)
	polygon([-.42, -.2, -.27, -.04, .19, .03, .19, .09, -.24, .12, -.38, .07], color)
	draw_set_transform(Vector2(x, y), 0, Vector2(width + .6 * em, .108 * em))
	polygon([0, .19, .22, .19, 1, .43, .4, .7, 0, .88], color)
	draw_set_transform(Vector2.ZERO)


func fade(x: float, y: float, width: float, color: Color) -> void:
	draw_polyline_colors(
		PackedVector2Array([Vector2(x, y), Vector2(x + width, y)]),
		PackedColorArray([color, Color(color, 0)]),
		.05 * em,
		true
	)


func polygon(points: PackedFloat32Array, color: Color) -> void:
	draw_colored_polygon(points.to_byte_array().to_vector2_array(), color)


func wrapped(words: String, width: float, px: int, font: Font = kit.voice) -> TextParagraph:
	var paragraph := TextParagraph.new()
	paragraph.width = maxf(px, width)
	paragraph.alignment = HORIZONTAL_ALIGNMENT_RIGHT if kit.right else HORIZONTAL_ALIGNMENT_LEFT
	paragraph.break_flags = (
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	)
	paragraph.add_string(words, font, px)
	return paragraph
