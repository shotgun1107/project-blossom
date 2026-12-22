extends "res://scenes/common/kit/part.gd"

signal changed(on: bool)

var on := false:
	set(value):
		on = value
		accessibility_name = text + (" 켬" if on else " 끔")
		_move()
var _progress := 0.0
var _motion: Tween


func _init() -> void:
	em = 20
	pressed.connect(func() -> void: _set_value(not on))


func _gui_input(event: InputEvent) -> void:
	if disabled or not event is InputEventKey or not event.pressed:
		return
	if event.keycode in [KEY_LEFT, KEY_RIGHT]:
		accept_event()
		_set_value(event.keycode == KEY_RIGHT)


func _set_value(value: bool) -> void:
	if on != value:
		on = value
		changed.emit(on)


func _move() -> void:
	if _motion:
		_motion.kill()
	if not is_inside_tree():
		_progress = float(on)
		return
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_method(_slide, _progress, float(on), .148)


func _slide(value: float) -> void:
	_progress = value
	queue_redraw()


func _get_minimum_size() -> Vector2:
	var w := maxf(width_of(text, em), width_of(reason, T.DETAIL, kit.default_font))
	return Vector2(w + 5 * em, 3 * em + (T.DETAIL * 1.75 if reason else 0.0))


func _draw() -> void:
	var y := size.y / 2
	var top := 1.5 * em if reason else y
	var w := width_of(text, em)
	var x := start(0, w)
	write(text, x, top, em, tone(T.TEXT if is_hovered() else T.COPY))
	if hot():
		ink(x, top + .82 * em, w, tone())
	elif is_hovered() and not disabled:
		draw_rect(Rect2(Vector2.ZERO, size), Color(T.TOUCH, .045))
	if reason:
		var note := width_of(reason, T.DETAIL, kit.default_font)
		write(reason, start(0, note), top + em + T.DETAIL, T.DETAIL, T.MUTED, kit.default_font)
	var color := tone(T.TEXT if on else T.MUTED)
	var d := maxf(13, roundf(1.19 * em))
	var left := start(size.x - 2 * d, 2 * d)
	var word := "켬" if on else "끔"
	var pos := start(
		size.x - 2 * d - .65 * em - width_of(word, T.LABEL, kit.default_font),
		width_of(word, T.LABEL, kit.default_font)
	)
	write(word, pos, y, T.LABEL, color, kit.default_font)
	var track := T.box(T.BACKGROUND, color)
	track.set_corner_radius_all(ceili(d / 2))
	draw_style_box(track, Rect2(left, y - d / 2, 2 * d, d))
	var origin := Vector2(left + d / 2, y)
	_ring(origin + Vector2(d * lerpf(.38, .62, _progress), 0), d, Color(color, .38))
	_ring(origin + Vector2(d * lerpf(.19, .81, _progress), 0), d, Color(color, .82))
	var thumb := origin + Vector2(d * _progress, 0)
	draw_circle(thumb, d / 2, color, true, -1, true)
	if _progress < 1:
		var shift := lerpf(.26, 1.15, _progress)
		var angle := acos(minf(1, shift * d / (d - 2)))
		# 초승달 안쪽은 손잡이 원 안에만 그린다.
		var cut := PackedVector2Array()
		for i in 17:
			var a := lerpf(angle, -angle, i / 16.0)
			cut.append(thumb + Vector2.RIGHT.rotated(a) * (d / 2 - 1))
		for i in range(1, 16):
			var a := lerpf(PI + angle, PI - angle, i / 16.0)
			cut.append(thumb + Vector2(d * shift, 0) + Vector2.RIGHT.rotated(a) * (d / 2 - 1))
		if angle > .15:
			draw_colored_polygon(cut, T.BACKGROUND)


func _ring(center: Vector2, d: float, color: Color) -> void:
	draw_circle(center, d / 2, T.BACKGROUND)
	draw_circle(center, d / 2 - .45, color, false, .9, true)
