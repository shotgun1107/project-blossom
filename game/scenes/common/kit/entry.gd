extends "res://scenes/common/kit/part.gd"

var current := false:
	set(value):
		current = value
		queue_redraw()


func _stacked() -> bool:
	return (
		not reason.is_empty()
		and (
			size.x <= 420
			or (
				width_of(text, em) + width_of(reason, T.DETAIL, kit.default_font) + 2.64 * em
				> size.x
			)
		)
	)


func _title() -> TextParagraph:
	var room := size.x - 1.64 * em
	if not reason:
		room -= 2.25 * em
	return wrapped(text, minf(room, width_of(text, em)), em)


func _note() -> TextParagraph:
	return wrapped(reason, size.x - 1.64 * em, T.DETAIL, kit.default_font)


func _get_minimum_size() -> Vector2:
	var height := maxf(2.59 * em, em + _title().get_size().y)
	if _stacked():
		height += _note().get_size().y + .07 * em
	return Vector2(5 * em, height)


func _draw() -> void:
	var title := _title()
	var w := title.width
	var x := start(1.04 * em, w)
	var note := _note()
	var extra := note.get_size().y + .07 * em if _stacked() else 0.0
	var y := (size.y - extra) / 2
	var color := tone(T.TEXT if current or is_hovered() else T.COPY)
	title.draw(get_canvas_item(), Vector2(x, y - title.get_size().y / 2), color)
	var bottom := y + title.get_size().y / 2 + .07 * em
	if hot():
		ink(x, bottom, w, color)
	elif is_hovered() and not disabled:
		draw_line(Vector2(x, bottom), Vector2(x + w, bottom), T.MUTED, .5)
	if _stacked():
		note.draw(get_canvas_item(), Vector2(start(1.04 * em, note.width), bottom), T.MUTED)
	elif reason:
		var width := width_of(reason, T.DETAIL, kit.default_font)
		write(reason, start(2.04 * em + w, width), y, T.DETAIL, T.MUTED, kit.default_font)
	elif current:
		write("현재", start(2.04 * em + w, width_of("현재", T.DETAIL)), y, T.DETAIL, T.MUTED)
