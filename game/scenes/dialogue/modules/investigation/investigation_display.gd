extends ColorRect

const T = preload("res://scenes/common/blossom_theme.gd")
const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")

var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _investigation: Investigation
var _texture: Texture2D
var _drawn_background := Rect2()
var _markers: Dictionary[String, Panel] = {}
var _captions: Dictionary[String, Label] = {}
var _focus_id := ""

@onready var _progress: Label = $Progress


func _ready() -> void:
	theme = _kit
	color = T.BACKGROUND
	_progress.add_theme_font_override("font", _kit.voice)
	_progress.add_theme_font_size_override("font_size", T.SPEECH)
	_progress.add_theme_color_override("font_color", T.TEXT)
	_progress.add_theme_constant_override("outline_size", 3)
	_progress.add_theme_color_override("font_outline_color", T.INK)
	_kit.changed.connect(_align)
	resized.connect(_align)
	_align()
	_investigation = get_parent() as Investigation
	var path := _investigation.get_background_path()
	if ResourceLoader.exists(path, "Texture2D"):
		_texture = ResourceLoader.load(path, "Texture2D") as Texture2D
	if _texture == null:
		_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_investigation.focus_changed.connect(_missing_background)
		_missing_background(_investigation.get_focus_id())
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
		var caption := Label.new()
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", T.LABEL)
		caption.add_theme_constant_override("outline_size", 2)
		caption.add_theme_color_override("font_outline_color", color)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_captions[id] = caption
		marker.add_child(caption)
		_update_marker(id)

	_investigation.focus_changed.connect(_on_focus_changed)
	_investigation.area_checked.connect(_on_area_checked)
	resized.connect(_update_layout)
	_texture.changed.connect(_update_layout)
	_update_progress()
	_update_layout()


func _draw() -> void:
	if _texture != null and _drawn_background.has_area():
		draw_texture_rect(_texture, _drawn_background, false)
		for id in _markers:
			var rect := _investigation.get_area_rect(id, false)
			var scale_factor := minf(1.0, minf(rect.size.x / 80.0, rect.size.y / 110.0))
			draw_set_transform(
				rect.position + rect.size * Vector2(0.5, 0.29), 0.0, Vector2.ONE * scale_factor
			)
			_draw_object(id)
		draw_set_transform(Vector2.ZERO)


func _draw_object(id: String) -> void:
	match id:
		"안내판":
			draw_rect(Rect2(-23, -17, 46, 28), T.TEXT, false, 2.0, true)
			draw_line(Vector2(0, 11), Vector2(0, 23), T.TEXT, 2.0, true)
			for y in [-8, 1]:
				draw_line(Vector2(-13, y), Vector2(13, y), T.TEXT, 2.0, true)
		"손잡이":
			draw_circle(Vector2(0, 7), 11, T.TEXT, false, 2.0, true)
			draw_line(Vector2(0, 7), Vector2(19, -16), T.TEXT, 5.0, true)
		"문고리":
			draw_circle(Vector2(0, -13), 5, T.TEXT, false, 2.0, true)
			draw_circle(Vector2(0, 7), 13, T.TEXT, false, 2.0, true)
		"문틈":
			for x in [-8, 8]:
				draw_line(Vector2(x, -21), Vector2(x, 21), T.TEXT, 2.0, true)
			draw_rect(Rect2(-8, -4, 29, 13), T.TEXT, false, 2.0, true)


func _update_layout() -> void:
	var texture_size := _texture.get_size()
	var fit := minf(size.x / texture_size.x, size.y / texture_size.y)
	var fitted_size := texture_size * fit
	_drawn_background = Rect2((size - fitted_size) * 0.5, fitted_size)
	_investigation.set_background_rect(_drawn_background, self)
	for id in _markers:
		var rect := _investigation.get_area_rect(id, false)
		_markers[id].position = rect.position
		_markers[id].size = rect.size
		_position_caption(id)
	queue_redraw()


func _on_focus_changed(id: String) -> void:
	var previous := _focus_id
	_focus_id = id
	_update_marker(previous)
	_update_marker(id)


func _on_area_checked(id: String) -> void:
	_update_marker(id)
	_update_progress()


func _update_progress() -> void:
	_progress.text = (
		"%s   ·   확인 %d / %d"
		% [
			tr(_investigation.get_site_name()),
			_investigation.get_checked_ids().size(),
			_markers.size()
		]
	)


func _update_marker(id: String) -> void:
	var focused := id == _focus_id
	var checked := id in _investigation.get_checked_ids()
	var style := StyleBoxFlat.new()
	style.border_color = T.ACCENT if focused else T.TEXT
	style.set_border_width_all(3 if focused else 1)
	# 윤곽 두께가 작은 영역의 표시 크기를 늘리지 않게 한다.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 0.0)
	style.bg_color = Color(T.INK, .42) if checked else Color.TRANSPARENT
	_markers[id].add_theme_stylebox_override("panel", style)
	var state := "확인함" if checked else "미확인"
	if focused and not checked:
		state = "살피기"
	_captions[id].add_theme_color_override("font_color", T.ACCENT if focused else T.TEXT)
	_captions[id].text = "%s %s\n%s" % ["✓" if checked else "○", tr(id), tr(state)]
	_position_caption(id)


func _position_caption(id: String) -> void:
	var marker := _markers[id]
	var caption := _captions[id]
	caption.reset_size()
	caption.position = Vector2((marker.size.x - caption.size.x) / 2.0, marker.size.y * 0.48)


func _align() -> void:
	_progress.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT if _kit.right else HORIZONTAL_ALIGNMENT_LEFT
	)
	var margin := maxf(0, (size.x - size.y) / 2) + T.LG
	_progress.offset_left = margin
	_progress.offset_right = -margin


func _missing_background(id: String) -> void:
	_progress.text = "조사 배경을 열 수 없습니다.\n방향키로 이동하고 Enter로 확인하세요.\n\n현재 대상   ·   %s" % tr(id)
