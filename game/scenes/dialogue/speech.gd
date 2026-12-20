extends "res://scenes/common/kit/line.gd"


func _init() -> void:
	super()
	# 공용 부품의 Label 하나에서 출력량 제어와 본문 검증을 함께 한다.
	copy.name = "Body"
	focus_mode = FOCUS_NONE
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	super()
	$Advance.self_modulate = Color.TRANSPARENT
	$Advance.mouse_filter = MOUSE_FILTER_IGNORE
	$Advance.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	$Speaker.self_modulate = Color.TRANSPARENT


func present(words: String, who: String) -> void:
	speaker = who
	text = words
	$Advance.accessibility_name = (who + " " + words).strip_edges()
