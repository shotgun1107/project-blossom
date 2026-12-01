extends SceneTree


func _initialize() -> void:
	# 게임이 자동으로 불러오는 전역 노드까지 준비된 상태에서 각 스크립트를 읽는다.
	quit(0 if load_scripts("res://") else 1)


func load_scripts(folder: String) -> bool:
	if FileAccess.file_exists(folder.path_join(".gdignore")):
		return true
	for name in DirAccess.get_files_at(folder):
		if name.ends_with(".gd") and load(folder.path_join(name)) == null:
			return false
	for name in DirAccess.get_directories_at(folder):
		if not name.begins_with(".") and not load_scripts(folder.path_join(name)):
			return false
	return true
