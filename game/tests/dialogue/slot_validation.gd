extends SceneTree

const History = preload("res://dialogue/history.gd")
const Slots = preload("res://dialogue/slots.gd")
const Restore = preload("res://scenes/dialogue/slot_restore.gd")
const STAGE := {
	"background": "",
	"music": "",
	"expressions": {},
	"order": [],
	"music_volume": 100,
	"filters": []
}


class CountingSlots:
	extends Slots

	var reads: Array[String] = []

	func _checkpoint_text(path: String, digest: String) -> Dictionary:
		reads.append(digest)
		return super._checkpoint_text(path, digest)


class CountingSnapshots:
	extends "res://dialogue/slot_snapshots.gd"

	var checkpoints := 0

	func restore_history(data: Dictionary, id: String) -> Dictionary:
		if not id.is_empty():
			checkpoints += 1
		return super.restore_history(data, id)


var _directory := "user://slot-validation-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _program := {"characters": {}, "variables": {}, "assets": {}, "scenes": {"길": []}}
var _history := History.new()
var _store: CountingSlots
var _cursor: Dictionary
var _failures := 0


func _initialize() -> void:
	var measure := "--measure-slots" in OS.get_cmdline_user_args()
	if _prepare(16 if measure else 1):
		if measure:
			_measure()
		else:
			_check_cached_links()
			_check_missing_history()
			_check_wrong_id()
			_check_visits()
	for path: String in [_directory.path_join("checkpoints"), _directory]:
		if DirAccess.dir_exists_absolute(path):
			for name in DirAccess.get_files_at(path):
				_check(DirAccess.remove_absolute(path.path_join(name)) == OK, "시험 파일 정리")
			_check(DirAccess.remove_absolute(path) == OK, "시험 경로 정리")
	quit(0 if _failures == 0 else 1)


# 뒤쪽 절반에 복귀점 8개를 두어 뒤의 사본이 앞의 모든 사본을 참조하게 한다.
func _prepare(spacing: int) -> bool:
	var commands: Array = _program["scenes"]["길"]
	var count := 0
	for index in range(16 * spacing):
		if index >= 8 * spacing and index % spacing == 0:
			commands.append({"op": "복귀점", "값": "A%d" % count})
			count += 1
		commands.append({"op": "대사", "인물": null, "글": "L%03d" % index})
	_cursor = {"scene": "길", "index": commands.size()}
	commands.append({"op": "강제회귀", "값": {"구간": "A0", "과거": true}})
	_store = CountingSlots.new(_directory, _program, JSON.stringify(_program).sha256_text())
	for index in range(commands.size() - 1):
		if commands[index]["op"] != "대사":
			continue
		if not _history.current.is_empty():
			_history.remember_current()
		_history.arrive(
			{"scene": "길", "index": index},
			{"scene": "길", "index": index + 1},
			{},
			STAGE,
			commands[index].merged({"name_key": ""})
		)
		if index > 0 and commands[index - 1]["op"] == "복귀점":
			var declaration := {
				"from": {"scene": "길", "index": index - 1}, "event": commands[index - 1]
			}
			var reason := Restore.capture_checkpoint(_store, _history, declaration)
			if not _check(reason.is_empty(), reason):
				return false
	var error := _store.save_slot(1, _history)
	return _check(error.is_empty(), error)


func _regress() -> Dictionary:
	return Restore.regress(
		_cursor, {}, {}, _program, _store, History.checkpoint_context(_history.current)
	)


