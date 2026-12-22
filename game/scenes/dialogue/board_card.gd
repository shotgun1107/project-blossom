extends Control

const T = preload("res://scenes/common/blossom_theme.gd")
const Paper = preload("res://scenes/dialogue/board_paper.gd")
const RIM := Color("#584837")
const BRASS := Color("#edd19a")
const PRINT := Color("#493925")
const RULE := Color("#45311f", .62)
const SEAL := Color("#91301c", .7)
const STOCKS := [Color("#e1cda4"), Color("#d0cab4"), Color("#c9b99a"), Color("#d5b994")]
const MEMOS := [Color("#f2d47e"), Color("#eccc88"), Color("#e8d9a7")]
const MEMO := Vector2(156, 76)
const SUITS := {
	"임시_숟가락": ["Ⅰ", Color("#0b1c29")],
	"임시_감정가표": ["Ⅱ", Color("#261b15")],
	"임시_감정서": ["Ⅲ", Color("#291923")],
}

# 실과 핀은 자료보다 위에서 그린다. 자료는 핀이 꽂힌 자리만 정한다.
var pin: Vector2
var tarot: bool
var back: bool
var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _suit: Array
var _picture: Texture2D
var _seed: int
var _text: String
var _read_y: float
var _rule_y: float
var _next_y: float
var _name_half: float


# 기울기와 종이 모양은 ID에서만 정한다. 열 때마다, 기기마다 같다.
static func tilt(id: String) -> float:
	return deg_to_rad((id.hash() % 73) / 10.0 - 3.6)


func setup(id: String, image: String, turned: bool, observation: String, memos: Array) -> void:
	_seed = id.hash()
	_suit = SUITS.get(id, ["", T.FLOOR])
	tarot = not image.is_empty()
	back = turned or not tarot
	if ResourceLoader.exists(image, "Texture2D"):
		_picture = load(image) as Texture2D
	var width := 208.0 if tarot else 236.0
	_read_y = 146.0 if tarot else 66.0
	_text = _wrap(observation, width - 40, 14)
	var read := _kit.voice.get_multiline_string_size(
		_text, HORIZONTAL_ALIGNMENT_LEFT, width - 40, 14
	)
	_next_y = ceilf(_read_y + maxf(read.y, 62) + 18)
	_rule_y = _next_y - 6
	var stack := 0.0
	for memo: Dictionary in memos:
		stack += memo.height + 2
	size = Vector2(width, _next_y + stack + (52.0 if tarot else 32.0))
	pivot_offset = size / 2
	rotation = tilt(id)
	pin = Vector2(width * (.32 + (_seed / 73 % 37) / 100.0), 9)
	var sheet := Paper.new()
	add_child(sheet)
	if tarot:
		sheet.setup(size, Color("#ede2c8"), _seed, {"corner": 7.0, "fold": 0.0})
	else:
		var torn := 1.0 if _seed % 3 == 2 else 0.0
		sheet.setup(size, STOCKS[_seed / 3 % STOCKS.size()], _seed, {"torn": torn})


