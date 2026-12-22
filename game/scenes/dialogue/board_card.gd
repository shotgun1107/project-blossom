extends Control

const T = preload("res://scenes/common/blossom_theme.gd")
const PAPER := Color("#ede2c8")
const RIM := Color("#584837")
const BRASS := Color("#edd19a")
const SUITS := {
	"임시_숟가락": ["Ⅰ", Color("#0b1c29")],
	"임시_감정가표": ["Ⅱ", Color("#261b15")],
	"임시_감정서": ["Ⅲ", Color("#291923")],
}

var hot := Vector2.ZERO:
	set(value):
		if hot != value:
			hot = value
			queue_redraw()
var linked: Array[Vector2] = []
var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _suit: Array
var _picture: Texture2D
var _back: bool
var _next_y: float


func setup(id: String, image: String, back: bool, fields: int) -> void:
	_suit = SUITS.get(id, ["", T.FLOOR])
	_back = back
	if not image.is_empty() and ResourceLoader.exists(image, "Texture2D"):
		_picture = load(image) as Texture2D
	size = Vector2(208, maxi(366, 344 + 58 * (fields - 1)))
	if SUITS.has(id) and get_viewport().get_screen_transform().get_scale().x <= 1:
		size = size.max(Vector2(224, 378))
	_next_y = size.y - _bottom() - fields * 58


func _bottom() -> float:
	var scale_y := get_viewport().get_screen_transform().get_scale().y
	if _back and scale_y >= .6:
		return 14
	return clampf(ceilf(13 / scale_y), 14, 40)


func _draw() -> void:
	var paper := T.box(PAPER, T.INK)
	paper.set_corner_radius_all(8)
	paper.shadow_size = 6
	paper.shadow_color = Color(T.INK, .6)
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	var rim := T.box(Color.TRANSPARENT, RIM)
	rim.set_corner_radius_all(5)
	draw_style_box(rim, Rect2(Vector2.ONE * 3, size - Vector2.ONE * 6))
	for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var at := size / 2 + side * size / 2
		var edge := side.orthogonal() * 11
		draw_colored_polygon([at - edge, at + side * 6, at + edge, at - side * 6], RIM)
		var ink := T.TEXT if side in linked else BRASS
		draw_circle(at, 5 if hot == side else 3, T.FOCUS if hot == side else ink, true, -1, true)
	if _back:
		var center := size.x / 2
		for edge: int in [-1, 1]:
			draw_line(Vector2(center + edge * 12, 25), Vector2(center + edge * 45, 25), RIM)
			draw_line(Vector2(center + edge * 50, 158), Vector2(center + edge * 70, 158), RIM)
		_mark(Vector2(center, 94), RIM)
		return
	var art := Rect2(6, 6, size.x - 12, size.y - 54 - _bottom())
	draw_rect(art, _suit[1])
	if _picture:
		var crop := _picture.get_size()
		var fit := art.size / crop
		var region := art.size / maxf(fit.x, fit.y)
		draw_texture_rect_region(_picture, art, Rect2((crop - region) / 2, region))
	var center := Vector2(size.x / 2, 80)
	var radius := center.x - 16
	draw_set_transform(center, 0, Vector2(1, .66))
	draw_arc(Vector2.ZERO, radius, PI, TAU, 64, BRASS, 1, true)
	draw_set_transform(Vector2.ZERO)
	for edge: int in [-1, 1]:
		var corner := Vector2(center.x + radius * edge, art.end.y - 18)
		draw_line(Vector2(corner.x, center.y), corner, BRASS)
		draw_line(corner, Vector2(center.x + 16 * edge, corner.y), BRASS)
		draw_line(
			Vector2(center.x + 48 * edge, size.y - 24 - _bottom()),
			Vector2(center.x + 71 * edge, size.y - 24 - _bottom()),
			RIM
		)
	_mark(Vector2(center.x, art.end.y - 18), BRASS)


