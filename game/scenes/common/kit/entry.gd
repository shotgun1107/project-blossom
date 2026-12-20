extends "res://scenes/common/kit/part.gd"

var current := false:
	set(value):
		current = value
		queue_redraw()


func _get_minimum_size() -> Vector2:
	var w := width_of(text, em) + 2.04 * em
	return Vector2(w + maxf(2.25 * em, width_of(reason, T.DETAIL, kit.default_font)), 2.59 * em)


func _draw() -> void:
	var w := width_of(text, em)
	var x := start(1.04 * em, w)
	var y := size.y / 2
	var color := tone(T.TEXT if current or is_hovered() else T.COPY)
	write(text, x, y, em, color)
	if hot():
		ink(x, y + .81 * em, w, color)
	elif is_hovered() and not disabled:
		draw_line(Vector2(x, y + .84 * em), Vector2(x + w, y + .84 * em), T.MUTED, .5)
	if reason:
		var note := width_of(reason, T.DETAIL, kit.default_font)
		write(reason, start(2.04 * em + w, note), y, T.DETAIL, T.MUTED, kit.default_font)
	elif current:
		write("현재", start(2.04 * em + w, width_of("현재", T.DETAIL)), y, T.DETAIL, T.MUTED)