func _check_cached_links() -> void:
	# 편의 슬롯에는 A7만 직접 연결하고, 이전 7개 사본은 A7을 통해서만 도달하게 한다.
	var refs: Dictionary = _history.current["checkpoint_refs"]
	var last := History.new()
	last.current = _history.current.duplicate(true)
	last.current["checkpoint_refs"] = {"A7": refs["A7"]}
	var source := CountingSlots.new(_directory, _program, _store._script_hash)
	var snapshots := CountingSnapshots.new(_program)
	source._snapshots = snapshots
	if not _check(source.save_slot(3, last).is_empty(), "새 저장소에서 이전 사본들을 검증한다"):
		return
	_check(snapshots.checkpoints == 8, "첫 검증에서 직접·중첩 사본을 각각 한 번 해석한다")
	var slot := _directory.path_join("3.json")
	var original := FileAccess.get_file_as_bytes(slot)
	source.reads.clear()
	var loaded := source.load_slot(3)
	_check(
		(
			loaded.has("history")
			and loaded.history.current == last.current
			and source.reads.size() == 8
			and refs.values().all(source.reads.has)
			and snapshots.checkpoints == 8
		),
		"두 번째 검증도 모든 파일을 읽되 이미 검증한 이력은 다시 해석하지 않는다"
	)
	var wrong := last.current.duplicate(true)
	wrong["current_checkpoint"] = "A6"
	wrong["checkpoint_refs"] = {"A6": refs["A7"]}
	var other := History.new()
	other.current = wrong
	_check("선언 ID" in source.save_slot(3, other), "다른 ID에 같은 해시를 써도 재사용하지 않는다")

	var path := _directory.path_join("checkpoints/%s.json" % refs["A2"])
	var bytes := FileAccess.get_file_as_bytes(path)
	var damaged := bytes.duplicate()
	damaged[0] ^= 1
	if not _write_bytes(path, damaged):
		return
	for action: Callable in [
		source.validate_checkpoint_refs.bind(last), source.save_slot.bind(3, last)
	]:
		var reason: String = action.call()
		_check("복귀점 A2" in reason and "해시" in reason, "중첩 사본의 같은 크기 손상을 거절한다")
	_check(
		(
			"해시" in source.load_slot(3).get("error", "")
			and FileAccess.get_file_as_bytes(slot) == original
			and FileAccess.get_file_as_bytes(path) == damaged
		),
		"손상 뒤 불러오기도 거절하며 기존 슬롯과 손상 파일을 보존한다"
	)
	if _write_bytes(path, bytes):
		_check(source.load_slot(3).has("history"), "원본을 복구하면 다시 읽을 수 있다")
		_check_revisit(source, last, snapshots)


func _check_revisit(source: CountingSlots, last: History, snapshots: CountingSnapshots) -> void:
	# 새 A7의 현재 맵에는 self만 있고 이력 한 칸에만 옛 A7이 남는다.
	var older: String = last.current["checkpoint_refs"]["A7"]
	last.remember_current()
	var saved := source.save_checkpoint("A7", last)
	if not _check(saved.has("hash") and saved["hash"] != older, "A7을 다시 방문해 새 사본을 만든다"):
		return
	var newest := History.new()
	newest.current = last.current.duplicate(true)
	newest.current["checkpoint_refs"]["A7"] = saved["hash"]
	var previous_count := snapshots.checkpoints
	source.reads.clear()
	_check(
		(
			source.save_slot(Slots.AUTO, newest).is_empty()
			and source.reads.size() == 9
			and source.reads.has(older)
			and source.reads.has(saved["hash"])
			and snapshots.checkpoints == previous_count
		),
		"직후 자동 저장은 새 사본과 이력에만 있는 같은 ID의 옛 사본을 모두 확인하고 파싱은 반복하지 않는다"
	)