# 엔진은 한글을 글자마다 끊는다. 어절이 갈라지지 않게 띄어쓰기에서 먼저 줄을 바꾼다.
func _wrap(text: String, width: float, px: int, font: Font = _kit.voice) -> String:
	var lines := PackedStringArray([""])
	for word: String in text.split(" "):
		var line := (lines[-1] + " " + word).strip_edges()
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			lines.append(word)
		else:
			lines[-1] = line
		# 띄어쓰기 없이 폭을 넘는 말만 글자에서 끊는다.
		while font.get_string_size(lines[-1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			var whole := lines[-1]
			var cut := whole.length() - 1
			while (
				font.get_string_size(whole.left(cut), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width
			):
				cut -= 1
			lines[-1] = whole.left(cut)
			lines.append(whole.substr(cut))
	return "\n".join(lines).strip_edges()


func _draw() -> void:
	if tarot:
		_draw_tarot()
		return
	var area := Rect2(Vector2.ZERO, size)
	match _seed % 3:
		0:
			_border(area.grow(-7), RULE)
			_border(area.grow(-10), RULE)
			_border(area.grow(-12.5), Color(RULE, .3))
			for y in range(int(_rule_y) + 14, int(size.y) - 14, 17):
				draw_line(Vector2(20, y), Vector2(size.x - 20, y), Color(RULE, .5), .8, true)
			_stamp(Vector2(size.x - 40, size.y - 42))
		1:
			_border(area.grow(-9), RULE, 1.4)
			var table := Rect2(18, _rule_y + 8, size.x - 36, size.y - _rule_y - 26)
			draw_rect(Rect2(table.position, Vector2(table.size.x, 15)), Color(RULE, .2))
			for y in range(int(table.position.y), int(table.end.y), 15):
				draw_line(Vector2(18, y), Vector2(size.x - 18, y), Color(RULE, .55), .8, true)
			for part: float in [0, .24, .61, .77, 1]:
				var x := table.position.x + table.size.x * part
				draw_line(Vector2(x, table.position.y), Vector2(x, table.end.y), RULE, .8, true)
			draw_line(Vector2(18, table.end.y), Vector2(size.x - 18, table.end.y), RULE, .8, true)
		2:
			draw_line(Vector2(10, 18), Vector2(size.x - 10, 18), PRINT, 3, true)
			for half in 2:
				_print(
					Rect2(
						14 + half * (size.x / 2 - 8),
						_rule_y + 8,
						size.x / 2 - 20,
						size.y - _rule_y - 28
					)
				)
	if _seed / 11 % 3 == 0:
		Paper.tape(self, Vector2(size.x - 8, 8), 50, .72, Color("#94785f"))
	for y: float in [60, _rule_y]:
		draw_line(Vector2(18, y), Vector2(size.x - 18, y), RULE, .8, true)


# 기울어진 종이 위에서도 가장자리가 계단지지 않는다.
func _border(area: Rect2, ink: Color, width := .8, on: CanvasItem = self) -> void:
	var corners := [
		area.position,
		Vector2(area.end.x, area.position.y),
		area.end,
		Vector2(area.position.x, area.end.y)
	]
	on.draw_polyline(corners + [corners[0], corners[1]], ink, width, true)


# 읽히지 않는 활자 뭉치. 글처럼 보이되 내용을 지어내지 않는다.
func _print(column: Rect2) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = _seed
	for y in range(int(column.position.y), int(column.end.y), 5):
		var x := column.position.x + random.randf_range(0, 6)
		while x < column.end.x - 4:
			var end := minf(x + random.randf_range(3, 13), column.end.x)
			draw_line(Vector2(x, y), Vector2(end, y), Color(PRINT, .6), 1.8)
			x = end + 2


func _stamp(at: Vector2) -> void:
	draw_circle(at, 19, SEAL, false, 1.6, true)
	draw_circle(at, 16, SEAL, false, .8, true)
	draw_set_transform(at, -.2)
	var center := Vector2(-11, 8)
	draw_string(_kit.voice, center, "印", HORIZONTAL_ALIGNMENT_CENTER, 22, 21, SEAL)
	draw_set_transform(Vector2.ZERO)


func _draw_tarot() -> void:
	for ring: Array in [[0.0, 7, Color("#392518")], [2.5, 5, Color("#8a6a48")], [5.0, 4, RIM]]:
		var rim := T.box(Color.TRANSPARENT, ring[2])
		rim.set_corner_radius_all(ring[1])
		draw_style_box(rim, Rect2(Vector2.ZERO, size).grow(-ring[0]))
	if back:
		_flank(125)
		_mark(Vector2(size.x / 2, 78), RIM)
		return
	var art := Rect2(6, 6, size.x - 12, size.y - 55)
	draw_rect(art, _suit[1])
	if _picture:
		var crop := _picture.get_size()
		var fit := art.size / crop
		var region := art.size / maxf(fit.x, fit.y)
		draw_texture_rect_region(_picture, art, Rect2((crop - region) / 2, region))
	# 숫자와 문양이 놓일 위아래를 바탕색으로 가라앉힌다.
	for fade: Array in [[0.0, .05, .24], [1.0, .97, .6]]:
		var ink: Color = _suit[1]
		var rows := fade.map(func(at: float) -> float: return art.position.y + art.size.y * at)
		for step in 2:
			var from: Color = ink
			var to := ink if step == 0 else Color(ink, 0)
			draw_polygon(
				[
					Vector2(art.position.x, rows[step]),
					Vector2(art.end.x, rows[step]),
					Vector2(art.end.x, rows[step + 1]),
					Vector2(art.position.x, rows[step + 1])
				],
				[from, from, to, to]
			)
	_border(art, _suit[1], 1.2)
	var center := Vector2(size.x / 2, 80)
	var radius := center.x - 16
	draw_set_transform(center, 0, Vector2(1, .66))
	draw_arc(Vector2.ZERO, radius, PI, TAU, 64, BRASS, 1, true)
	draw_set_transform(Vector2.ZERO)
	for edge: int in [-1, 1]:
		var corner := Vector2(center.x + radius * edge, art.end.y - 18)
		draw_line(Vector2(corner.x, center.y), corner, BRASS, 1, true)
		draw_line(corner, Vector2(center.x + 16 * edge, corner.y), BRASS, 1, true)
	_mark(Vector2(center.x, art.end.y - 18), BRASS)
	_flank(size.y - 30)


# 이름 양옆의 짧은 선. 긴 이름에는 닿지 않게 물러난다.
func _flank(y: float) -> void:
	for edge: int in [-1, 1]:
		var from := size.x / 2 + edge * maxf(48, _name_half + 8)
		var to := size.x / 2 + edge * minf(maxf(70, _name_half + 22), size.x / 2 - 10)
		if (to - from) * edge > 4:
			draw_line(Vector2(from, y), Vector2(to, y), RIM)


func _mark(at: Vector2, ink: Color) -> void:
	var magnify := Vector2.ONE * (1.75 if back else 1.0)
	match _suit[0]:
		"Ⅰ":
			draw_set_transform(at, .58, magnify)
			draw_line(Vector2(0, -1), Vector2(0, 13), ink, 2, true)
			draw_set_transform(at, .58, Vector2(.73, 1) * magnify)
			draw_circle(Vector2(0, -7), 6, ink, false, 1.6, true)
		"Ⅱ":
			draw_set_transform(at, 0, magnify)
			draw_line(Vector2(0, -12), Vector2(0, 11), ink, 2)
			draw_line(Vector2(-8, 11), Vector2(8, 11), ink, 2)
			draw_line(Vector2(-10, -7), Vector2(10, -7), ink, 2)
			for x: int in [-9, 9]:
				draw_polyline(
					[Vector2(x - 5, 3), Vector2(x, -7), Vector2(x + 5, 3), Vector2(x - 5, 3)],
					ink,
					1,
					true
				)
				draw_arc(Vector2(x, 3), 5, 0, PI, 16, ink, 1.5, true)
		"Ⅲ":
			draw_set_transform(at, .7, magnify)
			draw_colored_polygon(
				[Vector2(0, -16), Vector2(5, -4), Vector2(0, 9), Vector2(-5, -3)], ink
			)
			draw_line(Vector2(0, 4), Vector2(0, 16), ink, 1.5, true)
	draw_set_transform(Vector2.ZERO)


func _letter(parent: Button, text: String, area: Rect2, px: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _kit.voice)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = area.position
	label.size = area.size
	parent.add_child(label)
	return label


func _style(button: Button, inset := 0.0) -> void:
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var edge := Color.TRANSPARENT if state == "normal" else T.FOCUS
		var box := T.box(Color.TRANSPARENT, edge, 0, 0)
		box.set_border_width_all(2)
		box.set_expand_margin_all(inset)
		button.add_theme_stylebox_override(state, box)


func face(grip: Button, title: String) -> void:
	_style(grip, 2)
	grip.size = size
	var side := (" 뒷면" if back else " 앞면") + " · 뒤집기" if tarot else ""
	grip.accessibility_name = title + side
	var name_y := (108.0 if back else size.y - 47) if tarot else 24.0
	_name_half = _kit.voice.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x / 2
	_letter(grip, title, Rect2(8, name_y, size.x - 16, 34), 19, T.INK if tarot else PRINT)
	if tarot:
		_letter(grip, _suit[0], Rect2(8, 9, size.x - 16, 22), 14, RIM if back else BRASS)
	if back:
		var area := Rect2(20, _read_y, size.x - 40, _next_y - _read_y - 14)
		var body := _letter(grip, _text, area, 14, Color("#211d17"))
		if not tarot:
			body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func manage(button: Button) -> void:
	_style(button)
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(state, RIM)
	button.position = Vector2(size.x - 50, 12)
	button.size = Vector2(44, 44)
	button.tooltip_text = "실 잇기 · 끊기"


# 메모 한 장의 글과 높이. 긴 글은 읽을 크기까지만 줄이고 줄을 나눠 메모지를 늘린다.
func memo(field: String, value: String, source: String, recent: bool) -> Dictionary:
	var title := field + ("  〈변경됨〉" if recent else "")
	var blocks := [_block(title, 19, 17), _block(value, 25, 19), _block(source, 17, 17)]
	# 긴 출처는 자료 이름과 칸 이름 사이에서 먼저 나눈다.
	if blocks[2].grow > 0 and "." in source:
		var dot := source.rfind(".") + 1
		var from := _block(source.left(dot), 17, 17)
		var cell := _block(source.substr(dot), 17, 17)
		from.text += "\n" + cell.text
		from.grow += cell.grow + 19
		blocks[2] = from
	return {
		"blocks": blocks,
		"height": MEMO.y + blocks[0].grow + blocks[1].grow + blocks[2].grow,
		"name": " ".join([title, value, source]),
		"recent": recent,
	}


func _block(text: String, px: int, smallest: int) -> Dictionary:
	var width := MEMO.x - 18
	while (
		px > smallest
		and _kit.hand.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width
	):
		px -= 1
	if _kit.hand.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		text = _wrap(text, width, px, _kit.hand)
	return {"text": text, "px": px, "grow": text.count("\n") * (px + 2)}


# 관찰은 인쇄된 활자, 해석은 그 위에 붙인 주드의 손글씨다.
func note(button: Button, memo: Dictionary) -> void:
	_style(button, 2)
	var blocks: Array = memo.blocks
	var recent: bool = memo.recent
	button.position = Vector2(-10.0 if tarot else size.x - MEMO.x - 14, _next_y)
	button.size = Vector2(MEMO.x, memo.height)
	button.pivot_offset = button.size / 2
	button.rotation_degrees = [-4.5, 3.5, 5.0, -2.5][(_seed / 7 + int(_next_y)) % 4]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = blocks[0].text
	button.accessibility_name = memo.name
	_write(button, blocks[0].px)
	for state: String in [
		"font_color", "font_hover_color", "font_focus_color", "font_pressed_color"
	]:
		button.add_theme_color_override(state, Color("#8b2714") if recent else Color("#573823"))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var box := button.get_theme_stylebox(state)
		box.content_margin_left = 9
		box.content_margin_bottom = 48 + blocks[1].grow + blocks[2].grow
	var inks := [Color("#872314") if recent else Color("#20292b"), Color("#292520")]
	var top: float = 22 + blocks[0].grow
	for i in 2:
		var block: Dictionary = blocks[i + 1]
		var place := Rect2(9, top, MEMO.x - 14, [30, 25][i] + block.grow)
		var line := _letter(button, block.text, place, block.px, inks[i])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		_write(line, block.px)
		line.size = place.size
		top += 28 + block.grow
	var sheet := Paper.new()
	button.add_child(sheet)
	sheet.setup(
		button.size,
		MEMOS[_seed / 5 % MEMOS.size()],
		_seed + int(_next_y),
		{"fold": 0.0, "stain": .4}
	)
	button.draw.connect(_dress.bind(button, recent))
	_next_y += button.size.y + 2


func _write(control: Control, px: int) -> void:
	control.add_theme_font_override("font", _kit.hand)
	control.add_theme_font_size_override("font_size", px)
	control.add_theme_constant_override("line_spacing", px + 2 - int(_kit.hand.get_height(px)))


func _dress(button: Button, recent: bool) -> void:
	if recent:
		_border(Rect2(Vector2.ZERO, button.size).grow(-2), Color("#a04e22"), 2, button)
	Paper.tape(button, Vector2(MEMO.x * .52, 0), 62, .06)


# get_rect()는 기운 만큼 원점이 밀린다. 배치와 저장은 기울이기 전 자리로 계산한다.
func area() -> Rect2:
	return Rect2(position, size)


# 이름과 관찰을 뺀, 자료 위의 메모와 버튼
func covers(point: Vector2) -> bool:
	return get_children().slice(2).any(_contains.bind(point))


func holds(point: Vector2) -> bool:
	return _contains(self, point) or covers(point)


func _contains(node: Control, point: Vector2) -> bool:
	var local := node.get_global_transform().affine_inverse() * point
	return Rect2(Vector2.ZERO, node.size).has_point(local)
