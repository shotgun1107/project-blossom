extends Control

const T = preload("res://scenes/common/blossom_theme.gd")
const LONG := [69, 56, 133, 57.6, 160, 60, 133, 62.4, 69, 64]
const TAIL := [0, 60, 12, 58, 22, 53, 31, 57, 47, 57, 47, 63, 31, 63, 22, 67, 12, 62]
const SHORT := [68, 57, 120, 58, 139, 60, 120, 62, 68, 63]

var kit: T = preload("res://scenes/common/blossom_theme.tres")
var angles := Vector2.ZERO:
	set(value):
		angles = value
		queue_redraw()
var single := false
var _motion: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func point(index: int, count: int, animate: bool) -> void:
	var side := 2.0 * index / maxi(count - 1, 1) - 1.0
	var target := Vector2(18, 36) * side
	if count == 1:
		target = Vector2(0, -30)
	elif count == 2:
		target = Vector2(6, 30) * side
	elif side == 0:
		target = Vector2(0, -18)
	if _motion:
		_motion.kill()
	if not animate:
		angles = target
		return
	_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_motion.tween_property(self, "angles:x", target.x, .146)
	_motion.tween_property(self, "angles:y", target.y, .178)


func _draw() -> void:
	# 원도의 회전축 (58,60)을 고정하고 거울 배치는 변환 전체에 적용한다.
	var frame := Transform2D.IDENTITY
	frame.x.x = -1 if kit.right else 1
	frame.origin.x = size.x if kit.right else 0.0
	frame = frame.scaled_local(Vector2.ONE * size.x / 162)
	draw_set_transform_matrix(frame)
	var hub := Vector2(58, 60)
	draw_circle(hub, 10.5, T.ACCENT, false, 4.3, true)
	draw_circle(hub, 3.4, T.ACCENT, true, -1, true)
	if not single:
		draw_arc(hub, 63, -.77, .77, 48, T.ACCENT, 1.8, true)
		draw_arc(hub, 77, -.873, .873, 48, T.ACCENT, 1.25, true)
		for i in range(-6, 7):
			var ray := Vector2.RIGHT.rotated(deg_to_rad(6 * i))
			var major := i % 3 == 0
			draw_line(
				hub + ray * 62,
				hub + ray * (80 if major else 70),
				T.ACCENT,
				2.6 if major else 1.8,
				true
			)
		_hand(frame, angles.y, SHORT, Color(T.ACCENT, .88))
	_hand(frame, angles.x, LONG, T.ACCENT)
	_hand(frame, angles.x, TAIL, T.ACCENT)


func _hand(frame: Transform2D, degrees: float, path: PackedFloat32Array, color: Color) -> void:
	var hub := Vector2(58, 60)
	var turn := Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	turn.origin = hub - turn * hub
	draw_set_transform_matrix(frame * turn)
	draw_colored_polygon(path.to_byte_array().to_vector2_array(), color)
