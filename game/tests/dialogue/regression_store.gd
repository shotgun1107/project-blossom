extends SceneTree

const History = preload("res://dialogue/history.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const STAGE := {
	"background": "",
	"music": "",
	"expressions": {},
	"order": [],
	"music_volume": 100,
	"filters": [{"층": "조명", "색": "#123456", "농도": 25}, {"층": "창문", "색": "#abcdef", "농도": 75}],
}
const PROGRAM := {
	"entry": "현재",
	"characters": {},
	"variables": {},
	"assets": {},
	"scenes":
	{
		"현재":
		[
			{"op": "대사", "인물": null, "글": "현재_첫줄"},
			{"op": "대사", "인물": null, "글": "현재_둘째줄"},
			{"op": "엔딩", "값": "끝"},
		],
		"시작":
		[
			{"op": "복귀점", "값": "A"},
			{"op": "대사", "인물": null, "글": "첫번째"},
			{"op": "복귀점", "값": "B"},
			{"op": "대사", "인물": null, "글": "두번째"},
			{"op": "엔딩", "값": "끝"},
		]
	},
}


class FailingStore:
	extends SlotStore

	func _replace(_temp: String, _path: String) -> bool:
		return false


var _directory := "user://regression-store-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _hash := JSON.stringify(PROGRAM).sha256_text()
var _utf8_bom := PackedByteArray([0xef, 0xbb, 0xbf])
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var store := SlotStore.new(_directory, PROGRAM, _hash)
	var history := History.new()
	_arrive(history, 1, "첫번째")
	history.remember_current()
	_arrive(history, 3, "두번째")
	_migrate_legacy(store, history)
	_migrate_run_state(history)
	_checkpoint_round_trip(store)
	_snapshot_limits(store)
	await process_frame
	for directory: String in [_directory.path_join("checkpoints"), _directory]:
		for file in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(file))
		if DirAccess.dir_exists_absolute(directory):
			DirAccess.remove_absolute(directory)
	if _failures == 0:
		print("회귀 슬롯 저장 검사 통과")
	quit(0 if _failures == 0 else 1)


func _migrate_run_state(history: History) -> void:
	var program := PROGRAM.duplicate(true)
	program["variables"] = {
		"부상": {"타입": "논리", "기본값": false},
		"횟수": {"타입": "정수", "최소": 0, "최대": 3, "기본값": 1, "범위": "회차"},
		"경로": {"타입": "문자열열거", "허용값": ["처음", "복귀"], "기본값": "처음", "범위": "회차"},
	}
	var script_hash := JSON.stringify(program).sha256_text()
	var store := SlotStore.new(_directory, program, script_hash)
	var path := _directory.path_join("2.json")
	var data := {
		"save_version": 2,
		"kind": "resume",
		"script_hash": script_hash,
		"current": history.current.duplicate(true),
		"history": history.previous.duplicate(true),
	}
	for point: Dictionary in [data["current"], data["history"][0]]:
		point.erase("board")
		point["state"] = {"부상": true}
	var contents := JSON.stringify(data)
	if not _write(path, contents):
		return
	var loaded := store.load_slot(2)
	if not _check(loaded.has("history"), "회차 상태가 없는 기존 슬롯 읽기: " + loaded.get("error", "")):
		return
	for point: Dictionary in [loaded["history"].current, loaded["history"].previous[0]]:
		_check(point["state"] == {"부상": true, "횟수": 1, "경로": "처음"}, "현재와 이력의 회차 기본값을 복원한다")
	_check(FileAccess.get_file_as_string(path) == contents, "기존 슬롯을 읽을 때 파일을 바꾸지 않는다")
	for state: Dictionary in [{}, {"부상": true, "횟수": 4}, {"부상": true, "경로": "미등록"}]:
		data["current"]["state"] = state
		if _write(path, JSON.stringify(data)):
			_check(store.load_slot(2).has("error"), "일반 상태 누락과 잘못된 회차 값은 거절한다")


