extends Control

const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")

var _investigation: Investigation
var _texture: Texture2D
var _drawn_background := Rect2()
var _markers: Dictionary[String, Panel] = {}
var _focus_id := ""


func _ready() -> void:
	_investigation = get_parent() as Investigation
	var path := _investigation.get_background_path()
	if ResourceLoader.exists(path, "Texture2D"):
		_texture = ResourceLoader.load(path, "Texture2D") as Texture2D
	if _texture == null:
		# 배경을 그릴 수 없으면 좌표를 추측하지 않고 모듈의 키보드 입력만 남긴다.
		push_warning("현장조사 표시를 열 수 없습니다. 배경 Texture2D: " + path)
		return

	_focus_id = _investigation.get_focus_id()
	for id in _investigation.get_area_ids():
		var marker := Panel.new()
		marker.name = id
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_markers[id] = marker
		add_child(marker)
		_update_marker(id)

	_investigation.focus_changed.connect(_on_focus_changed)
	_investigation.area_checked.connect(_update_marker)
	resized.connect(_update_layout)
	_texture.changed.connect(_update_layout)
	set_notify_transform(true)
	_update_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _texture != null:
		_update_layout()


func _draw() -> void:
	if _texture != null and _drawn_background.has_area():
		draw_texture_rect(_texture, _drawn_background, false)


func _update_layout() -> void:
	var texture_size := _texture.get_size()
	var fit := minf(size.x / texture_size.x, size.y / texture_size.y)
	var fitted_size := texture_size * fit
	_drawn_background = Rect2((size - fitted_size) * 0.5, fitted_size)
	var to_viewport := get_global_transform_with_canvas()
	_investigation.set_background_rect(to_viewport * _drawn_background)
	var to_local := to_viewport.affine_inverse()
	for id in _markers:
		var rect: Rect2 = to_local * _investigation.get_area_rect(id)
		_markers[id].position = rect.position
		_markers[id].size = rect.size
	queue_redraw()


func _on_focus_changed(id: String) -> void:
	var previous := _focus_id
	_focus_id = id
	if _markers.has(previous):
		_update_marker(previous)
	_update_marker(id)


func _update_marker(id: String) -> void:
	var focused := id == _focus_id
	var checked := id in _investigation.get_checked_ids()
	var style := StyleBoxFlat.new()
	style.border_color = Color.GOLD if focused else Color.WHITE
	style.set_border_width_all(3 if focused else 1)
	# 윤곽 두께가 작은 영역의 표시 크기를 늘리지 않게 한다.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 0.0)
	style.bg_color = Color(0.15, 0.8, 0.45, 0.3) if checked else Color.TRANSPARENT
	_markers[id].add_theme_stylebox_override("panel", style)
