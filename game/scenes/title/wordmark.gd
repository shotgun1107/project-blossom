extends Label

const KIT = preload("res://scenes/common/blossom_theme.tres")
const T = preload("res://scenes/common/blossom_theme.gd")
# 승인된 title.html의 글자 윤곽. O와 S는 같은 활자를 두 번 찍는다.
const B := (
	"M0 23C21 15 53 11 76 11C115 11 135 25 135 48C135 66 119 81 96 86C128 88 145 10"
	+ "3 145 126C145 150 123 169 82 169H8V166L27 161V22L0 26ZM52 18V84H72C96 84 110 7"
	+ "0 110 50C110 29 97 17 71 17ZM52 90V161Q62 164 79 164C106 164 118 152 118 128C1"
	+ "18 102 101 90 74 90Z"
)
const L := (
	"M151 12H219V15L197 21V161C236 157 269 194 342 184C358 182 374 178 388 172L389 "
	+ "175C361 191 331 201 295 200C250 199 217 171 180 169H151V166L172 161V21L151 15Z"
)
const O := (
	"M69 9C111 9 136 41 136 91C136 135 109 172 67 172C25 172 0 137 0 93C0 48 26 9 6"
	+ "9 9ZM60 15C35 15 26 39 26 73C26 125 43 166 77 166C100 166 110 141 110 108C110 "
	+ "60 94 15 60 15Z"
)
const S := (
	"M85 4H87L91 49H88C79 23 65 15 47 15C30 15 19 25 19 40C19 57 34 65 58 78C83 91 "
	+ "98 104 98 128C98 154 77 172 46 172C30 172 19 167 12 165L6 173H4L0 119H3C11 149"
	+ " 27 166 50 166C71 166 82 154 82 139C82 120 64 110 43 100C18 87 4 74 4 52C4 29 "
	+ "23 9 50 9C63 9 73 13 79 14Z"
)
const M := (
	"M739 12H783L839 133L889 12H937V15L918 20V161L937 166V169H874V166L893 161V24L83"
	+ "2 172H828L760 28V157L782 166V169H730V166L753 157V23L739 15Z"
)

var _lettering: ImageTexture


func _ready() -> void:
	text = ProjectSettings.get_setting("application/config/name")
	if text != "Project Blossom":
		return
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="937" height="203">'
	for glyph: Array in [[B, 0], [L, 0], [O, 224], [S, 371], [S, 483], [O, 595], [M, 0]]:
		svg += (
			'<path fill="white" fill-rule="evenodd" transform="translate(%d 0)" d="%s"/>'
			% [glyph[1], glyph[0]]
		)
	var image := Image.new()
	if image.load_svg_from_string(svg + "</svg>", 2.0) != OK:
		push_error("작품명 조판 실패")
		return
	_lettering = ImageTexture.create_from_image(image)
	add_theme_color_override("font_color", Color.TRANSPARENT)


func _draw() -> void:
	if not _lettering:
		return
	var x := 2.5
	for letter in "PROJECT":
		draw_string(KIT.voice, Vector2(x, 14), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, T.TEXT)
		x += KIT.voice.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 6
	draw_string(
		KIT.default_font, Vector2(x + 7, 14), "가제", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, T.MUTED
	)
	draw_texture_rect(_lettering, Rect2(0, 24, 382, 83), false, T.TEXT)