func _migrate_legacy(store: SlotStore, history: History) -> void:
	var legacy := {
		"save_version": 1,
		"script_hash": _hash,
		"current": history.current.duplicate(true),
		"history": history.previous.duplicate(true)
	}
	for point: Dictionary in [legacy["current"], legacy["history"][0]]:
		point.erase("current_checkpoint")
		point.erase("checkpoint_refs")
		point["stage"].erase("filters")
	var contents := JSON.stringify(legacy)
	var paths := {1: "1.json", SlotStore.QUICK: "quick.json", SlotStore.AUTO: "auto.json"}
	for slot: int in paths:
		var path := _directory.path_join(paths[slot])
		for prefix: PackedByteArray in [PackedByteArray(), _utf8_bom]:
			_migrate_slot(store, slot, path, prefix + contents.to_utf8_buffer())
	var legacy_digest := contents.sha256_text()
	if _write(_checkpoint_path(legacy_digest), contents):
		_check(
			"버전" in store.load_checkpoint("B", legacy_digest).get("error", ""),
			"복귀점 경로는 v1을 이전하지 않는다"
		)
		DirAccess.remove_absolute(_checkpoint_path(legacy_digest))


func _migrate_slot(store: SlotStore, slot: int, path: String, bytes: PackedByteArray) -> void:
	if not _write_bytes(path, bytes):
		return
	var loaded := store.load_slot(slot)
	if not _check(loaded.has("history"), "v1 %s 읽기: %s" % [path, loaded.get("error", "")]):
		return
	var migrated: History = loaded["history"]
	var summary := SlotStore.summarize_slot(path.get_base_dir(), slot)
	_check(
		(
			summary.get("scene") == migrated.current["cursor"]["scene"]
			and summary.get("modified") == FileAccess.get_modified_time(path)
		),
		"v1 슬롯의 장면과 파일 시각도 표시용으로 읽는다"
	)
	for point: Dictionary in [migrated.current, migrated.previous[0]]:
		_check(
			(
				point.has("current_checkpoint")
				and point["current_checkpoint"] == null
				and point["checkpoint_refs"] == {}
			),
			"v1 대기점의 두 필드를 빈 값으로 초기화한다"
		)
		_check(point["stage"].get("filters") == [], "v1 현재와 이력의 누락된 필터 목록은 비운다")
	_check(FileAccess.get_file_as_bytes(path) == bytes, "v1 로드는 서명까지 원본을 보존한다")
	_check(store.save_slot(slot, migrated).is_empty(), "이전한 슬롯을 다시 저장한다")
	var saved := FileAccess.get_file_as_bytes(path)
	var rewritten: Dictionary = JSON.parse_string(saved.get_string_from_utf8())
	_check(
		(
			saved.slice(0, 3) != _utf8_bom
			and rewritten["save_version"] == 2
			and rewritten["kind"] == "resume"
		),
		"다음 저장부터는 서명 없이 v2를 쓴다"
	)


func _snapshot_limits(store: SlotStore) -> void:
	var history := History.new()
	_arrive(history, 1, "첫번째")
	for index in range(128):
		history.remember_current()
		_arrive(history, 3, "두번째")
	var path := _directory.path_join("auto.json")
	if not _check(store.save_slot(SlotStore.AUTO, history).is_empty(), "이력·백로그 128개까지 저장한다"):
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	var loaded := store.load_slot(SlotStore.AUTO)
	if not _check(
		(
			loaded.has("history")
			and loaded["history"].previous.size() == 128
			and loaded["history"].current["backlog"].size() == 128
		),
		"한도에 닿은 이력과 백로그를 잘리지 않게 복원한다"
	):
		return
	for location: String in ["history", "current", "history[127]"]:
		var items: Array = history.previous
		if location == "current":
			items = history.current["backlog"]
		elif location == "history[127]":
			items = history.previous.back()["backlog"]
		items.append(items.back())
		var error := store.save_slot(SlotStore.AUTO, history)
		_check(
			(
				location in error
				and "길이" in error
				and FileAccess.get_file_as_bytes(path) == bytes
				and items.size() == 129
			),
			"%s 129개는 자동 슬롯과 입력 사본을 바꾸지 않고 거절한다" % location
		)
		_check(location in store.save_checkpoint("B", history).get("error", ""), "복귀점도 같은 한도를 지킨다")
		items.pop_back()


