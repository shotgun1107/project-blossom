extends Range

const T = preload("res://scenes/common/blossom_theme.gd")
const EM := T.ENTRY
const INSET := 42.0

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var unit := ""
var initial := 0.0
var reason := "":
	set(value):
		reason = value
		accessibility_description = value
		focus_mode = FOCUS_NONE if value else FOCUS_ALL
		_update()
var _drag := false
var _before := 0.0
var _minus := Button.new()
var _plus := Button.new()
var _reset := Button.new()


func _ready() -> void:
	custom_minimum_size = Vector2(260, 128)
	focus_mode = FOCUS_NONE if reason else FOCUS_ALL
	for b: Button in [_minus, _plus, _reset]:
		b.theme = kit
		b.flat = true
		b.add_theme_font_size_override("font_size", T.DETAIL if b == _reset else EM)
		b.add_theme_color_override("font_color", T.MUTED)
		b.add_theme_color_override("font_hover_color", T.ACCENT)
		b.add_theme_color_override("font_focus_color", T.ACCENT)
		add_child(b)
	_minus.text = "−"
	_plus.text = "+"
	_minus.pressed.connect(func() -> void: _set_value(value - step))
	_plus.pressed.connect(func() -> void: _set_value(value + step))
	_reset.pressed.connect(func() -> void: _set_value(initial))
	value_changed.connect(func(_value: float) -> void: _update())
	changed.connect(_update)
	resized.connect(_update)
	kit.changed.connect(_update)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_update()


func _update() -> void:
	if not is_inside_tree():
		return
	_minus.disabled = reason or value <= min_value
	_plus.disabled = reason or value >= max_value
	_reset.visible = not reason and not is_equal_approx(initial, value)
	_reset.text = "처음 %s%s로" % [_number(initial), unit]
	_reset.position = Vector2(0, 96)
	_minus.size = Vector2(40, 48)
	_plus.size = _minus.size
	_minus.position = Vector2(0, 40)
	_plus.position = Vector2(size.x - 40, 40)
	queue_redraw()


func _set_value(amount: float) -> void:
	grab_focus()
	value = amount


func _gui_input(event: InputEvent) -> void:
	if reason:
		return
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_RIGHT, KEY_UP:
				value += step
			KEY_LEFT, KEY_DOWN:
				value -= step
			KEY_HOME:
				value = min_value
			KEY_END:
				value = max_value
			KEY_ESCAPE:
				value = _before if _drag else initial
				_drag = false
			_:
				return
		accept_event()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and absf(event.position.y - 64) < 25:
			grab_focus()
			_before = value
			_drag = true
		elif _drag and not event.pressed:
			_drag = false
			# 트랙 반높이 25에 견본의 세로 여유 26px을 논리 좌표로 더한다.
			if event.canceled or absf(event.position.y - 64) > 38:
				value = _before
			else:
				_point(event.position.x)
			accept_event()
			return
	if _drag and (event is InputEventMouseMotion or event is InputEventMouseButton):
		_point(event.position.x)
		accept_event()


func _point(x: float) -> void:
	ratio = clampf((x - INSET) / (size.x - 2 * INSET), 0, 1)


func _draw() -> void:
	var focus := has_focus() and not reason
	var color := (
		T.ACCENT
		if focus or (get_viewport().gui_get_hovered_control() == self and not reason)
		else T.TEXT
	)
	if reason:
		color = T.DISABLED
		draw_string(
			kit.default_font,
			Vector2(0, 113),
			reason,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			T.DETAIL,
			T.MUTED
		)
	draw_string(
		kit.voice, Vector2(0, 25), accessibility_name, HORIZONTAL_ALIGNMENT_LEFT, -1, EM, T.TEXT
	)
	var suffix: float = (
		kit.default_font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, T.DETAIL).x
	)
	var x := size.x - suffix
	var number := T.ACCENT if focus else T.TEXT
	draw_string(
		kit.default_font, Vector2(x, 25), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, T.DETAIL, number
	)
	draw_string(
		kit.voice, Vector2(0, 25), _number(value), HORIZONTAL_ALIGNMENT_RIGHT, x - 4, 27, number
	)
	var w := size.x - 2 * INSET
	var origin := Vector2(INSET, 64)
	var end := origin + Vector2(w * ratio, 0)
	draw_line(origin, origin + Vector2(w, 0), Color("#9f9e99"), 1.45)
	draw_line(origin, end, color, 2.66)
	var count := roundi((max_value - min_value) / step) if step > 0 else 0
	for i in count + 1:
		var major := i == 0 or i == count or is_equal_approx(min_value + i * step, max_value / 2)
		var dy := Vector2(0, 6.38 if major else 3.08)
		var tick := origin + Vector2(w * i / maxi(1, count), 0)
		draw_line(tick - dy, tick + dy, Color(color, 1 if major else .73), 1.03)
	draw_set_transform(end, 0, Vector2.ONE * EM)
	var points := PackedFloat32Array(
		[-.2, -.625, .2, -.625, .092, -.29, .072, .57, -.072, .625, -.092, -.29]
	)
	draw_colored_polygon(points.to_byte_array().to_vector2_array(), color)
	if focus:
		draw_rect(Rect2(-.056, -.53, .112, .175), T.BACKGROUND)


func _number(amount: float) -> String:
	return str(int(amount)) if amount == floorf(amount) else str(amount)
