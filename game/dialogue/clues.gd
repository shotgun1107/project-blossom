extends RefCounted

const VERSION := 1

var _path: String
var _definitions: Dictionary


func _init(path: String, definitions: Dictionary) -> void:
	_path = path
	_definitions = definitions


func load_clues() -> Dictionary:
	if _path.is_empty():
		return {"clues": {}}
	var path := _path
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null and _missing(path):
		# Windows에서 교체나 복구가 중단되면 마지막 원본이 백업에 남는다.
		path += ".bak"
		file = FileAccess.open(path, FileAccess.READ)
		if file == null and _missing(path):
			return {"clues": {}}
	if file == null:
		return {"error": _error("파일을 열 수 없습니다. (%s)" % error_string(FileAccess.get_open_error()))}
	var length := file.get_length()
	var bytes := file.get_buffer(length)
	var read_error := file.get_error()
	file.close()
	if bytes.size() != length or read_error != OK:
		return {"error": _error("파일을 끝까지 읽을 수 없습니다.")}
	return _parse_clues(bytes.get_string_from_utf8())


func _parse_clues(contents: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(contents) != OK or not parser.data is Dictionary:
		return {"error": _error("JSON 형식이 잘못되었습니다.")}
	var data: Dictionary = parser.data
	var version: Variant = data.get("version")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or version != VERSION:
		return {"error": _error("지원하지 않는 버전입니다: %s" % str(version))}
	var ids: Variant = data.get("clues")
	if not ids is Array or data.size() != 2:
		return {"error": _error("단서 목록의 형식이 잘못되었습니다.")}
	var clues: Dictionary = {}
	for id: Variant in ids:
		if not id is String or not _definitions.has(id):
			return {"error": _error("선언되지 않은 ID입니다: %s" % str(id))}
		if clues.has(id):
			return {"error": _error("중복된 ID입니다: %s" % id)}
		clues[id] = true
	return {"clues": clues}


func save_clues(current: Dictionary, next: Dictionary) -> String:
	if _path.is_empty() or current == next:
		return ""
	# 진행 중 외부에서 바뀐 파일이나 손상된 원본을 덮어쓰지 않는다.
	var loaded := load_clues()
	if loaded.has("error"):
		return loaded["error"]
	if loaded["clues"] != current:
		return _error("파일의 단서가 바뀌어 덮어쓸 수 없습니다.")
	for id: Variant in next:
		if not id is String or not _definitions.has(id) or not next[id] is bool or not next[id]:
			return _error("저장할 단서 집합에 잘못된 ID나 값이 있습니다: %s" % str(id))

	var ids := next.keys()
	ids.sort()
	var contents := JSON.stringify({"version": VERSION, "clues": ids})
	var temp := "%s.%d.%d.tmp" % [_path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return _error("임시 파일을 열 수 없습니다. (%s)" % error_string(FileAccess.get_open_error()))
	var written := file.store_string(contents)
	file.close()
	var error := ""
	if not written or FileAccess.get_file_as_string(temp) != contents:
		error = _error("임시 파일에 전부 쓸 수 없습니다.")
	else:
		error = _replace(temp)
	if not error.is_empty():
		DirAccess.remove_absolute(temp)
	return error


func _missing(path: String) -> bool:
	return (
		FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		and not DirAccess.dir_exists_absolute(path)
	)


func _replace(temp: String) -> String:
	var backup := _path + ".bak"
	var moved_original := false
	# Windows의 rename은 대상을 먼저 삭제하므로 원본을 보관한 뒤 교체한다.
	if OS.get_name() == "Windows" and FileAccess.file_exists(_path):
		var backup_error := DirAccess.rename_absolute(_path, backup)
		if backup_error != OK:
			return _error("원본을 보관할 수 없습니다. (%s)" % error_string(backup_error))
		moved_original = true
	var install_error := _install_temp(temp)
	if install_error != OK:
		var reason := "파일을 교체할 수 없습니다. (%s)" % error_string(install_error)
		if moved_original and DirAccess.rename_absolute(backup, _path) != OK:
			reason += " 원본은 %s에 남아 있습니다." % backup
		return _error(reason)
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return ""


func _install_temp(temp: String) -> Error:
	return DirAccess.rename_absolute(temp, _path)


func _error(reason: String) -> String:
	return "전역 단서 · %s · %s" % [_path, reason]
