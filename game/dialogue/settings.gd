extends RefCounted

signal settings_error(message: String)

const Playback = preload("res://dialogue/playback.gd")
const VERSION := 1
const LIMITS := {"characters_per_second": [5.0, 100.0], "auto_delay": [0.5, 5.0]}
const KEYS := ["characters_per_second", "instant_text", "auto_advance", "auto_delay", "skip_mode"]
const VOLUME_BUSES := {"master_volume": &"Master", "music_volume": &"Music", "sfx_volume": &"SFX"}
const SYSTEM_DEFAULTS := {
	"master_volume": 80,
	"music_volume": 80,
	"sfx_volume": 80,
	"fullscreen": false,
	"reduce_shake_flash": false,
	"duel_timing": true,
}

var _path: String


func _init(path: String) -> void:
	_path = path


func load_into(settings: Playback.Settings) -> bool:
	if _path.is_empty():
		return true
	var data := _read()
	if data.is_empty():
		return false
	for key: String in KEYS:
		settings.set(key, data[key])
	return true


func load_system() -> Dictionary:
	var data := _read() if not _path.is_empty() else SYSTEM_DEFAULTS
	var system := {}
	if not data.is_empty():
		for key: String in SYSTEM_DEFAULTS:
			system[key] = data[key]
	return system


func change(settings: Playback.Settings, key: String, value: Variant) -> bool:
	if not _save_change(key, value, KEYS):
		return false
	settings.set(key, value)
	return true


func change_system(key: String, value: Variant) -> bool:
	return _save_change(key, value, SYSTEM_DEFAULTS.keys())


func _save_change(key: String, value: Variant, allowed_keys: Array) -> bool:
	if key not in allowed_keys or not _valid(key, value):
		settings_error.emit("진행 설정 값이 잘못되었습니다. (%s)" % key)
		return false
	if not _path.is_empty():
		var data := _read()
		if data.is_empty():
			return false
		# 되감기로 꺼진 자동 진행 등 현재 재생 상태를 저장 파일에 옮기지 않는다.
		data[key] = value
		return _write(data)
	return true


func _read() -> Dictionary:
	var path := _path
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null and _missing(path):
		path += ".bak"
		file = FileAccess.open(path, FileAccess.READ)
		if file == null and _missing(path):
			var defaults := Playback.Settings.new()
			var data := SYSTEM_DEFAULTS.duplicate()
			data["version"] = VERSION
			for key: String in KEYS:
				data[key] = defaults.get(key)
			return data
	if file == null:
		settings_error.emit("진행 설정 파일을 열 수 없습니다. (%s)" % path)
		return {}
	var parser := JSON.new()
	var result := parser.parse(file.get_as_text())
	file.close()
	if result != OK or not parser.data is Dictionary:
		settings_error.emit("진행 설정 파일의 형식이 잘못되었습니다. (%s)" % path)
		return {}
	var data: Dictionary = parser.data
	var version: Variant = data.get("version")
	if typeof(version) not in [TYPE_INT, TYPE_FLOAT] or version != VERSION:
		settings_error.emit("진행 설정 파일의 버전이 잘못되었습니다. (%s)" % path)
		return {}
	for key: String in SYSTEM_DEFAULTS:
		if not data.has(key):
			data[key] = SYSTEM_DEFAULTS[key]
	for key: String in KEYS + SYSTEM_DEFAULTS.keys():
		if not _valid(key, data.get(key)):
			settings_error.emit("진행 설정 파일의 값이 잘못되었습니다. (%s · %s)" % [path, key])
			return {}
	data["skip_mode"] = int(data["skip_mode"])
	return data


func _valid(key: String, value: Variant) -> bool:
	if LIMITS.has(key):
		var limits: Array = LIMITS[key]
		return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= limits[0] and value <= limits[1]
	if key in VOLUME_BUSES:
		return (
			typeof(value) in [TYPE_INT, TYPE_FLOAT]
			and value >= 0
			and value <= 100
			and value == int(value)
		)
	match key:
		"instant_text", "auto_advance", "fullscreen", "reduce_shake_flash", "duel_timing":
			return value is bool
		"skip_mode":
			return (
				typeof(value) in [TYPE_INT, TYPE_FLOAT]
				and (value == Playback.SkipMode.READ_ONLY or value == Playback.SkipMode.ALL_LINES)
			)
	return false


func _missing(path: String) -> bool:
	return (
		FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		and not DirAccess.dir_exists_absolute(path)
	)


func _write(data: Dictionary) -> bool:
	var temp_path := "%s.%d.tmp" % [_path, OS.get_process_id()]
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file != null:
		var contents := JSON.stringify(data, "", true, true)
		var written := file.store_string(contents)
		file.close()
		if written and FileAccess.get_file_as_string(temp_path) == contents and _replace(temp_path):
			return true
		DirAccess.remove_absolute(temp_path)
	settings_error.emit("진행 설정 파일을 저장할 수 없습니다. (%s)" % _path)
	return false


func _replace(temp_path: String) -> bool:
	var backup := _path + ".bak"
	# Windows에서 기존 대상을 삭제한 뒤 이동에 실패하는 경우에 대비한다.
	if OS.get_name() == "Windows" and FileAccess.file_exists(_path):
		if DirAccess.rename_absolute(_path, backup) != OK:
			return false
	if DirAccess.rename_absolute(temp_path, _path) != OK:
		if not FileAccess.file_exists(_path) and FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, _path)
		return false
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return true
