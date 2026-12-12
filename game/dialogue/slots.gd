extends RefCounted

const Condition = preload("res://dialogue/condition.gd")
const History = preload("res://dialogue/history.gd")
const Snapshots = preload("res://dialogue/slot_snapshots.gd")
const VERSION := 2
const RESUME := "resume"
const CHECKPOINT := "checkpoint"
const SELF := "self"
const LEGACY_MUSIC_VOLUME := Snapshots.LEGACY_MUSIC_VOLUME
const HISTORY_ERROR := Snapshots.HISTORY_ERROR
const BACKLOG_ERROR := Snapshots.BACKLOG_ERROR
const AUTO := -1
const QUICK := -2

var _directory: String
var _script_hash: String
var _snapshots: Snapshots


func _init(directory: String, program: Dictionary, script_hash: String) -> void:
	_directory = directory
	_script_hash = script_hash
	_snapshots = Snapshots.new(program)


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
		reason = _read(contents, CHECKPOINT, id, digest).get("error", "")
	if reason.is_empty():
		var path := _checkpoint_path(digest)
		if FileAccess.file_exists(path):
			reason = _checkpoint_text(path, digest).get("error", "")
		else:
			reason = _write_file(path, contents)
	return {"hash": digest} if reason.is_empty() else {"error": label + reason}


func load_checkpoint(id: String, digest: String) -> Dictionary:
	var contents := _load_checkpoint_text(id, digest)
	if contents.has("error"):
		return contents
	var result := _read(contents["text"], CHECKPOINT, id, digest)
	if result.has("error"):
		result["error"] = "복귀점 %s (%s) · %s" % [id, digest, result["error"]]
	return result


