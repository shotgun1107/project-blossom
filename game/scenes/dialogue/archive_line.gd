extends "res://scenes/common/kit/part.gd"

const SPEAKER_X := 3
const BODY_X := 66

var key := ""
var speaker := ""
var words := ""
var current := false


func _speaker_size() -> int:
	return 12 if speaker == "고른 선택" else 14


func _body_x() -> float:
	var px := _speaker_size()
	var width := ceilf(width_of(speaker, px))
	# 일곱 글자 폭을 넘는 긴 직함은 기존 화자 칸에서 단어별로 나눈다.
	if width > 7 * px:
		return BODY_X
	return maxf(BODY_X, SPEAKER_X + width + 5)


func _paragraph() -> TextParagraph:
	var paragraph := wrapped(words, size.x - 155 - (_body_x() - BODY_X), 17)
	paragraph.alignment = HORIZONTAL_ALIGNMENT_LEFT
	paragraph.line_spacing = 5
	return paragraph


func _speaker_paragraph() -> TextParagraph:
	var paragraph := wrapped(speaker, _body_x() - SPEAKER_X - 5, _speaker_size())
	paragraph.alignment = HORIZONTAL_ALIGNMENT_LEFT
	paragraph.line_spacing = 3
	return paragraph


func _get_minimum_size() -> Vector2:
	var height := maxf(_speaker_paragraph().get_size().y, _paragraph().get_size().y)
	return Vector2(180, maxf(62, height + 32))


func _draw() -> void:
	if get_index() > 0:
		draw_line(Vector2.ZERO, Vector2(size.x, 0), Color(T.MUTED, .2))
	var active := not disabled and (hot() or is_hovered())
	var body_x := _body_x()
	var body := _paragraph()
	var who := _speaker_paragraph()
	var y := (size.y - maxf(who.get_size().y, body.get_size().y)) / 2
	who.draw(get_canvas_item(), Vector2(SPEAKER_X, y + 2), T.MUTED)
	body.draw(get_canvas_item(), Vector2(body_x, y), T.ACCENT if active else T.COPY)
	if current or active:
		var jump := "현재" if current else "여기부터"
		var x := size.x - width_of(jump, 11, kit.default_font) - 3
		write(jump, x, size.y / 2, 11, T.MUTED if current else T.ACCENT, kit.default_font)
	if hot():
		for i in body.get_line_count():
			var line := body.get_line_size(i)
			y += line.y
			draw_line(Vector2(body_x, y), Vector2(body_x + line.x, y), Color(T.ACCENT, .37))
			y += body.line_spacing
