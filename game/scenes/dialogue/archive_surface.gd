extends RefCounted

const T = preload("res://scenes/common/blossom_theme.gd")
const KIT: T = preload("res://scenes/common/blossom_theme.tres")

const SECTION_TITLES := {
	"시작": "시작",
	"우회": "우회",
	"안내길": "안내길",
	"혼잣길": "혼잣길",
	"시연무대": "견본 길목",
	"시연나루": "나루",
	"시연오솔길": "오솔길",
	"시연갈림길": "갈림길",
	"시연기억길": "숨은 길",
	"시연겹조명": "물안개 낀 길",
	"시연수문앞": "수문 앞",
	"시연강호1층": "강호 1층",
	"시연강호객잔": "객잔",
	"시연강호2층": "강호 2층",
	"시연강호수련": "수련",
	"시연강호3층": "강호 3층",
	"시연강호사건": "사건 조사",
	"시연강호누각": "누각 조사",
}

# 시제품은 화면의 위치만 바꾼다. 가운데 확인 창 안의 읽기 순서는 양쪽에서 같다.
static var fixed := T.new()


static func section_title(scene: String) -> String:
	if SECTION_TITLES.has(scene):
		return TranslationServer.translate(SECTION_TITLES[scene])
	if not scene.begins_with("제0장_"):
		return ""
	# 같은 편의 분기 장면도 시작 장면에 붙인 글 키를 공유한다.
	var key := "제0장_%s_시작_편제목" % scene.get_slice("_", 1)
	var title := String(TranslationServer.translate(key))
	return "제0장" if title == key else title


static func style(panel: PanelContainer, width: int, heading: String, close: Button) -> void:
	panel.theme = KIT
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := StyleBoxTexture.new()
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	if width == 595:
		texture.gradient.offsets = PackedFloat32Array([.05, .52, .77, 1])
		texture.gradient.colors = PackedColorArray(["080a0ff7", "080a0fe3", "080a0fbf", "080a0f44"])
	else:
		texture.gradient.offsets = PackedFloat32Array([0, .25, .57, .83, 1])
		texture.gradient.colors = PackedColorArray(
			[
				Color(T.INK, .97),
				Color(T.INK, .93),
				Color(T.INK, .82),
				Color(T.INK, .36),
				Color(T.INK, .19)
			]
		)
	texture.width = 960
	texture.height = 1
	background.texture = texture
	background.content_margin_top = 39
	background.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", background)
	var kit := KIT
	var align := func() -> void:
		var start := 960 - 104 - width if kit.right else 104
		background.content_margin_left = start
		background.content_margin_right = 960 - start - width
		texture.fill_from.x = 1 if kit.right else 0
		texture.fill_to.x = 0 if kit.right else 1
		panel.queue_sort()
		panel.queue_redraw()
	align.call()
	KIT.changed.connect(align)
	panel.tree_exiting.connect(KIT.changed.disconnect.bind(align), CONNECT_ONE_SHOT)
	panel.draw.connect(
		func() -> void:
			var pos := Vector2(
				background.content_margin_left,
				39 + (38 + KIT.voice.get_ascent(28) - KIT.voice.get_descent(28)) / 2
			)
			var title := heading if heading else panel.get_window().title
			panel.draw_string(KIT.voice, pos, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, T.TEXT)
	)
	caption(close, "← 돌아가기")
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.custom_minimum_size.y = 38


static func caption(button: Button, words: String) -> void:
	button.text = words
	button.add_theme_font_override("font", KIT.voice)
	button.add_theme_font_size_override("font_size", 13)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", T.COPY)
	button.add_theme_color_override("font_hover_color", T.ACCENT)
	button.add_theme_color_override("font_focus_color", T.ACCENT)
	button.add_theme_color_override("font_pressed_color", T.TOUCH)
