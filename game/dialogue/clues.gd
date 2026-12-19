extends "res://dialogue/global_ids.gd"


func _init(path: String, definitions: Dictionary) -> void:
	super(path, definitions, "clues", "전역 단서")


func load_clues() -> Dictionary:
	return load_ids()


func save_clues(current: Dictionary, next: Dictionary) -> String:
	return save_ids(current, next)


func remove_clues() -> String:
	var directory := DirAccess.open(_path.get_base_dir())
	if directory == null:
		return _error("단서 폴더를 확인할 수 없습니다. (%s)" % error_string(DirAccess.get_open_error()))

	# 복구본을 남긴 채 본 파일만 지우면 다음 실행에서 단서가 되살아난다.
	var backup := _path + ".bak"
	var recovery := FileAccess.open(backup, FileAccess.READ)
	if recovery != null:
		recovery.close()
		return _error("복구본이 남아 있어 초기화할 수 없습니다. (%s)" % backup)
	if not _missing(backup) or directory.is_link(backup.get_file()):
		return _error("복구본이 없는지 확인할 수 없습니다. (%s)" % backup)

	var name := _path.get_file()
	if directory.dir_exists(name) or directory.is_link(name):
		return _error("단서 경로가 일반 파일이 아닙니다.")
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null:
		var reason := error_string(FileAccess.get_open_error())
		return "" if _missing(_path) else _error("단서 파일을 확인할 수 없습니다. (%s)" % reason)
	file.close()
	var result := directory.remove(name)
	return "" if result == OK else _error("파일을 삭제할 수 없습니다. (%s)" % error_string(result))
