extends RefCounted

## 한 작업에서 슬롯의 형식과 참조를 검증한다. 사본의 원문은 호출자가 읽어서 제공한다.

const BoardStore = preload("res://dialogue/board_store.gd")
const Condition = preload("res://dialogue/condition.gd")
const History = preload("res://dialogue/history.gd")
const Snapshots = preload("res://dialogue/slot_snapshots.gd")
const VERSION := 2
const BOARD_VERSION := 1
const RESUME := "resume"
const CHECKPOINT := "checkpoint"
const SELF := "self"
const LINK_CACHE_LIMIT := 128

var _draft: Dictionary
var _snapshots: Snapshots
var _script_hash: String
var _read_checkpoint: Callable
var _verify_checkpoint: Callable
var _checkpoint_links: Dictionary[Array, Array]
# 강제회귀 한 번 동안 의존 사본까지 모두 통과한 해시와 선언 ID만 공유한다.
var _completed: Dictionary[String, String] = {}


func _init(
	draft: Dictionary,
	snapshots: Snapshots,
	script_hash: String,
	read_checkpoint: Callable,
	checkpoint_links: Dictionary[Array, Array] = {},
	verify_checkpoint := Callable()
) -> void:
	_draft = draft
	_snapshots = snapshots
	_script_hash = script_hash
	_read_checkpoint = read_checkpoint
	_verify_checkpoint = verify_checkpoint if verify_checkpoint.is_valid() else read_checkpoint
	_checkpoint_links = checkpoint_links


func load_checkpoint(id: String, digest: String) -> Dictionary:
	var contents: Dictionary = _read_checkpoint.call(id, digest)
	if contents.has("error"):
		return contents
	var result := read(contents["text"], CHECKPOINT, id, digest)
	if result.has("error"):
		result["error"] = "복귀점 %s (%s) · %s" % [id, digest, result["error"]]
	return result


# 강제회귀는 대상 사본의 이력과 회귀 직전 방문 목록을 한 번에 검사한다.
func validate_visits(refs: Dictionary) -> String:
	for id: String in refs:
		if _completed.get(refs[id]) == id:
			continue
		var loaded := load_checkpoint(id, refs[id])
		if loaded.has("error"):
			return loaded["error"]
	return ""


func validate_checkpoint_refs(history: History) -> String:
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


func read(contents: String, kind: String, id := "", digest := "") -> Dictionary:
	var pending: Array[Array] = []
	var result := _decode(contents, kind, id, digest, pending)
	if result.has("error"):
		return result
	var direct_count := pending.size()
	var verified := {}
	var reason := _verify_references(pending, verified)
	if not reason.is_empty():
		return {"error": reason}
	if kind == CHECKPOINT:
		_completed.merge(verified)
		_completed[digest] = id
		# 새 복귀점은 디스크에 쓰기 전에 이 경로를 지난다. 직후 자동 저장 때도 재사용한다.
		if contents.sha256_text() == digest:
			_remember_links([id, digest], pending, direct_count)
	return result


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
	reason = _migrate_board(data, legacy)
	if not reason.is_empty():
		return {"error": reason}
	reason = _restore_history_refs(result["history"], legacy, pending, id, digest)
	return result if reason.is_empty() else {"error": reason}


func _migrate_board(data: Dictionary, legacy: bool) -> String:
	if data.has("board_version"):
		if (
			not Condition.is_script_integer(data.board_version)
			or data.board_version != BOARD_VERSION
		):
			return "보드 저장 버전이 다릅니다."
		return ""
	for point: Dictionary in data["history"] + [data["current"]]:
		var module: Dictionary = point.get("module", {})
		if (
			module.has("entry_board")
			or (point.has("board") and not (legacy and point.board == History.EMPTY_BOARD))
		):
			return "보드 저장 버전이 없습니다."
		point["board"] = History.EMPTY_BOARD.duplicate(true)
		if module.has("current"):
			module["entry_board"] = History.EMPTY_BOARD.duplicate(true)
	return ""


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
	var error := BoardStore.validate(_draft, point)
	if legacy or not error.is_empty():
		if legacy:
			point["current_checkpoint"] = null
			point["checkpoint_refs"] = {}
		return error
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
		elif not id is String or not valid_hash(refs[id]):
			return "복귀점 참조 해시가 잘못되었습니다. (%s)" % str(id)
		else:
			pending.append([id, refs[id]])
	return ""


func _remember_links(key: Array, refs: Array[Array], count: int) -> void:
	# 이력에 반복되는 같은 참조는 한 번만 둔다. 같은 ID의 옛 해시도 순서대로 검사한다.
	if _checkpoint_links.has(key):
		return
	var unique: Dictionary[Array, bool] = {}
	for index in range(count):
		unique[refs[index]] = true
		if unique.size() > LINK_CACHE_LIMIT:
			return
	if _checkpoint_links.size() >= LINK_CACHE_LIMIT:
		_checkpoint_links.erase(_checkpoint_links.keys()[0])
	_checkpoint_links[key] = unique.keys()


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
		# 다른 루트에서 같은 해시를 다른 ID로 참조하면 원래의 중첩 진단 위치를 유지한다.
		if _completed.get(digest) == id:
			verified[digest] = id
			continue
		var key := [id, digest]
		var known := _checkpoint_links.has(key)
		var read_file := _verify_checkpoint if known else _read_checkpoint
		var contents: Dictionary = read_file.call(id, digest)
		if contents.has("error"):
			return contents["error"]
		# 원문 바이트의 해시를 이번 작업에서 확인한 뒤에만 파싱을 생략한다.
		# 의존 파일은 바뀔 수 있으므로 재사용한 참조도 반드시 큐에 넣는다.
		if known:
			pending.append_array(_checkpoint_links[key])
		else:
			var refs: Array[Array] = []
			var result := _decode(contents["text"], CHECKPOINT, id, digest, refs)
			if result.has("error"):
				return "복귀점 %s (%s) · %s" % [id, digest, result["error"]]
			_remember_links(key, refs, refs.size())
			pending.append_array(refs)
		verified[digest] = id
	return ""


static func valid_hash(digest: Variant) -> bool:
	return (
		digest is String
		and digest.length() == 64
		and digest.is_valid_hex_number(false)
		and digest.to_lower() == digest
		and not digest.begins_with("-")
		and not digest.begins_with("+")
	)
