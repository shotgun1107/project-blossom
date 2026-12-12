extends RefCounted

const Condition = preload("res://dialogue/condition.gd")
const History = preload("res://dialogue/history.gd")
const Runner = preload("res://dialogue/runner.gd")
const VERSION := 2
const RESUME := "resume"
const CHECKPOINT := "checkpoint"
const SELF := "self"
const LEGACY_MUSIC_VOLUME := 100
const HISTORY_ERROR := "history의 형식 또는 길이가 잘못되었습니다."
const BACKLOG_ERROR := "백로그의 형식 또는 길이가 잘못되었습니다."
const AUTO := -1
const QUICK := -2

# 대본의 ID 한 조각과 #RRGGBB 리터럴 규칙을 따른다.
static var _filter_id := RegEx.create_from_string(r"\A[가-힣A-Za-z][가-힣A-Za-z0-9_]*\z")
static var _filter_color := RegEx.create_from_string(r"\A#[0-9A-Fa-f]{6}\z")

var _directory: String
var _program: Dictionary
var _script_hash: String
var _speakers: Dictionary = {}
var _checkpoint_cursors: Dictionary = {}


func _init(directory: String, program: Dictionary, script_hash: String) -> void:
	_directory = directory
	_program = program
	_script_hash = script_hash
	for scene: String in program["scenes"]:
		var commands: Array = program["scenes"][scene]
		for index in range(commands.size()):
			var command: Dictionary = commands[index]
			if command["op"] == "대사":
				_speakers[command["글"]] = _speaker(command["인물"])
			if (
				command["op"] == "복귀점"
				and index + 1 < commands.size()
				and commands[index + 1]["op"] in ["대사", "선택"]
			):
				_checkpoint_cursors[command["값"]] = {"scene": scene, "index": index + 1}


func save_slot(slot: int, history: History) -> String:
	var reason := _availability(slot)
	if not reason.is_empty():
		return _error(slot, reason)
	if history.current.is_empty():
		return _error(slot, "저장할 대기점이 없습니다.")
	reason = _validate_resume(history)
	if not reason.is_empty():
		return _error(slot, reason)
	var contents := _encode(history.current, history.previous, RESUME)
	reason = _verify_module_round_trip(history, contents)
	if reason.is_empty():
		reason = _write_file(_path(_directory, slot), contents)
	return "" if reason.is_empty() else _error(slot, reason)


func _validate_resume(history: History) -> String:
	if not _within_history_limit(history.previous):
		return HISTORY_ERROR
	var reason := _validate_snapshot_format(history.current, true)
	if not reason.is_empty():
		return "current · " + reason
	for index in range(history.previous.size()):
		reason = _validate_snapshot_format(history.previous[index], false)
		if not reason.is_empty():
			return "history[%d] · %s" % [index, reason]
	return validate_checkpoint_refs(history)


# 호출자는 이 함수가 해시를 반환한 뒤에만 방문 맵을 교체한다.
func save_checkpoint(id: String, history: History) -> Dictionary:
	var label := "복귀점 %s · " % id
	if _directory.is_empty() or _script_hash.is_empty() or not _checkpoint_cursors.has(id):
		return {"error": label + "저장 경로 또는 대본의 복귀점 선언이 없습니다."}
	if not history.current.get("checkpoint_refs") is Dictionary:
		return {"error": label + "저장할 대기점 또는 복귀점 참조 맵이 없습니다."}
	var current := history.current.duplicate(true)
	current["current_checkpoint"] = id
	current["checkpoint_refs"][id] = SELF
	var contents := _encode(current, history.previous, CHECKPOINT, id)
	var digest := contents.sha256_text()
	var reason := _verify_module_round_trip(history, contents)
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


func _verify_module_round_trip(history: History, contents: String) -> String:
	if not (
		history.current.has("module")
		or history.previous.any(func(point: Dictionary) -> bool: return point.has("module"))
	):
		return ""
	var decoded: Variant = JSON.parse_string(contents)
	var reason := "플레이 모듈 사본을 JSON에서 원래 값 그대로 읽을 수 없습니다."
	if not decoded is Dictionary:
		return reason
	if not _module_matches(history.current, decoded["current"]):
		return "current · " + reason
	for index in range(history.previous.size()):
		if not _module_matches(history.previous[index], decoded["history"][index]):
			return "history[%d] · %s" % [index, reason]
	return ""


func _module_matches(original: Dictionary, decoded: Dictionary) -> bool:
	return not original.has("module") or _same_json_value(original["module"], decoded["module"])


