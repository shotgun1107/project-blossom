extends Control


func _ready() -> void:
	# 640×360 시험 화면에서 정사각 배경이 차지하는 뷰포트 사각형.
	get_parent().set_background_rect(Rect2(140, 0, 360, 360))
