extends RefCounted

const BoardStore = preload("res://dialogue/board_store.gd")
const History = preload("res://dialogue/history.gd")
const SaveFile = preload("res://dialogue/save_file.gd")
const Snapshots = preload("res://dialogue/slot_snapshots.gd")
const Validation = preload("res://dialogue/slot_validation.gd")
const VERSION := Validation.VERSION
const RESUME := Validation.RESUME
const CHECKPOINT := Validation.CHECKPOINT
const SELF := Validation.SELF
const LEGACY_MUSIC_VOLUME := Snapshots.LEGACY_MUSIC_VOLUME
const HISTORY_ERROR := Snapshots.HISTORY_ERROR
const BACKLOG_ERROR := Snapshots.BACKLOG_ERROR
const AUTO := -1
const QUICK := -2

var boards: BoardStore
var _directory: String
var _script_hash: String
var _snapshots: Snapshots
# 이 저장소의 대본에서 검증한 불변 사본의 직접 참조만 남긴다. 파일과 이력은 보관하지 않는다.
var _checkpoint_links: Dictionary[Array, Array] = {}


func _init(directory: String, program: Dictionary, script_hash: String) -> void:
	boards = BoardStore.new(directory, program)
	_directory = directory
	_script_hash = script_hash
	_snapshots = Snapshots.new(program)


# 대기 중 디스크가 바뀔 수 있으므로 저장·읽기·확인 승인마다 새로 시작한다.
func begin_validation() -> Validation:
	return Validation.new(
		boards.validation_board(),
		_snapshots,
		_script_hash,
		_load_checkpoint_text,
		_checkpoint_links,
		_load_checkpoint_text.bind(true)
	)


func save_slot(slot: int, history: History) -> String:
	var reason := _availability(slot)
	if not reason.is_empty():
		return _error(slot, reason)
	if history.current.is_empty():
		return _error(slot, "저장할 대기점이 없습니다.")
	reason = _snapshots.validate_resume(history)
	if reason.is_empty():
		reason = validate_checkpoint_refs(history)
	if not reason.is_empty():
		return _error(slot, reason)
	var contents := _encode(history.current, history.previous, RESUME)
	reason = _snapshots.verify_module_round_trip(history, contents)
	if reason.is_empty():
		reason = _write_file(_path(_directory, slot), contents)
	return "" if reason.is_empty() else _error(slot, reason)


# 호출자는 이 함수가 해시를 반환한 뒤에만 방문 맵을 교체한다.
func save_checkpoint(id: String, history: History) -> Dictionary:
	var label := "복귀점 %s · " % id
	if _directory.is_empty() or _script_hash.is_empty() or not _snapshots.has_checkpoint(id):
		return {"error": label + "저장 경로 또는 대본의 복귀점 선언이 없습니다."}
	if not history.current.get("checkpoint_refs") is Dictionary:
		return {"error": label + "저장할 대기점 또는 복귀점 참조 맵이 없습니다."}
	var current := history.current.duplicate(true)
	current["current_checkpoint"] = id
	current["checkpoint_refs"][id] = SELF
	var contents := _encode(current, history.previous, CHECKPOINT, id)
	var digest := contents.sha256_text()
	var reason := _snapshots.verify_module_round_trip(history, contents)
	if reason.is_empty():
		reason = begin_validation().read(contents, CHECKPOINT, id, digest).get("error", "")
	if reason.is_empty():
		var path := _checkpoint_path(digest)
		if FileAccess.file_exists(path):
			reason = _checkpoint_text(path, digest).get("error", "")
		else:
			reason = _write_file(path, contents)
	return {"hash": digest} if reason.is_empty() else {"error": label + reason}


func load_checkpoint(id: String, digest: String) -> Dictionary:
	return begin_validation().load_checkpoint(id, digest)


func validate_checkpoint_refs(history: History) -> String:
	return begin_validation().validate_checkpoint_refs(history)


func load_slot(slot: int) -> Dictionary:
	var reason := _availability(slot)
	if not reason.is_empty():
		return {"error": _error(slot, reason)}
	var path := _path(_directory, slot)
	var file := _open_slot(path)
	if file == null:
		var open_error := FileAccess.get_open_error()
		var message := _error(slot, "슬롯 파일을 열 수 없습니다. (%s)" % error_string(open_error))
		if (
			slot == QUICK
			and open_error == ERR_FILE_NOT_FOUND
			and not DirAccess.dir_exists_absolute(path)
		):
			message = "빠른 저장 파일이 없습니다."
		return {"error": message}
	var result := _read_slot_text(file)
	if not result.has("error"):
		result = begin_validation().read(result["text"], RESUME)
	if result.has("error"):
		result["error"] = _error(slot, result["error"])
	return result


# 표시할 커서와 실제로 읽은 파일의 시각만 꺼낸다. 복원 검사는 불러올 때 한다.
static func summarize_slot(directory: String, slot: int) -> Dictionary:
	if directory.is_empty():
		return {}
	var path := _path(directory, slot)
	var file := _open_slot(path)
	if file == null:
		var missing := (
			FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
			and not DirAccess.dir_exists_absolute(path)
			and not DirAccess.dir_exists_absolute(path + ".bak")
		)
		return {} if missing else {"error": true}
	var modified := FileAccess.get_modified_time(file.get_path())
	var decoded := _read_slot_text(file)
	var json := JSON.new()
	if not decoded.has("text") or json.parse(decoded["text"]) != OK or not json.data is Dictionary:
		return {"error": true}
	var current: Variant = json.data.get("current")
	var cursor: Variant = current.get("cursor") if current is Dictionary else null
	if not cursor is Dictionary or not cursor.get("scene") is String or cursor["scene"].is_empty():
		return {"error": true}
	return {"scene": cursor["scene"], "modified": modified}