func _write_bytes(path: String, data: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return _check(file != null and file.store_buffer(data), "중첩 사본의 시험용 바이트를 쓴다")


func _check_missing_history() -> void:
	var loaded := _store.load_slot(1)
	if not _check(loaded.has("history"), "이력 시험용 슬롯 복원"):
		return
	var copy: History = loaded["history"]
	var digest := "0".repeat(64)
	copy.previous[2]["current_checkpoint"] = "A3"
	copy.previous[2]["checkpoint_refs"] = {"A3": digest}
	var before := _hashes()
	var location := "history[2] · 복귀점 A3 (%s) · 복귀점 파일을 열 수 없습니다" % digest
	_check(
		(
			_store.validate_checkpoint_refs(copy).begins_with(location)
			and _store.save_slot(1, copy).begins_with("슬롯 1 · " + location)
			and _hashes() == before
		),
		"이력에만 있는 누락 참조는 승인과 저장에서 같은 인덱스를 알리고 원본을 보존한다"
	)
	var saved: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_directory.path_join("1.json"))
	)
	saved["history"] = copy.previous
	var damaged := JSON.stringify(saved).to_utf8_buffer()
	var path := _directory.path_join("2.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null and file.store_buffer(damaged), "이력에만 누락 참조가 있는 슬롯을 만든다"):
		return
	file.close()
	var result := _store.load_slot(2)
	_check(
		(
			not result.has("history")
			and result.get("error", "").begins_with("슬롯 2 · 복귀점 A3 (%s) · " % digest)
			and FileAccess.get_file_as_bytes(path) == damaged
			and _hashes() == before
		),
		"디스크에서 읽을 때도 참조 누락을 보고하고 두 슬롯을 보존한다"
	)


func _check_wrong_id() -> void:
	# 먼저 확인한 A0 파일을 A1 안에서 A3의 사본으로 가리키게 한다.
	var context := History.checkpoint_context(_history.current)
	var refs: Dictionary = context["checkpoint_refs"]
	var directory := _directory.path_join("checkpoints")
	var original := directory.path_join(refs["A1"] + ".json")
	var wrong: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(original))
	wrong["current"]["checkpoint_refs"] = {"A1": "self", "A3": refs["A0"]}
	var contents := JSON.stringify(wrong)
	refs["A1"] = contents.sha256_text()
	var path := directory.path_join(refs["A1"] + ".json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null and file.store_string(contents), "선언 ID가 다른 중첩 참조를 만든다"):
		return
	file.close()
	var result := Restore.regress(_cursor, {}, {}, _program, _store, context)
	var nested := "복귀점 A1 (%s) · 복귀점 A3 (%s) · " % [refs["A1"], refs["A0"]]
	_check(
		(
			not result.has("history")
			and nested + "복귀점 선언 ID가 참조와 일치하지 않습니다" in result.get("error", "")
			and FileAccess.get_file_as_string(path) == contents
		),
		"같은 해시라도 다른 ID를 검증하고 두 참조의 위치를 알린다: %s" % result.get("error")
	)
	_check(DirAccess.remove_absolute(path) == OK, "시험용 중첩 참조 정리")


func _check_visits() -> void:
	var before := _history.current.duplicate(true)
	var previous := _history.previous.duplicate(true)
	var refs: Dictionary = before["checkpoint_refs"]
	var files := _hashes()
	for restore: Callable in [_store.load_slot.bind(1), _regress]:
		_store.reads.clear()
		var result: Dictionary = restore.call()
		_check(result.has("history"), "겹치는 방문 사본을 복원한다: " + result.get("error", ""))
		_check(
			_store.reads.size() == 8 and refs.values().all(_store.reads.has),
			"한 번의 복원에서 같은 파일을 두 번 읽지 않는다: %d회" % _store.reads.size()
		)
	_check(files == _hashes(), "복원은 편의 슬롯과 복귀점 바이트를 보존한다")
	var path := _directory.path_join("checkpoints/%s.json" % refs["A6"])
	if not _check(DirAccess.remove_absolute(path) == OK, "다음 회귀 전에 방문 사본을 없앤다"):
		return
	var damaged := _hashes()
	var failed := _regress()
	var location := "길:%d 강제회귀 (대상 A0): 복귀점 A6 (%s) · " % [_cursor["index"] + 1, refs["A6"]]
	_check(
		(
			not failed.has("history")
			and failed.get("error", "").begins_with(location + "복귀점 파일을 열 수 없습니다")
			and _history.current == before
			and _history.previous == previous
			and damaged == _hashes()
		),
		"다음 회귀는 누락된 경유지를 위치와 함께 알리고 진행과 파일을 보존한다: %s" % [failed.get("error")]
	)


func _hashes() -> Dictionary:
	var result := {"1": FileAccess.get_sha256(_directory.path_join("1.json"))}
	var directory := _directory.path_join("checkpoints")
	for name in DirAccess.get_files_at(directory):
		result[name] = FileAccess.get_sha256(directory.path_join(name))
	return result


# --measure-slots로 실행할 때만 소요 시간을 기록한다. 시간은 통과 기준에 쓰지 않는다.
func _measure() -> void:
	var files := _hashes()
	print("FILES ", JSON.stringify(files))
	for action: String in ["resume", "regress"]:
		var restore: Callable = _store.load_slot.bind(1) if action == "resume" else _regress
		for run in range(8):
			_store.reads.clear()
			var start := Time.get_ticks_usec()
			var result: Dictionary = restore.call()
			var elapsed := Time.get_ticks_usec() - start
			if not _check(result.has("history"), result.get("error", "")):
				return
			var history: History = result["history"]
			_check(history.previous.size() == 128, "이력 128개를 복원한다")
			_check(history.current["backlog"].size() == 128, "백로그 128개를 복원한다")
			_check(
				history.current["current_checkpoint"] == ("A7" if action == "resume" else "A0"),
				"지정한 구간에 도착한다"
			)
			if run > 0:
				print("SAMPLE ", JSON.stringify([action, _store.reads.size(), elapsed]))
	_check(files == _hashes(), "측정 전후 파일 바이트가 같다")


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