func _checkpoint_round_trip(store: SlotStore) -> void:
	var history := History.new()
	_arrive(history, 1, "첫번째")
	var a := store.save_checkpoint("A", history)
	if not _check(a.has("hash"), "A 저장: " + a.get("error", "")):
		return
	var hash_a: String = a["hash"]
	var file_a := _checkpoint_path(hash_a)
	var bytes_a := FileAccess.get_file_as_string(file_a)
	var raw_a: Dictionary = JSON.parse_string(bytes_a)
	_check(
		(
			FileAccess.get_sha256(file_a) == hash_a
			and raw_a["current"]["checkpoint_refs"] == {"A": "self"}
		),
		"파일 바이트로 주소를 만들고 자신의 참조만 self로 쓴다"
	)
	_check(
		history.current["checkpoint_refs"] == {} and store.save_checkpoint("A", history) == a,
		"저장은 호출자의 맵을 변경하지 않으며 같은 사본은 재사용한다"
	)
	history.current["current_checkpoint"] = "A"
	history.current["checkpoint_refs"] = {"A": hash_a}
	history.remember_current()
	_arrive(history, 3, "두번째")
	var b := store.save_checkpoint("B", history)
	if not _check(b.has("hash"), "B 저장: " + b.get("error", "")):
		return
	var hash_b: String = b["hash"]
	history.current["current_checkpoint"] = "B"
	history.current["checkpoint_refs"]["B"] = hash_b
	var restarted := SlotStore.new(_directory, PROGRAM, _hash)
	var checkpoint := restarted.load_checkpoint("B", hash_b)
	_check(
		(
			checkpoint.has("history")
			and checkpoint["history"].current == history.current
			and checkpoint["history"].previous == history.previous
		),
		"복귀점에서 self를 해시로 풀고 현재·이력의 서로 다른 맵을 복원한다"
	)
	if not _check(store.save_slot(1, history).is_empty(), "A·B를 방문한 편의 슬롯을 저장한다"):
		return
	var resume := restarted.load_slot(1)
	if _check(
		resume.has("history") and resume["history"].current == history.current,
		"편의 슬롯에서도 ID별 참조가 왕복한다"
	):
		var restored: History = resume["history"]
		_check(
			(
				restored.rewind()
				and restored.current["current_checkpoint"] == "A"
				and restored.current["checkpoint_refs"] == {"A": hash_a}
			),
			"되감기는 뒤에 방문한 B를 합치지 않는다"
		)
	_check("선언 ID" in store.load_checkpoint("B", hash_a).get("error", ""), "다른 선언의 사본은 읽지 않는다")
	_check("커서" in store.save_checkpoint("A", history).get("error", ""), "다른 선언의 커서에는 저장하지 않는다")
	_rejected_saves(store, history, hash_b)
	_rejected_checkpoint_metadata(store, raw_a)
	_mixed_versions_and_kinds(store, raw_a)
	_checkpoint_byte_boundaries(store, raw_a)
	if _write(file_a, bytes_a + " "):
		_check(
			"해시" in restarted.load_checkpoint("B", hash_b).get("error", ""),
			"B가 참조하는 A의 바이트 손상을 검사한다"
		)
		_check(FileAccess.get_file_as_string(file_a) == bytes_a + " ", "손상된 복귀점 원본은 그대로 둔다")
	DirAccess.remove_absolute(file_a)
	_check("열 수 없습니다" in restarted.load_slot(1).get("error", ""), "필요한 복귀점 파일을 디스크에서 찾지 못하면 실패한다")


