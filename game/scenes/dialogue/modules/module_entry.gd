extends "res://scenes/common/kit/entry.gd"

# 모듈이 방향키로 짚은 줄을 표시하되, 실제 키 입력은 모듈에 남긴다.
var pointed := false:
	set(value):
		pointed = value
		queue_redraw()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	focus_mode = FOCUS_NONE
	em = T.COMMAND


func hot() -> bool:
	return pointed