func _same_json_value(original: Variant, decoded: Variant) -> bool:
	if original is Dictionary:
		return decoded is Dictionary and _same_json_object(original, decoded)
	if original is Array:
		return decoded is Array and _same_json_array(original, decoded)
	if original is int and decoded is float:
		# Godot은 JSON 정수도 실수로 읽는다. 변환 범위와 실제 자릿수를 모두 확인한다.
		return (
			decoded >= -9223372036854775808.0
			and decoded < 9223372036854775808.0
			and float(original) == decoded
			and int(decoded) == original
		)
	return is_same(original, decoded)


func _same_json_object(original: Dictionary, decoded: Dictionary) -> bool:
	if original.size() != decoded.size():
		return false
	for key: Variant in original:
		if not decoded.has(key) or not _same_json_value(original[key], decoded[key]):
			return false
	return true


func _same_json_array(original: Array, decoded: Array) -> bool:
	if original.size() != decoded.size():
		return false
	for index in range(original.size()):
		if not _same_json_value(original[index], decoded[index]):
			return false
	return true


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
	return _restore_history(data, id, digest, pending)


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


func _restore_history(
	data: Dictionary, id: String, digest: String, pending: Array[Array]
) -> Dictionary:
	var history := History.new()
	var legacy := int(data["save_version"]) == 1
	var current: Variant = data.get("current")
	var reason := _validate_snapshot(current, true)
	if reason.is_empty() and not id.is_empty() and current["cursor"] != _checkpoint_cursors[id]:
		reason = "커서가 선언 바로 다음 대사·선택을 가리키지 않습니다. (%s)" % id
	if not reason.is_empty():
		return {"error": "current · " + reason}
	var previous: Variant = data.get("history")
	if not _within_history_limit(previous):
		return {"error": HISTORY_ERROR}
	for index in range(previous.size()):
		reason = _validate_snapshot(previous[index], false)
		if not reason.is_empty():
			return {"error": "history[%d] · %s" % [index, reason]}
		history.previous.append(previous[index])
	history.current = current
	reason = _restore_history_refs(history, legacy, pending, id, digest)
	return {"history": history} if reason.is_empty() else {"error": reason}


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
	if _directory.is_empty() or _script_hash.is_empty() or not _checkpoint_cursors.has(id):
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


func _within_history_limit(items: Variant) -> bool:
	return items is Array and items.size() <= History.LIMIT


func _validate_snapshot(snapshot: Variant, is_current: bool) -> String:
	var reason := _validate_snapshot_format(snapshot, is_current)
	if not reason.is_empty():
		return reason
	var cursor: Dictionary = snapshot["cursor"]
	var command: Dictionary = _program["scenes"][cursor["scene"]][int(cursor["index"])]
	var state: Variant = snapshot["state"]
	reason = _validate_state(state)
	return (
		_validate_snapshot_step(snapshot, cursor, state, command) if reason.is_empty() else reason
	)


# 저장과 복원 양쪽에서 검사한다. 진행 중인 사본에 불러오기용 정규화를 적용하지 않는다.
func _validate_snapshot_format(snapshot: Variant, is_current: bool) -> String:
	if (
		not snapshot is Dictionary
		or not snapshot.has_all(["cursor", "next_cursor", "state", "stage", "event", "backlog"])
	):
		return "스냅샷 형식이 잘못되었습니다."
	if not _within_history_limit(snapshot["backlog"]):
		return BACKLOG_ERROR
	var cursor: Variant = snapshot["cursor"]
	if not _valid_cursor(cursor):
		return "커서의 형식 또는 범위가 잘못되었습니다."
	var command: Dictionary = _program["scenes"][cursor["scene"]][int(cursor["index"])]
	if command["op"] not in ["대사", "선택", "플레이", "엔딩"]:
		return "커서가 대기점이나 엔딩을 가리키지 않습니다."
	if command["op"] == "엔딩" and not is_current:
		return "이력에는 대사·선택·플레이 대기점만 저장할 수 있습니다."
	var reason := ""
	if command["op"] == "플레이":
		reason = _validate_module(snapshot, command["값"]["모듈"], is_current)
	elif snapshot.has("module"):
		reason = "플레이 대기점이 아닌 곳에 모듈 사본이 있습니다."
	return reason


