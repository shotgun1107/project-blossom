extends "res://scenes/common/kit/part.gd"

# 제목 메뉴에서는 손이 닿은 한 줄만 펜촉을 드러낸다.
var menu := false
var _accepted := false
var _stroke: Tween
var _elapsed := 0.0
var _contact := 0.0


func _init() -> void:
	em = T.COMMAND
	button_down.connect(_write_stroke)
	pressed.connect(func() -> void: _accepted = true)
	button_up.connect(_released, CONNECT_DEFERRED)


func _get_minimum_size() -> Vector2:
	var w := maxf(width_of(text, em), width_of(reason, T.DETAIL, kit.default_font))
	return Vector2(w + 2.31 * em, _height() + (T.DETAIL * 1.8 if reason else 0.0))


func _height() -> float:
	return (2.21 if menu else 2.84) * em


func _write_stroke() -> void:
	_accepted = false
	if _stroke:
		_stroke.kill()
	var ratio := width_of(text, em) / em + .125
	_contact = (.1025 if text.length() > 7 else .07) * (ratio + .341) / (ratio + .22)
	var end := _contact + .022 + .0425
	_stroke = create_tween()
	_stroke.tween_method(_advance, 0.0, end, end)


func _advance(time: float) -> void:
	_elapsed = time
	queue_redraw()


func _released() -> void:
	if not _accepted and _stroke:
		_stroke.kill()
		_advance(0)


func _draw() -> void:
	var w := width_of(text, em)
	var x := start(.85 * em, w + (0.49 * em if kit.right else 0.0))
	var y := _height() / 2
	var active := hot() or is_hovered()
	var color := tone(T.ACCENT if active else (T.COPY if menu else T.TEXT))
	write(text, x, y, em, color)
	if reason:
		var note := width_of(reason, T.DETAIL, kit.default_font)
		write(
			reason, start(.85 * em, note), _height() + T.DETAIL, T.DETAIL, T.MUTED, kit.default_font
		)
	if disabled or (menu and not active):
		return
	var base := y + .84 * em
	var rail := Vector2(x + w + .125 * em, base)
	fade(x, base, w, Color(color, .88 if hot() else .41))
	# 접점까지 긋고, 눈금을 따라간 뒤 접점을 축으로 기울인다.
	var carry := clampf((_elapsed - _contact) / .022, 0, 1)
	var settle := smoothstep(0, .0225, _elapsed - _contact - .022)
	var follow := smoothstep(.01125, .0425, _elapsed - _contact - .022)
	var point := .341 + .378 * carry * (1.5 - .5 * carry) + .105 * settle
	if _elapsed > 0:
		var p := minf(_elapsed / _contact, 1)
		var reach := (rail.x + point * em - x) * p * (.8 + .2 * p)
		draw_line(Vector2(x, base), Vector2(x + reach, base), T.ACCENT, .067 * em, true)
	var metal := T.ACCENT if active else Color("#d5c6a8")
	draw_set_transform(rail, 0, Vector2.ONE * em / 100)
	draw_line(Vector2.ZERO, Vector2(90, 0), metal, 3, true)
	for i in 6:
		var tick := Vector2(22 + 12 * i, 0)
		draw_line(tick, tick + Vector2(0, [21, 10, 10, 16, 10, 10][i]), metal, 3, true)
	var turn := deg_to_rad(-2.902 + 12 * (.35 * settle + .65 * follow))
	var scale_factor := Vector2(-1, 1) * em / 100
	var offset := (Vector2(28, 147) * scale_factor).rotated(turn)
	draw_set_transform(rail + Vector2(point * em, 0) - offset, turn, scale_factor)
	polygon([2, 12, 4, 72, 6, 80, 15, 88, 18, 111, 29, 111, 33, 86, 40, 73, 25, 46], metal)
	polygon([16, 129, 19, 137, 28, 147, 31, 134, 29, 127], metal)
	draw_polyline([Vector2(16, 48), Vector2(27, 71), Vector2(23, 88)], T.BACKGROUND, 4.5, true)
	draw_circle(Vector2(23, 122), 11.5, T.BACKGROUND)
	draw_circle(Vector2(23, 122), 11.5, metal, false, 4.7, true)
	draw_circle(Vector2(23, 122), 3.6, metal)