func _encode(current: Dictionary, previous: Array[Dictionary], kind: String, id := "") -> String:
	var data := {
		"save_version": VERSION,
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


func load_slot(slot: int) -> Dictionary:
	var reason := _availability(slot)
	if not reason.is_empty():
		return {"error": _error(slot, reason)}
	var path := _path(_directory, slot)
	var file := FileAccess.open(path, FileAccess.READ)
	if (
		file == null
		and FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
		and not DirAccess.dir_exists_absolute(path)
	):
		file = FileAccess.open(path + ".bak", FileAccess.READ)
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
	var size := file.get_length()
	var bytes := file.get_buffer(size)
	file.close()
	if bytes.size() != size:
		return {"error": _error(slot, "슬롯 파일을 끝까지 읽을 수 없습니다.")}
	var result := _decode_utf8(bytes)
	if not result.has("error"):
		result = _read(result["text"], RESUME)
	if result.has("error"):
		result["error"] = _error(slot, result["error"])
	return result


# 저장 또는 불러오기 승인 시 메모리에 있는 이력의 참조를 다시 검사한다.
func validate_checkpoint_refs(history: History) -> String:
	# 이번 승인에서만 현재와 이력이 방문 목록을 공유한다.
	var verified := {}
	var reason := _verify_point_refs(history.current, verified)
	if not reason.is_empty():
		return "current · " + reason
	for index in range(history.previous.size()):
		reason = _verify_point_refs(history.previous[index], verified)
		if not reason.is_empty():
			return "history[%d] · %s" % [index, reason]
	return ""


func _verify_point_refs(point: Dictionary, verified: Dictionary) -> String:
	var pending: Array[Array] = []
	# 메모리에서는 구판·자기 참조의 정규화 없이 수집한다.
	var reason := _restore_references(point, false, pending)
	return _verify_references(pending, verified) if reason.is_empty() else reason


func _read(contents: String, kind: String, id := "", digest := "") -> Dictionary:
	var pending: Array[Array] = []
	var result := _decode(contents, kind, id, digest, pending)
	if result.has("error"):
		return result
	var reason := _verify_references(pending, {})
	return result if reason.is_empty() else {"error": reason}


func _decode(
	contents: String, kind: String, id: String, digest: String, pending: Array[Array]
) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(contents) != OK:
		var detail := "%d행 · %s" % [parser.get_error_line(), parser.get_error_message()]
		return {"error": "JSON 오류 (%s)" % detail}
	if not parser.data is Dictionary:
		return {"error": "슬롯의 루트는 객체여야 합니다."}
	var data: Dictionary = parser.data
	var reason := _validate_header(data, kind, id)
	if not reason.is_empty():
		return {"error": reason}
	var result := _snapshots.restore_history(data, id)
	if result.has("error"):
		return result
	var legacy := int(data["save_version"]) == 1
	reason = _restore_history_refs(result["history"], legacy, pending, id, digest)
	return result if reason.is_empty() else {"error": reason}


func _validate_header(data: Dictionary, kind: String, id: String) -> String:
	var raw_version: Variant = data.get("save_version")
	if not Condition.is_script_integer(raw_version):
		return "저장 버전은 정수여야 합니다. (%s)" % str(raw_version)
	var version := int(raw_version)
	var legacy := kind == RESUME and version == 1
	if version != VERSION and not legacy:
		return "저장 버전이 다릅니다. (%s)" % version
	if (
		(legacy and data.has("kind"))
		or (not legacy and not _string_matches(data.get("kind"), kind))
	):
		return "슬롯 종류(kind)가 경로와 일치하지 않습니다. (%s)" % kind
	if not _string_matches(data.get("script_hash"), _script_hash):
		return "대본 해시가 다릅니다."
	if kind == CHECKPOINT and not _string_matches(data.get("checkpoint_id"), id):
		return "복귀점 선언 ID가 참조와 일치하지 않습니다. (%s)" % id
	return ""


func _string_matches(value: Variant, expected: String) -> bool:
	return value is String and value == expected


func _restore_history_refs(
	history: History, legacy: bool, pending: Array[Array], owner := "", digest := ""
) -> String:
	var reason := _restore_references(history.current, legacy, pending, owner, digest)
	if not reason.is_empty():
		return "current · " + reason
	for index in range(history.previous.size()):
		reason = _restore_references(history.previous[index], legacy, pending)
		if not reason.is_empty():
			return "history[%d] · " % index + reason
	return ""


func _restore_references(
	point: Dictionary, legacy: bool, pending: Array[Array], owner := "", digest := ""
) -> String:
	if legacy:
		point["current_checkpoint"] = null
		point["checkpoint_refs"] = {}
		return ""
	var refs: Variant = point.get("checkpoint_refs")
	var current: Variant = point.get("current_checkpoint")
	if not refs is Dictionary or not point.has("current_checkpoint"):
		return "복귀점 참조 맵 또는 현재 ID가 없습니다."
	if (
		(not refs.is_empty() or typeof(current) != TYPE_NIL)
		and (not current is String or not refs.has(current))
	):
		return "현재 복귀점 ID가 참조 맵과 일치하지 않습니다."
	if (
		not owner.is_empty()
		and (not _string_matches(current, owner) or not _string_matches(refs.get(owner), SELF))
	):
		return "복귀점 현재 ID와 자기 참조(self)가 선언과 일치하지 않습니다. (%s)" % owner
	for id: Variant in refs:
		if not owner.is_empty() and _string_matches(id, owner):
			refs[id] = digest
		elif not id is String or not _valid_hash(refs[id]):
			return "복귀점 참조 해시가 잘못되었습니다. (%s)" % str(id)
		else:
			pending.append([id, refs[id]])
	return ""


func _verify_references(pending: Array[Array], verified: Dictionary) -> String:
	# 경로마다 예전 사본도 참조한다. 같은 파일은 한 번만 검증하고 재귀 깊이에 기대지 않는다.
	var index := 0
	while index < pending.size():
		var id: String = pending[index][0]
		var digest: String = pending[index][1]
		index += 1
		if verified.has(digest):
			if verified[digest] != id:
				return "하나의 복귀점 해시를 서로 다른 ID가 참조합니다. (%s, %s)" % [id, digest]
			continue
		var contents := _load_checkpoint_text(id, digest)
		if contents.has("error"):
			return contents["error"]
		var result := _decode(contents["text"], CHECKPOINT, id, digest, pending)
		if result.has("error"):
			return "복귀점 %s (%s) · %s" % [id, digest, result["error"]]
		verified[digest] = id
	return ""


func _load_checkpoint_text(id: String, digest: String) -> Dictionary:
	var label := "복귀점 %s (%s) · " % [id, digest]
	if _directory.is_empty() or _script_hash.is_empty() or not _snapshots.has_checkpoint(id):
		return {"error": label + "저장 경로 또는 대본의 복귀점 선언이 없습니다."}
	if not _valid_hash(digest):
		return {"error": label + "참조 해시가 잘못되었습니다."}
	var result := _checkpoint_text(_checkpoint_path(digest), digest)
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
	return _decode_utf8(bytes)


func _decode_utf8(bytes: PackedByteArray) -> Dictionary:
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


func _valid_hash(digest: Variant) -> bool:
	return (
		digest is String
		and digest.length() == 64
		and digest.is_valid_hex_number(false)
		and digest.to_lower() == digest
		and not digest.begins_with("-")
		and not digest.begins_with("+")
	)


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
	var backup := path + ".bak"
	# Windows의 rename은 대상을 먼저 지우므로 교체 실패나 중단에 대비한다.
	if OS.get_name() == "Windows" and FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, backup) != OK:
			return false
	if DirAccess.rename_absolute(temp, path) != OK:
		if not FileAccess.file_exists(path) and FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, path)
		return false
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return true