func _rejected_saves(store: SlotStore, history: History, hash_b: String) -> void:
	var path := _directory.path_join("1.json")
	var original := FileAccess.get_file_as_string(path)
	for pair: Array in [["kind", "anchor", "종류"], ["save_version", 9, "버전"]]:
		var damaged: Dictionary = JSON.parse_string(original)
		damaged[pair[0]] = pair[1]
		var contents := JSON.stringify(damaged)
		if _write(path, contents):
			_check(
				(
					pair[2] in store.load_slot(1).get("error", "")
					and FileAccess.get_file_as_string(path) == contents
				),
				"잘못된 종류·버전은 원본을 변경하지 않는다"
			)
	if not _write(path, original):
		return
	history.current["current_checkpoint"] = "C"
	_check("현재 복귀점" in store.save_slot(1, history), "맵에 없는 현재 ID로 저장할 수 없다")
	history.current["current_checkpoint"] = "B"
	var refs: Dictionary = history.previous[0]["checkpoint_refs"]
	var hash_a: String = refs["A"]
	refs["A"] = "self"
	_check("history[0]" in store.save_slot(1, history), "이력이나 편의 슬롯에는 self를 저장할 수 없다")
	refs["A"] = hash_a
	history.previous.clear()
	var failing := FailingStore.new(_directory, PROGRAM, _hash)
	var checkpoint_path := _checkpoint_path(hash_b)
	var checkpoint := FileAccess.get_file_as_string(checkpoint_path)
	_check(
		"교체" in failing.save_slot(1, history) and FileAccess.get_file_as_string(path) == original,
		"교체 실패 시 이전 편의 슬롯을 보존한다"
	)
	_check(
		(
			"교체" in failing.save_checkpoint("B", history).get("error", "")
			and FileAccess.get_file_as_string(checkpoint_path) == checkpoint
			and DirAccess.get_files_at(checkpoint_path.get_base_dir()).size() == 2
		),
		"복귀점 교체 실패 시 새 참조·임시 파일 없이 기존 사본만 남긴다"
	)


func _rejected_checkpoint_metadata(store: SlotStore, raw_a: Dictionary) -> void:
	for value: Variant in [false, 2.5, [], {}]:
		for row: Array in [["kind", "종류"], ["script_hash", "해시"], ["checkpoint_id", "선언 ID"]]:
			var damaged := raw_a.duplicate(true)
			damaged[row[0]] = value
			var digest := _bad_checkpoint(store, JSON.stringify(damaged).to_utf8_buffer(), row[1])
			if not digest.is_empty():
				DirAccess.remove_absolute(_checkpoint_path(digest))

		var damaged := raw_a.duplicate(true)
		damaged["current"]["checkpoint_refs"]["A"] = value
		var digest := _bad_checkpoint(store, JSON.stringify(damaged).to_utf8_buffer(), "자기 참조")
		if not digest.is_empty():
			_reject_resume_reference(store, digest, "자기 참조")
			DirAccess.remove_absolute(_checkpoint_path(digest))


