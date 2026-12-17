extends RefCounted

signal read_error(message: String)

enum SkipMode { READ_ONLY, ALL_LINES }

const Runner = preload("res://dialogue/runner.gd")
const Condition = preload("res://dialogue/condition.gd")
const SaveFile = preload("res://dialogue/save_file.gd")


class Settings:
	var characters_per_second := 30.0
	var instant_text := false
	var auto_advance := false
	var auto_delay := 2.0
	var skip_mode := SkipMode.READ_ONLY


class Segment:
	var effect_group := RefCounted.new()

	var _program: Dictionary
	var _cursor: Variant
	var _state: Dictionary
	var _response: Variant
	var _clues: Dictionary
	var _current_checkpoint: Variant
	var _checkpoints: Dictionary
	var _ahead: Array[Dictionary] = []
	var _planned := false
	var _line_key := ""

	func _init(
		program: Dictionary,
		cursor: Variant,
		state: Dictionary,
		response: Variant,
		clues: Dictionary,
		current_checkpoint: Variant = null,
		checkpoints: Dictionary = {}
	) -> void:
		_program = program
		_cursor = cursor
		_state = state
		_response = response
		_clues = clues
		_current_checkpoint = current_checkpoint
		_checkpoints = checkpoints

	func take_step(regress := Callable(), acquire := Callable()) -> Dictionary:
		var result: Dictionary
		if not _ahead.is_empty():
			result = _ahead.back()
		elif regress.is_valid() and _at_regression():
			return regress.call(_cursor, _state, _clues)
		else:
			result = _step()
		var event: Variant = result.get("event")
		if event != null and event["op"] == "카드획득" and acquire.is_valid():
			var error: String = acquire.call(event["값"])
			if not error.is_empty():
				return {"ok": false, "error": error, "cursor": _cursor, "retry_card": true}
		if not _ahead.is_empty():
			_ahead.pop_back()
		if result["ok"]:
			_advance(result)
		if event != null and is_popup(event):
			# 닫기 다음의 선조회와 연출 그룹은 팝업 앞 구간과 분리한다.
			_planned = false
			_line_key = ""
			effect_group = RefCounted.new()
		return result

	static func is_popup(event: Dictionary) -> bool:
		return event["op"] == "무대 연출" and event["값"]["종류"] == "팝업"

	func next_line_key() -> String:
		if _planned:
			return _line_key
		_planned = true
		# 전이 결과만 모으고, 저장과 화면 변경은 연결자가 명령 순서대로 반영한다.
		# 회귀는 실제 진행 때만 사본을 읽고 검증한다.
		var preview := Segment.new(
			_program, _cursor, _state, _response, _clues, _current_checkpoint, _checkpoints
		)
		while not preview._at_regression():
			var result := preview._step()
			_ahead.append(result)
			if not result["ok"]:
				break
			preview._advance(result)
			var event: Variant = result["event"]
			if event == null:
				continue
			if event["op"] == "대사":
				_line_key = event["글"]
				break
			if event["op"] in ["선택", "플레이", "엔딩"] or is_popup(event):
				break
		_ahead.reverse()
		return _line_key

	func _at_regression() -> bool:
		if not _cursor is Dictionary:
			return false
		var index: Variant = _cursor.get("index")
		var commands: Array = _program["scenes"].get(_cursor.get("scene"), [])
		return (
			Condition.is_script_integer(index)
			and index >= 0
			and index < commands.size()
			and commands[int(index)]["op"] == "강제회귀"
		)

	func _step() -> Dictionary:
		if _cursor == null:
			return {"ok": false, "error": "대본이 엔딩 없이 끝났습니다."}
		var result := Runner.step(
			_program, _cursor, _state, _response, _clues, _current_checkpoint, _checkpoints
		)
		if result["ok"]:
			result["from"] = _cursor
		return result

	func _advance(result: Dictionary) -> void:
		_cursor = result["cursor"]
		_state = result["state"]
		_clues = result["clues"]
		_current_checkpoint = result.get("current_checkpoint", _current_checkpoint)
		_response = null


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
	if (
		written
		and FileAccess.get_file_as_string(temp_path) == text
		and SaveFile.replace(temp_path, _path)
	):
		_dirty = false
		return
	DirAccess.remove_absolute(temp_path)
	read_error.emit("읽음 기록을 저장할 수 없습니다.")


func _missing(path: String) -> bool:
	return (
		FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		and not DirAccess.dir_exists_absolute(path)
	)