func _mark(at: Vector2, ink: Color) -> void:
	var magnify := Vector2.ONE * (1.75 if _back else 1.0)
	match _suit[0]:
		"Ⅰ":
			draw_set_transform(at, .58, magnify)
			draw_line(Vector2(0, -1), Vector2(0, 13), ink, 2, true)
			draw_set_transform(at, .58, Vector2(.73, 1) * magnify)
			draw_circle(Vector2(0, -7), 6, ink, false, 1.6, true)
		"Ⅱ":
			draw_set_transform(at, 0, magnify)
			draw_line(Vector2(0, -12), Vector2(0, 11), ink, 2)
			draw_line(Vector2(-8, 11), Vector2(8, 11), ink, 2)
			draw_line(Vector2(-10, -7), Vector2(10, -7), ink, 2)
			for x: int in [-9, 9]:
				draw_polyline(
					[Vector2(x - 5, 3), Vector2(x, -7), Vector2(x + 5, 3), Vector2(x - 5, 3)],
					ink,
					1,
					true
				)
				draw_arc(Vector2(x, 3), 5, 0, PI, 16, ink, 1.5, true)
		"Ⅲ":
			draw_set_transform(at, .7, magnify)
			draw_colored_polygon(
				[Vector2(0, -16), Vector2(5, -4), Vector2(0, 9), Vector2(-5, -3)], ink
			)
			draw_line(Vector2(0, 4), Vector2(0, 16), ink, 1.5, true)
	draw_set_transform(Vector2.ZERO)


func _letter(parent: Button, text: String, y: float, height: float, px: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _kit.voice)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector2(8, y)
	label.size = Vector2(parent.size.x - 16, height)
	parent.add_child(label)
	return label


func _style(button: Button, fill: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var color := Color.TRANSPARENT if state == "focus" else fill
		var edge := Color.TRANSPARENT if state == "normal" else T.FOCUS
		button.add_theme_stylebox_override(state, T.box(color, edge, 2, 1))


func face(grip: Button, title: String, observation: String, changed: bool) -> void:
	_style(grip, Color.TRANSPARENT)
	grip.position = Vector2(6, 6)
	grip.size = Vector2(size.x - 12, (_next_y if _back else size.y - 6) - 6)
	grip.accessibility_name = title + (" 뒷면" if _back else " 앞면") + " · 뒤집기"
	if _back:
		_letter(grip, _suit[0], 8, 22, 14, RIM)
		_letter(grip, title, 136, 32, 19, T.INK)
		_letter(grip, observation, 171, grip.size.y - 179, 14, Color("#282324"))
	else:
		_letter(grip, title, grip.size.y - 40 - _bottom(), 44, 19, T.INK)
		_letter(grip, _suit[0], 1, 22, 14, BRASS).add_theme_stylebox_override(
			"normal", T.box(_suit[1])
		)
		if changed:
			var tag := _letter(grip, "〈변경됨〉", 26, 22, 12, T.TEXT)
			tag.size.x = 74
			tag.add_theme_stylebox_override("normal", T.box(T.INK))


func manage(button: Button) -> void:
	_style(button, Color.TRANSPARENT)
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(state, RIM)
	button.position = Vector2(8, 8)
	button.size = Vector2(44, 44)
	button.tooltip_text = "실 잇기 · 끊기"


func note(button: Button, value: String, source: String, recent: bool) -> void:
	_style(button, T.PANEL)
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_font_override("font", _kit.voice)
	button.add_theme_color_override("font_pressed_color", T.ACCENT)
	button.position = Vector2(7, _next_y)
	button.size = Vector2(size.x - 14, 56)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state: String in ["normal", "hover", "pressed", "focus"]:
		button.get_theme_stylebox(state).content_margin_left = 6
	if recent:
		button.text += "\n〈변경됨〉"
	button.accessibility_name = " ".join([button.text, value, source])
	var top := 4 if recent or not source.is_empty() else 15
	var result := _letter(button, value, top, 24, 16, T.TEXT)
	result.size.x -= 18
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var origin := _letter(button, source, 30, 20, 12, T.MUTED)
	origin.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.draw.connect(_indicator.bind(button, top + 13))
	_next_y += 58


func _indicator(button: Button, y: float) -> void:
	var x := button.size.x - 14
	button.draw_polyline(
		[Vector2(x - 3, y - 2), Vector2(x, y + 1), Vector2(x + 3, y - 2)], T.MUTED, 1.5, true
	)