func _validate_module(snapshot: Dictionary, id: String, is_current: bool) -> String:
	var saved: Variant = snapshot.get("module")
	var version: Variant = _program.get("modules", {}).get(id, {}).get("저장판")
	if not saved is Dictionary or not saved.get("id") is String or saved["id"] != id:
		return "플레이 모듈 ID가 대기점과 일치하지 않습니다. (%s)" % id
	if not (
		Condition.is_script_integer(version)
		and Condition.is_script_integer(saved.get("version"))
		and saved["version"] == version
	):
		return "플레이 모듈 저장판이 다릅니다. (%s)" % id
	if not (saved.get("entry") is Dictionary and saved.get("scene_autosave_pending") is bool):
		return "플레이 모듈 진입 사본 또는 장면 자동 저장 정보의 형식이 잘못되었습니다. (%s)" % id
	if is_current:
		return (
			_validate_snapshot_backlog(saved.get("entry_backlog"), {"op": "플레이"})
			if saved.get("current") is Dictionary
			else "플레이 모듈 현재 사본이 객체가 아닙니다. (%s)" % id
		)
	if saved.has("current") or saved.has("entry_backlog"):
		return "이력의 플레이 대기점에는 진입 사본과 진입 백로그만 둘 수 있습니다."
	return ""


func _validate_snapshot_step(
	snapshot: Dictionary, cursor: Dictionary, state: Dictionary, command: Dictionary
) -> String:
	var expected: Dictionary
	if command["op"] == "선택":
		# 저장한 목록은 형식만 확인한다. 현재 단서로는 대기점을 열 때만 다시 계산한다.
		var saved: Variant = snapshot["event"]
		if not saved is Dictionary or not _valid_saved_options(saved.get("options"), command["값"]):
			return "표시 이벤트가 대기점과 일치하지 않습니다."
		expected = {"cursor": cursor, "event": {"op": "선택", "options": saved["options"]}}
	else:
		expected = Runner.step(_program, cursor, state)
		if not expected["ok"]:
			return "대기점이 유효하지 않습니다. " + expected["error"]
	var next: Variant = snapshot["next_cursor"]
	var expected_next: Variant = expected["cursor"]
	if expected_next == null:
		if next != null:
			return "엔딩의 다음 커서는 비어 있어야 합니다."
	elif (
		not _valid_cursor(next)
		or next["scene"] != expected_next["scene"]
		or int(next["index"]) != expected_next["index"]
	):
		return "다음 커서가 대기점과 일치하지 않습니다."
	var reason := _validate_snapshot_view(snapshot, expected["event"])
	if not reason.is_empty():
		return reason
	cursor["index"] = int(cursor["index"])
	if next != null:
		next["index"] = int(next["index"])
	return ""


func _valid_saved_options(options: Variant, declared: Array) -> bool:
	if not options is Array or options.is_empty():
		return false
	if options.any(func(key: Variant) -> bool: return not key is String):
		return false
	var matched := 0
	for option: Dictionary in declared:
		if options[matched] == option["글"]:
			matched += 1
			if matched == options.size():
				return true
	return false


func _validate_snapshot_view(snapshot: Dictionary, event: Dictionary) -> String:
	var saved_event: Variant = snapshot["event"]
	if not saved_event is Dictionary:
		return "표시 이벤트가 대기점과 일치하지 않습니다."
	if event["op"] == "대사":
		event["name_key"] = _speaker(event["인물"])
		# 표시 당시 치환값은 아래에서 검증한 마지막 백로그 항목과 대조한다.
		if saved_event.has("substitutions"):
			event["substitutions"] = saved_event["substitutions"]
	elif event["op"] == "플레이":
		_normalize_module_args(saved_event.get("값"), event["값"]["인자"])
	if saved_event != event:
		return "표시 이벤트가 대기점과 일치하지 않습니다."
	if not _valid_stage(snapshot["stage"]):
		return "무대의 자원, 표정 또는 인물 순서가 잘못되었습니다."
	var stage: Dictionary = snapshot["stage"]
	var volume: Variant = stage.get("music_volume", LEGACY_MUSIC_VOLUME)
	if not Condition.is_script_integer(volume) or volume < 0 or volume > 100:
		return "무대 음악 목표 음량(music_volume)은 0~100 정수여야 합니다."
	stage["music_volume"] = int(volume)
	var reason := _validate_filters(stage)
	return _validate_snapshot_backlog(snapshot["backlog"], event) if reason.is_empty() else reason


func _validate_filters(stage: Dictionary) -> String:
	var filters: Variant = stage.get("filters", [])
	if not filters is Array:
		return "무대 필터 목록(filters)은 배열이어야 합니다."
	var seen: Dictionary = {}
	for index in range(filters.size()):
		var filter: Variant = filters[index]
		if not filter is Dictionary or filter.size() != 3 or not _valid_filter(filter):
			return "무대 필터 filters[%d]의 층, 색 또는 농도가 잘못되었습니다." % index
		var id: String = filter["층"]
		if seen.has(id):
			return "무대 필터 filters[%d]에 중복된 층이 있습니다. (%s)" % [index, id]
		seen[id] = true
		filter["농도"] = int(filter["농도"])
	stage["filters"] = filters
	return ""


