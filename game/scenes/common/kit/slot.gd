extends "res://scenes/common/kit/part.gd"

# 목록이 검증한 표시 정보만 받는다. 저장과 불러오기는 호출자가 pressed에 연결한다.
var identifier := ""
var timestamp := ""
var excerpt := ""
var action := ""
var damaged := false
var divider := true


func present(id: String, place: String, date: String, line: String, verb: String) -> void:
	identifier = id
	timestamp = date
	excerpt = line
	action = verb
	damaged = false
	reason = ""
	disabled = verb.is_empty()
	text = place
	accessibility_name = " ".join([id, place, date, line, verb])


func unreadable(id: String, explanation: String) -> void:
	present(id, "읽기 실패", "", "", "")
	damaged = true
	reason = explanation


func _room() -> float:
	return maxf(1, size.x - 3.29 * em)


func _wraps() -> bool:
	var main := width_of(text, roundi(.89 * em))
	var extra := width_of(timestamp, T.CAPTION, kit.default_font)
	return damaged or main + extra + width_of(action, roundi(.78 * em)) + 1.52 * em > _room()


func _get_minimum_size() -> Vector2:
	var label := reason if reason else excerpt
	var h := 2.68 * em
	if timestamp and _wraps():
		h += T.CAPTION * 1.54
	if label:
		h += (
			.28 * em
			+ (
				kit
				. default_font
				. get_multiline_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, _room(), T.DETAIL)
				. y
			)
		)
	var w := 3.93 * em + width_of(text, roundi(.89 * em)) + width_of(action, roundi(.78 * em))
	return Vector2(w, maxf(3.5 * em, h))


func _draw() -> void:
	if divider:
		draw_line(Vector2.ZERO, Vector2(size.x, 0), T.LINE, T.RULE)
	if is_hovered() and not hot() and not disabled:
		draw_rect(Rect2(Vector2.ZERO, size), Color(T.TEXT, .05))
	var y := 1.32 * em if excerpt or reason or _wraps() else size.y / 2
	var px := roundi(1.11 * em)
	var id_width := width_of(identifier, px)
	var color := T.ACCENT if hot() else (T.DISABLED if disabled else T.MUTED)
	write(identifier, start((2.5 * em - id_width) / 2, id_width), y, px, color)
	var font: Font = kit.default_font if damaged else kit.voice
	px = T.LABEL if damaged else roundi(.89 * em)
	var w := width_of(text, px, font)
	var place_color := T.DANGER if damaged else (T.DISABLED if disabled else T.COPY)
	write(text, start(3.14 * em, w), y, px, place_color, font)
	if action:
		px = roundi(.78 * em)
		var verb_width := width_of(action, px)
		var x := start(size.x - .15 * em - verb_width, verb_width)
		write(action, x, y, px, tone(T.MUTED))
		if hot():
			ink(x, y + .69 * em, verb_width, tone())
	var offset := 3.14 * em
	if timestamp:
		if _wraps():
			y += T.CAPTION * 1.54
		else:
			offset += w + .88 * em
		var stamp := width_of(timestamp, T.CAPTION, kit.default_font)
		write(timestamp, start(offset, stamp), y, T.CAPTION, T.MUTED, kit.default_font)
	var label := reason if reason else excerpt
	if label:
		var align := HORIZONTAL_ALIGNMENT_RIGHT if kit.right else HORIZONTAL_ALIGNMENT_LEFT
		var pos := Vector2(
			start(3.14 * em, _room()), y + .94 * em + kit.default_font.get_ascent(T.DETAIL)
		)
		draw_multiline_string(kit.default_font, pos, label, align, _room(), T.DETAIL, -1, T.MUTED)