func _mixed_versions_and_kinds(store: SlotStore, raw_a: Dictionary) -> void:
	# 해시·선언 ID·커서는 맞아도 편의 슬롯이나 예약 앵커는 강제회귀 대상이 아니다.
	for kind: String in ["resume", "anchor"]:
		var wrong := raw_a.duplicate(true)
		wrong["kind"] = kind
		var digest := _bad_checkpoint(store, JSON.stringify(wrong).to_utf8_buffer(), "종류")
		if not digest.is_empty():
			_reject_resume_reference(store, digest, "종류")
			DirAccess.remove_absolute(_checkpoint_path(digest))

	var path := _directory.path_join("2.json")
	var resume: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_directory.path_join("1.json"))
	)
	var legacy := resume.duplicate(true)
	legacy["save_version"] = 1
	legacy.erase("kind")
	var bytes := JSON.stringify(legacy).to_utf8_buffer()
	if not _write_bytes(path, bytes):
		return
	var loaded := store.load_slot(2)
	if not _check(loaded.has("history"), "v1 편의 슬롯을 이전한다"):
		return
	var history: History = loaded["history"]
	for point: Dictionary in [history.current, history.previous[0]]:
		_check(
			point["current_checkpoint"] == null and point["checkpoint_refs"] == {},
			"v1에 유효한 v2 참조가 섞여 있어도 회귀 권한을 이전하지 않는다"
		)
	_check(FileAccess.get_file_as_bytes(path) == bytes, "v1의 참조를 비울 때 원본은 그대로 둔다")

	var cases := [[raw_a, "종류"]]
	var fractional := legacy.duplicate(true)
	fractional["save_version"] = 1.5
	cases.append([fractional, "버전"])
	for kind: String in ["resume", "checkpoint", "anchor"]:
		var mixed := legacy.duplicate(true)
		mixed["kind"] = kind
		cases.append([mixed, "종류"])
	for key: String in ["current_checkpoint", "checkpoint_refs"]:
		var missing := resume.duplicate(true)
		missing["history"][0].erase(key)
		cases.append([missing, "history[0]"])
	resume.erase("kind")
	cases.append([resume, "종류"])
	for row: Array in cases:
		bytes = JSON.stringify(row[0]).to_utf8_buffer()
		if _write_bytes(path, bytes):
			var result := store.load_slot(2)
			_check(
				(
					row[1] in result.get("error", "")
					and not result.has("history")
					and FileAccess.get_file_as_bytes(path) == bytes
				),
				(
					"혼합 슬롯을 원본 변경 없이 거절한다 (버전 %s, 종류 %s, 기대 %s): %s"
					% [row[0]["save_version"], row[0].get("kind"), row[1], result.get("error", "")]
				)
			)


func _checkpoint_byte_boundaries(store: SlotStore, raw_a: Dictionary) -> void:
	var text := _with_replacement_character(raw_a.duplicate(true))
	for prefix: PackedByteArray in [PackedByteArray(), _utf8_bom]:
		var valid_digest := _write_checkpoint(prefix + (text + " \t\r\n").to_utf8_buffer())
		var good := store.load_checkpoint("A", valid_digest)
		_check(
			(
				good.has("history")
				and good["history"].current["checkpoint_refs"]["A"] == valid_digest
				and good["history"].current["event"]["substitutions"]["표시"] == "�"
			),
			"서명을 포함해 바이트 해시를 검사하고 UTF-8 대체 문자와 끝 공백을 정상 처리한다"
		)
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.autosave_enabled = false
	view.slots_path = _directory
	view.read_path = _directory.path_join("read.json")
	view.settings_path = _directory.path_join("settings.json")
	view.clues_path = _directory.path_join("clues.json")
	root.add_child(view)
	view.playback_settings.instant_text = true
	view.play(PROGRAM, _hash)
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	_check(view._history.previous.size() == 1, "다른 줄과 이력이 있는 상태에서 F9를 시험한다")

	var resume: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_directory.path_join("1.json"))
	)
	var resume_text := _with_replacement_character(resume)
	var nul_tail := PackedByteArray([0, 120])
	var rows := [
		[text.to_utf8_buffer() + nul_tail, resume_text.to_utf8_buffer() + nul_tail, "NUL"],
		[_invalid_utf8(text), _invalid_utf8(resume_text), "UTF-8"],
		[(text + "x").to_utf8_buffer(), (resume_text + "x").to_utf8_buffer(), "JSON"],
	]
	for prefix: PackedByteArray in [PackedByteArray(), _utf8_bom]:
		for row: Array in rows:
			var digest := _bad_checkpoint(store, prefix + row[0], row[2])
			if not digest.is_empty():
				_reject_resume_reference(store, digest, row[2], view)
				DirAccess.remove_absolute(_checkpoint_path(digest))
			_bad_quick_load(view, prefix + row[1], row[2])
	_bad_quick_load(view, _utf8_bom + _utf8_bom + resume_text.to_utf8_buffer(), "UTF-8")
	view.queue_free()


func _with_replacement_character(data: Dictionary) -> String:
	var point: Dictionary = data["current"]
	point["event"]["substitutions"] = {"표시": "�"}
	point["backlog"].back()["substitutions"] = {"표시": "�"}
	return JSON.stringify(data)


