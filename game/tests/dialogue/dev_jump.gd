extends SceneTree

# 릴리스 내보내기 검사에서는 같은 스크립트를 시험 사본의 시작 씬에 붙인다.
const Probe = preload("res://tests/dialogue/dev_jump_probe.gd")


func _initialize() -> void:
	root.add_child.call_deferred(Probe.new())
