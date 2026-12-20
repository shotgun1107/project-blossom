extends "res://scenes/common/kit/part.gd"

var key := ""
var speaker := ""
var words := ""
var current := false


func _paragraph() -> TextParagraph:
	var paragraph := wrapped(words, size.x - 155, 17)
	paragraph.alignment = HORIZONTAL_ALIGNMENT_LEFT
	paragraph.line_spacing = 5
	return paragraph


func _get_minimum_size() -> Vector2:
	return Vector2(180, maxf(62, _paragraph().get_size().y + 32))


func _draw() -> void:
	if get_index() > 0:
		draw_line(Vector2.ZERO, Vector2(size.x, 0), Color(T.MUTED, .2))
	var active := not disabled and (hot() or is_hovered())
	var body := _paragraph()
	var y := (size.y - body.get_size().y) / 2
	write(speaker, 3, y + 13, 12 if speaker.length() >= 5 else 14, T.MUTED)
	body.draw(get_canvas_item(), Vector2(66, y), T.ACCENT if active else T.COPY)
	if current or active:
		var jump := "현재" if current else "여기부터"
		var x := size.x - width_of(jump, 11, kit.default_font) - 3
		write(jump, x, size.y / 2, 11, T.MUTED if current else T.ACCENT, kit.default_font)
	if hot():
		for i in body.get_line_count():
			var line := body.get_line_size(i)
			y += line.y
			draw_line(Vector2(66, y), Vector2(66 + line.x, y), Color(T.ACCENT, .37))
			y += body.line_spacing
