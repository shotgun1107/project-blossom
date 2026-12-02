extends RefCounted

signal read_error(message: String)

enum SkipMode { READ_ONLY, ALL_LINES }


class Settings:
	var characters_per_second := 30.0
	var instant_text := false
	var auto_advance := false
	var auto_delay := 2.0
	var skip_mode := SkipMode.READ_ONLY


var _path: String
var _read: Dictionary[String, bool] = {}
var _dirty := false


func _init(path: String) -> void:
	_path = path


func load_history() -> bool:
	if _path.is_empty():
		return true
	var file := FileAccess.open(_path, FileAccess.READ)
	if file == null and _missing(_path):
		# Windows에서 교체가 중단되었으면 이전에 검증한 파일을 읽는다.
		var backup := _path + ".bak"
		file = FileAccess.open(backup, FileAccess.READ)
		if file == null and _missing(backup):
			return true
	if file == null:
		read_error.emit("읽음 기록을 열 수 없습니다. (%s)" % error_string(FileAccess.get_open_error()))
		return false
	return _load_history_file(file)


func _load_history_file(file: FileAccess) -> bool:
	var parser := JSON.new()
	var result := parser.parse(file.get_as_text())
	file.close()
	if result != OK or not parser.data is Dictionary:
		read_error.emit("읽음 기록의 형식이 잘못되었습니다.")
		return false

	var version: Variant = parser.data.get("version")
	var keys: Variant = parser.data.get("read")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or version != 1 or not keys is Array:
		read_error.emit("읽음 기록의 버전이나 읽은 대사 목록이 잘못되었습니다.")
		return false
	for key: Variant in keys:
		if not key is String or key.is_empty():
			read_error.emit("읽음 기록에 잘못된 글 키가 있습니다.")
			return false
	for key: String in keys:
		_read[key] = true
	return true


func has_read(key: String) -> bool:
	return _read.has(key)


func confirm(key: String) -> void:
	if not has_read(key):
		_read[key] = true
		_dirty = true
	if _path.is_empty() or not _dirty or not load_history():
		return

	var temp_path := "%s.%d.tmp" % [_path, OS.get_process_id()]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		read_error.emit("읽음 기록의 임시 파일을 열 수 없습니다.")
		return
	var keys := _read.keys()
	keys.sort()
	var text := JSON.stringify({"version": 1, "read": keys})
	var written := file.store_string(text)
	file.close()
	if written and FileAccess.get_file_as_string(temp_path) == text and _replace_history(temp_path):
		_dirty = false
		return
	DirAccess.remove_absolute(temp_path)
	read_error.emit("읽음 기록을 저장할 수 없습니다.")


func _missing(path: String) -> bool:
	return (
		FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		and not DirAccess.dir_exists_absolute(path)
	)


func _replace_history(temp_path: String) -> bool:
	var backup := _path + ".bak"
	# Windows의 DirAccess.rename은 대상 파일을 먼저 삭제한다.
	if OS.get_name() == "Windows" and FileAccess.file_exists(_path):
		if DirAccess.rename_absolute(_path, backup) != OK:
			return false
	if DirAccess.rename_absolute(temp_path, _path) != OK:
		# 복구 이동도 실패하면 다음 실행에서 백업을 읽는다.
		if not FileAccess.file_exists(_path) and FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, _path)
		return false
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return true
