extends "res://scenes/common/kit/command.gd"


# 입력과 초점은 모듈이 소유하고, 명령은 기존 클릭 영역 안에서만 그린다.
func _init() -> void:
	super()
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	menu = true
	em = T.ENTRY


func place(word: String, area: Rect2) -> void:
	text = word
	size = get_minimum_size()
	position = area.get_center() - size / 2
	show()


func hot() -> bool:
	return true