func _valid_filter(filter: Dictionary) -> bool:
	var id: Variant = filter.get("층")
	var color: Variant = filter.get("색")
	var strength: Variant = filter.get("농도")
	return (
		id is String
		and _filter_id.search(id) != null
		and color is String
		and _filter_color.search(color) != null
		and Condition.is_script_integer(strength)
		and strength >= 0
		and strength <= 100
	)


func _normalize_module_args(request: Variant, expected: Dictionary) -> void:
	if not request is Dictionary or not request.get("인자") is Dictionary:
		return
	var args: Dictionary = request["인자"]
	for id: String in expected:
		if expected[id] is int and Condition.is_script_integer(args.get(id)):
			args[id] = int(args[id])


func _validate_snapshot_backlog(backlog: Variant, event: Dictionary) -> String:
	if not _within_history_limit(backlog):
		return BACKLOG_ERROR
	for entry: Variant in backlog:
		if not _valid_entry(entry):
			return "백로그 항목의 화자, 글 키 또는 치환값이 잘못되었습니다."
	if (
		event["op"] == "대사"
		and (
			backlog.is_empty()
			or (
				backlog.back()
				!= {
					"name_key": event["name_key"],
					"text_key": event["글"],
					"substitutions": event.get("substitutions", {}),
				}
			)
		)
	):
		return "백로그 마지막 항목이 현재 대사와 일치하지 않습니다."
	return ""


func _validate_state(state: Variant) -> String:
	var variables: Dictionary = _program["variables"]
	if not state is Dictionary or state.size() != variables.size():
		return "상태 형식이 잘못되었습니다."
	for id: String in variables:
		var definition: Dictionary = variables[id]
		var value: Variant = state.get(id)
		if definition["타입"] == "논리":
			if not value is bool:
				return "논리 상태의 타입이 잘못되었습니다. (%s)" % id
		elif definition["타입"] == "문자열열거":
			if not value is String or value not in definition["허용값"]:
				return "문자열열거 상태의 타입 또는 값이 잘못되었습니다. (%s)" % id
		elif (
			not Condition.is_script_integer(value)
			or value < definition["최소"]
			or value > definition["최대"]
		):
			return "정수 상태의 타입 또는 범위가 잘못되었습니다. (%s)" % id
		else:
			state[id] = int(value)
	return ""


func _valid_cursor(cursor: Variant) -> bool:
	if (
		not cursor is Dictionary
		or not cursor.get("scene") is String
		or not Condition.is_script_integer(cursor.get("index"))
	):
		return false
	var scenes: Dictionary = _program["scenes"]
	return (
		scenes.has(cursor["scene"])
		and cursor["index"] >= 0
		and cursor["index"] < scenes[cursor["scene"]].size()
	)


func _valid_stage(stage: Variant) -> bool:
	if (
		not stage is Dictionary
		or not stage.get("expressions") is Dictionary
		or not stage.get("order") is Array
	):
		return false
	if (
		not _valid_asset(stage.get("background"), "배경")
		or not _valid_asset(stage.get("music"), "음악")
	):
		return false
	var expressions: Dictionary = stage["expressions"]
	var order: Array = stage["order"]
	if order.size() != expressions.size():
		return false
	var characters: Dictionary = _program["characters"]
	var seen: Dictionary = {}
	for id: Variant in order:
		if not id is String or not characters.has(id) or seen.has(id):
			return false
		var pose: Variant = expressions.get(id)
		if not pose is String or pose not in characters[id]["표정"]:
			return false
		seen[id] = true
	return true


func _valid_asset(id: Variant, kind: String) -> bool:
	return id is String and (id.is_empty() or _program["assets"].get(id, {}).get("종류") == kind)


func _valid_entry(entry: Variant) -> bool:
	if (
		not entry is Dictionary
		or not entry.get("name_key") is String
		or not entry.get("text_key") is String
		or not entry.get("substitutions") is Dictionary
	):
		return false
	if _speakers.get(entry["text_key"]) != entry["name_key"]:
		return false
	for value: Variant in entry["substitutions"].values():
		if not value is String:
			return false
	return true


func _speaker(actor: Variant) -> String:
	return "" if actor == null else _program["characters"][actor]["이름"]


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