static func _open_slot(path: String) -> FileAccess:
	var file := FileAccess.open(path, FileAccess.READ)
	if (
		file == null
		and FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		and not DirAccess.dir_exists_absolute(path)
	):
		return FileAccess.open(path + ".bak", FileAccess.READ)
	return file


static func _read_slot_text(file: FileAccess) -> Dictionary:
	var size := file.get_length()
	var bytes := file.get_buffer(size)
	file.close()
	if bytes.size() != size:
		return {"error": "슬롯 파일을 끝까지 읽을 수 없습니다."}
	return _decode_utf8(bytes)


func _encode(current: Dictionary, previous: Array[Dictionary], kind: String, id := "") -> String:
	var data := {
		"save_version": VERSION,
		"board_version": Validation.BOARD_VERSION,
		"kind": kind,
		"script_hash": _script_hash,
		"current": current,
		"history": previous,
	}
	if kind == CHECKPOINT:
		data["checkpoint_id"] = id
	return JSON.stringify(data, "", true, true)


func _write_file(path: String, contents: String) -> String:
	if (
		DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK
		or DirAccess.dir_exists_absolute(path)
	):
		return "슬롯 파일을 만들 수 없습니다."
	var temp := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "임시 파일을 열 수 없습니다."
	var bytes := contents.to_utf8_buffer()
	var written := file.store_buffer(bytes)
	file.close()
	if not written or FileAccess.get_file_as_bytes(temp) != bytes or not _replace(temp, path):
		DirAccess.remove_absolute(temp)
		return "슬롯 파일을 교체할 수 없습니다."
	return ""


func _load_checkpoint_text(id: String, digest: String, verify_only := false) -> Dictionary:
	var label := "복귀점 %s (%s) · " % [id, digest]
	if _directory.is_empty() or _script_hash.is_empty() or not _snapshots.has_checkpoint(id):
		return {"error": label + "저장 경로 또는 대본의 복귀점 선언이 없습니다."}
	if not Validation.valid_hash(digest):
		return {"error": label + "참조 해시가 잘못되었습니다."}
	var result := _checkpoint_text(_checkpoint_path(digest), digest)
	# 개발 세션은 메모리의 text를 돌려준다. 디스크와 마찬가지로 해시를 대조한다.
	if result.has("text") and result["text"].sha256_text() != digest:
		return {"error": label + "복귀점 파일 바이트의 해시가 참조와 다릅니다."}
	# 디스크의 전체 바이트는 이미 해시를 대조했다. 원문이 필요할 때만 변환한다.
	if result.has("bytes") and not verify_only:
		result = _decode_utf8(result["bytes"])
	if result.has("error"):
		result["error"] = label + result["error"]
	return result


func _checkpoint_text(path: String, digest: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "복귀점 파일을 열 수 없습니다. (%s)" % error_string(FileAccess.get_open_error())}
	var size := file.get_length()
	var bytes := file.get_buffer(size)
	file.close()
	var hash := HashingContext.new()
	if (
		bytes.is_empty()
		or bytes.size() != size
		or hash.start(HashingContext.HASH_SHA256) != OK
		or hash.update(bytes) != OK
		or hash.finish().hex_encode() != digest
	):
		return {"error": "복귀점 파일 바이트의 해시가 참조와 다릅니다."}
	return {"bytes": bytes}


static func _decode_utf8(bytes: PackedByteArray) -> Dictionary:
	# 기존 슬롯의 선두 서명 하나만 본문과 구별한다. 복귀점 해시는 그 앞에서 전체를 검사한다.
	if bytes.size() >= 3 and bytes[0] == 0xef and bytes[1] == 0xbb and bytes[2] == 0xbf:
		bytes = bytes.slice(3)
	# 텍스트 변환은 NUL 뒤를 잃거나 잘못된 UTF-8을 대체 문자로 바꿀 수 있다.
	if bytes.has(0):
		return {"error": "JSON 파일에 NUL 바이트가 있습니다."}
	var contents := bytes.get_string_from_utf8()
	if contents.to_utf8_buffer() != bytes:
		return {"error": "JSON 파일의 UTF-8이 손상되었습니다."}
	return {"text": contents}


func _checkpoint_path(digest: String) -> String:
	return _directory.path_join("checkpoints/%s.json" % digest)


func _availability(slot: int) -> String:
	if slot < 1 and slot not in [AUTO, QUICK]:
		return "슬롯 번호는 양의 정수여야 합니다."
	if _directory.is_empty() or _script_hash.is_empty():
		return "파일에서 읽은 실행 대본과 저장 경로가 필요합니다."
	return ""


static func has_slot(directory: String, slot: int) -> bool:
	var path := _path(directory, slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func slot_label(slot: int) -> String:
	match slot:
		AUTO:
			return "자동"
		QUICK:
			return "빠른"
	return "슬롯 %d" % slot


static func _path(directory: String, slot: int) -> String:
	match slot:
		AUTO:
			return directory.path_join("auto.json")
		QUICK:
			return directory.path_join("quick.json")
	return directory.path_join("%d.json" % slot)


func _error(slot: int, reason: String) -> String:
	return "%s · %s" % [slot_label(slot), reason]


func _replace(temp: String, path: String) -> bool:
	return SaveFile.replace(temp, path)