func _invalid_utf8(text: String) -> PackedByteArray:
	var index := text.find("�")
	return (
		text.left(index).to_utf8_buffer()
		+ PackedByteArray([255])
		+ text.substr(index + 1).to_utf8_buffer()
	)


func _write_checkpoint(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	if not _check(
		hash.start(HashingContext.HASH_SHA256) == OK and hash.update(bytes) == OK,
		"시험용 사본의 바이트 해시를 계산한다"
	):
		return ""
	var digest := hash.finish().hex_encode()
	return digest if _write_bytes(_checkpoint_path(digest), bytes) else ""


func _bad_checkpoint(store: SlotStore, contents: PackedByteArray, reason: String) -> String:
	var digest := _write_checkpoint(contents)
	if digest.is_empty():
		return ""
	var result := store.load_checkpoint("A", digest)
	_check(
		(
			reason in result.get("error", "")
			and not result.has("history")
			and FileAccess.get_file_as_bytes(_checkpoint_path(digest)) == contents
		),
		"파일 바이트 해시가 맞아도 손상된 복귀점을 거절하고 원본을 보존한다 (%s)" % reason
	)
	return digest


func _reject_resume_reference(
	store: SlotStore, digest: String, reason: String, view: View = null
) -> void:
	var path := _directory.path_join("1.json")
	var original := FileAccess.get_file_as_string(path)
	var loaded := store.load_slot(1)
	if not _check(loaded.has("history"), "손상 참조 시험 전에 정상 편의 슬롯을 읽는다"):
		return
	var history: History = loaded["history"]
	history.current["checkpoint_refs"]["A"] = digest
	var directory := _checkpoint_path(digest).get_base_dir()
	var files := DirAccess.get_files_at(directory)
	_check(
		(
			reason in store.save_checkpoint("B", history).get("error", "")
			and DirAccess.get_files_at(directory) == files
		),
		"손상된 복귀점에 의존하는 새 복귀점을 발행하지 않는다"
	)
	_check(
		reason in store.save_slot(1, history) and FileAccess.get_file_as_string(path) == original,
		"손상된 복귀점 참조로 편의 슬롯을 덮어쓰지 않는다"
	)
	var damaged: Dictionary = JSON.parse_string(original)
	damaged["current"]["checkpoint_refs"]["A"] = digest
	var contents := JSON.stringify(damaged)
	if view != null:
		_bad_quick_load(view, contents.to_utf8_buffer(), reason)
		return
	var bad_path := _directory.path_join("2.json")
	if _write(bad_path, contents):
		var result := store.load_slot(2)
		_check(
			(
				reason in result.get("error", "")
				and not result.has("history")
				and FileAccess.get_file_as_string(bad_path) == contents
			),
			"손상된 복귀점에 의존하는 편의 슬롯을 거절하고 원본을 보존한다"
		)


func _bad_quick_load(view: View, contents: PackedByteArray, reason: String) -> void:
	var path := _directory.path_join("quick.json")
	if not _write_bytes(path, contents):
		return
	var history := view._history
	var current := history.current.duplicate(true)
	var previous := history.previous.duplicate(true)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F9
	key.pressed = true
	root.push_input(key)
	var message: String = view.get_node("SaveMessage").text
	_check(
		(
			"빠른" in message
			and reason in message
			and view._history == history
			and history.current == current
			and history.previous == previous
			and FileAccess.get_file_as_bytes(path) == contents
		),
		"손상된 빠른 슬롯이나 참조를 F9로 읽어도 진행과 파일은 그대로다 (%s)" % reason
	)


func _arrive(history: History, index: int, key: String) -> void:
	history.arrive(
		{"scene": "시작", "index": index},
		{"scene": "시작", "index": index + 1},
		{},
		STAGE,
		{"op": "대사", "인물": null, "글": key, "name_key": ""}
	)


func _checkpoint_path(digest: String) -> String:
	return _directory.path_join("checkpoints/%s.json" % digest)


func _write(path: String, contents: String) -> bool:
	return _write_bytes(path, contents.to_utf8_buffer())


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	return _check(file != null and file.store_buffer(bytes), "시험 파일을 쓴다: " + path)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
