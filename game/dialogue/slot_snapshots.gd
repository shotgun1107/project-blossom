extends RefCounted

## 파일을 열지 않고 대본의 대기점과 저장 사본을 대조한다.

const Condition = preload("res://dialogue/condition.gd")
const History = preload("res://dialogue/history.gd")
const Runner = preload("res://dialogue/runner.gd")
const LEGACY_MUSIC_VOLUME := 100
const HISTORY_ERROR := "history의 형식 또는 길이가 잘못되었습니다."
const BACKLOG_ERROR := "백로그의 형식 또는 길이가 잘못되었습니다."

# 대본의 ID 한 조각과 #RRGGBB 리터럴 규칙을 따른다.
static var _filter_id := RegEx.create_from_string(r"\A[가-힣A-Za-z][가-힣A-Za-z0-9_]*\z")
static var _filter_color := RegEx.create_from_string(r"\A#[0-9A-Fa-f]{6}\z")

var _program: Dictionary
var _speakers: Dictionary = {}
var _checkpoint_cursors: Dictionary = {}


func _init(program: Dictionary) -> void:
	_program = program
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


func has_checkpoint(id: String) -> bool:
	return _checkpoint_cursors.has(id)


func validate_resume(history: History) -> String:
	if not _within_history_limit(history.previous):
		return HISTORY_ERROR
	var reason := _validate_snapshot_format(history.current, true)
	if not reason.is_empty():
		return "current · " + reason
	for index in range(history.previous.size()):
		reason = _validate_snapshot_format(history.previous[index], false)
		if not reason.is_empty():
			return "history[%d] · %s" % [index, reason]
	return ""


func restore_history(data: Dictionary, id: String) -> Dictionary:
	var history := History.new()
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
	return {"history": history}


func verify_module_round_trip(history: History, contents: String) -> String:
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
	if snapshot.has("regression_notice") and not _valid_notice(snapshot):
		reason = "회귀 안내의 복귀점 또는 기억 글 키가 잘못되었습니다."
	elif command["op"] == "플레이":
		reason = _validate_module(snapshot, command["값"]["모듈"], is_current)
	elif snapshot.has("module"):
		reason = "플레이 대기점이 아닌 곳에 모듈 사본이 있습니다."
	return reason


func _valid_notice(snapshot: Dictionary) -> bool:
	var id: Variant = snapshot.get("current_checkpoint")
	var keys: Variant = snapshot["regression_notice"]
	if not id is String or not keys is Array:
		return false
	if not Runner._matches_checkpoint(_program["scenes"], snapshot["cursor"], id):
		return false
	var seen := {}
	for key: Variant in keys:
		if not key is String or not _program.get("clues", {}).has(key) or seen.has(key):
			return false
		seen[key] = true
	return true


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
	if not state is Dictionary:
		return "상태 형식이 잘못되었습니다."
	# 기존 슬롯의 현재·이력·복귀점에는 회차 상태가 없다. 일반 상태 누락은 여전히 오류다.
	if state.size() < variables.size():
		for id: String in variables:
			if not state.has(id) and variables[id].get("범위") == "회차":
				state[id] = variables[id]["기본값"]
	if state.size() != variables.size():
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
	if not entry is Dictionary:
		return false
	var speaker: Variant = entry.get("name_key")
	var text: Variant = entry.get("text_key")
	var substitutions: Variant = entry.get("substitutions")
	if not speaker is String or not text is String or _speakers.get(text) != speaker:
		return false
	if not substitutions is Dictionary:
		return false
	# 긴 이력에서는 같은 줄이 여러 백로그에 들어간다. 항목마다 값 배열을 만들지 않는다.
	for key: Variant in substitutions:
		if not substitutions[key] is String:
			return false
	return true


func _speaker(actor: Variant) -> String:
	return "" if actor == null else _program["characters"][actor]["이름"]
