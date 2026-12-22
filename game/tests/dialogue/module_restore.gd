extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const SlotStore = preload("res://dialogue/slots.gd")
const History = preload("res://dialogue/history.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const Duel = preload("res://tests/dialogue/fixtures/module_restore/duel.gd")
const DUEL_SCENE := "res://tests/dialogue/fixtures/module_restore/duel.tscn"
const SLOT_UI := "Slots/Margin/Layout/"
const INITIAL := {"호감": 0, "승패": "미정"}

var _directory := "user://module-restore-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "시험 경로를 만든다")
	for across_scene: bool in [false, true]:
		var title := TitleScene.instantiate() as Title
		title.data_directory = _directory
		title.program_path = _directory.path_join("program.json")
		if _write(title.program_path, _program(across_scene)):
			root.add_child(title)
			if across_scene:
				await _scene_autosave(title)
			else:
				title.get_node("Menu/Buttons/NewGame").pressed.emit()
				await _exercise(title)
		title.free()
	await _call_replacement()
	for name in [
		"saves/1.json",
		"saves/2.json",
		"saves/3.json",
		"saves/quick.json",
		"saves/auto.json",
		"saves",
		"read.json",
		"program.json",
		""
	]:
		var path := _directory.path_join(name)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			_check(DirAccess.remove_absolute(path) == OK, "시험 파일을 정리한다: " + name)
	if _failures == 0:
		print("플레이 모듈 저장·복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _exercise(title: Title) -> void:
	var view := title.get_node_or_null("DialogueView") as View
	if not _check(view != null, "타이틀에서 새 게임을 시작한다"):
		return
	view.playback_settings.instant_text = true
	view.get_node("Dialogue").sync_playback_controls()
	var anchor := view._history.current.duplicate(true)
	# 슬롯은 JSON의 정수 상태를 int로 정규화한다.
	anchor["state"] = INITIAL
	_advance(view)
	var duel := _duel(view)
	if not _check(duel != null and duel.starts == 1, "새 진입에서만 start를 호출한다"):
		return
	var save: Button = view.get_node("Slots/Margin/Layout/Slot1/Save")
	_check(save.disabled and not duel.can_save(), "저장할 수 없는 진입 사본도 보관한다")
	duel.set_phase("between", 4)
	_check(not save.disabled, "현재 호출의 신호로 수동 저장 버튼을 연다")
	duel.request_lines.emit("안내")
	_check(save.disabled, "저장을 허용한 턴이라도 조각 중 저장 버튼을 막는다")
	view._save_slot(1)
	_check(not FileAccess.file_exists(_slot("1")), "조각 중에는 슬롯을 생성하지 않는다")
	await process_frame
	await process_frame
	_advance(view)
	for frame in range(4):
		await physics_frame
		await process_frame
	if not _check(duel.resumed_lines == 1 and not save.disabled, "조각 뒤 저장 상태를 되살린다"):
		return
	duel.progress["rng"] = 4321
	_key(KEY_F5)
	_check(
		(
			"빠른 저장을 할 수 없습니다" in view.get_node("SaveMessage").text
			and not FileAccess.file_exists(_slot("quick"))
		),
		"턴 사이에도 F5는 빠른 슬롯을 만들지 않는다"
	)
	save.pressed.emit()
	_prepare_quick_load()
	_check(view._save_auto_slot(), "같은 턴에서 자동 저장도 허용한다")
	_check_integer_round_trip(view, duel)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(_slot("1")))
	if not _check(saved is Dictionary and saved["current"].has("module"), "모듈 대기점이 슬롯에 있다"):
		return
	var point: Dictionary = saved["current"]
	var module: Dictionary = point["module"]
	_check(
		(
			module["entry"]["turn"] == 1
			and module["entry"]["phase"] == "entry"
			and module["current"]["turn"] == 4
			and module["current"]["phase"] == "between"
			and module["entry_backlog"] == anchor["backlog"]
			and point["backlog"].back()["text_key"] == "조각"
		),
		"진입 사본·백로그와 현재 사본·백로그를 나누어 고정한다"
	)
	_invalid_module_ids(view, saved)
	_check_module_format(view._slot_store, 1)
	save.pressed.emit()
	_confirm_yes(view)
	_prepare_quick_load()
	_blocked_saves(view, duel)
	_invalid_loads(view, saved)
	var legacy_bytes := _write_legacy_quick(saved)

	view.playback_settings.auto_advance = true
	view.get_node("Dialogue/PlaybackControls/Skip").set_pressed_no_signal(true)
	_key(KEY_F9)
	_check(view._confirm.visible and _duel(view) == duel, "빠른 슬롯은 확인 전에 호출을 교체하지 않는다")
	_key(KEY_ENTER, view._confirm)
	_check(_duel(view) == duel and duel.cancellations == 0, "빠른 불러오기 취소는 호출을 유지한다")
	_key(KEY_F9)
	_confirm_yes(view)
	var resumed := _duel(view)
	if not _check(
		resumed != null and resumed != duel,
		"F9로 검증된 새 모듈을 장착한다: " + view.get_node("SaveMessage").text
	):
		return
	_check(
		(
			duel.cancellations == 1
			and resumed.starts == 0
			and resumed.restores == 1
			and resumed.progress == {"turn": 4, "phase": "between", "rng": 4321}
			and not save.disabled
			and view._module_call.backlog == point["backlog"]
			and resumed.resumed_lines == 0
			and not view.get_node("Dialogue/Line").visible
			and not view.playback_settings.auto_advance
			and not view.get_node("Dialogue/PlaybackControls/Skip").button_pressed
		),
		"턴 사이와 백로그를 복원하고 진입·조각·스킵·자동 진행을 재실행하지 않는다"
	)
	_check(
		(
			not legacy_bytes.is_empty()
			and FileAccess.get_file_as_bytes(_slot("quick")) == legacy_bytes
			and view._module_call.entry["current_checkpoint"] == null
			and view._module_call.entry["checkpoint_refs"] == {}
			and view._history.current["current_checkpoint"] == null
			and view._history.current["checkpoint_refs"] == {}
		),
		"UTF-8 서명이 있는 v1 모듈 빠른 슬롯을 원본 변경 없이 빈 참조와 함께 복원한다"
	)
	resumed.set_phase("timing", 5)
	duel.save_allowed_changed.emit(true)
	_check(save.disabled, "취소한 호출의 늦은 저장 허가를 무시한다")
	_check(view.rewind() and view._history.current == anchor, "모듈 안에서 직전 대본 대기점까지 되감는다")
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node("Slots/Margin/Layout/Slot1/Load").pressed.emit()
	_check(view._confirm.visible and _duel(view) == null, "번호 슬롯도 확인 전에 모듈을 붙이지 않는다")
	_confirm_yes(view)
	resumed = _duel(view)
	if not _check(resumed != null and resumed.progress["turn"] == 4, "수동 슬롯도 같은 턴을 복원한다"):
		return
	await _finish_and_rewind(view, resumed)
	await _title_round_trip(title)
	await _confirmation_boundaries(title)


func _write_legacy_quick(saved: Dictionary) -> PackedByteArray:
	var legacy := saved.duplicate(true)
	legacy["save_version"] = 1
	legacy.erase("kind")
	var points: Array = [legacy["current"]] + legacy["history"]
	for point: Dictionary in points:
		point.erase("current_checkpoint")
		point.erase("checkpoint_refs")
	return (
		FileAccess.get_file_as_bytes(_slot("quick"))
		if _write(_slot("quick"), legacy, PackedByteArray([0xef, 0xbb, 0xbf]))
		else PackedByteArray()
	)


# F5가 금지된 모듈에서 기존 빠른 슬롯의 복원을 시험한다.
func _prepare_quick_load() -> void:
	_check(DirAccess.copy_absolute(_slot("1"), _slot("quick")) == OK, "F9용 모듈 사본을 준비한다")


func _check_integer_round_trip(view: View, duel: Duel) -> void:
	var before := _slot_bytes()
	duel.progress["rng"] = 9007199254740993
	view._save_slot(1, true)
	_confirm_yes(view)
	_check(
		"원래 값" in view.get_node(SLOT_UI + "Message").text and before == _slot_bytes(),
		"왕복할 수 없는 64비트 정수는 성공으로 표시하지 않고 기존 슬롯을 보존한다"
	)
	duel.progress["rng"] = 4321
	view._save_slot(1, true)
	_confirm_yes(view)


func _blocked_saves(view: View, duel: Duel) -> void:
	var before := _slot_bytes()
	_check(
		not before[0].is_empty() and before[0] == before[1] and before[0] == before[2],
		"번호·빠른·자동 슬롯의 초기 사본이 같다"
	)
	view._show_save_message("")
	_key(KEY_F5)
	_check(
		(
			duel.can_save()
			and not view._confirm.visible
			and "빠른 저장을 할 수 없습니다" in view.get_node("SaveMessage").text
			and before == _slot_bytes()
		),
		"턴 사이 F5는 덮어쓰기를 묻지 않고 거절하며 세 슬롯을 보존한다"
	)
	# 신호가 아직 도착하지 않았어도 요청 시에는 실제 상태를 판단한다.
	duel.progress["phase"] = "timing"
	view._save_slot(1)
	var message: Label = view.get_node("Slots/Margin/Layout/Message")
	_check("저장 가능한 단계" in message.text, "수동 저장이 타이밍 입력 중인 원인을 알린다")
	view._show_save_message("")
	_key(KEY_F5)
	_check("빠른 저장을 할 수 없습니다" in view.get_node("SaveMessage").text, "F5도 타이밍 저장을 거절한다")
	view._return_to_title()
	_check(not view._leaving and before == _slot_bytes(), "자동 저장 거절과 세 슬롯의 바이트 보존")


func _invalid_loads(view: View, saved: Dictionary) -> void:
	var before := view._history.current.duplicate(true)
	var past := view._history.previous.duplicate(true)
	var call := view._module_call
	var duel := _duel(view)
	for key in [
		"id", "version", "entry", "current", "phase", "cursor", "hash", "no_scene", "volume"
	]:
		var damaged := saved.duplicate(true)
		var point: Dictionary = damaged["current"]
		var module: Dictionary = point["module"]
		var reason: String
		match key:
			"id":
				module["id"] = "다른모듈"
				reason = "모듈 ID"
			"version":
				module["version"] = 2
				reason = "저장판"
			"entry":
				module["entry"]["turn"] = "하나"
				reason = "진입 사본"
			"current":
				module["current"] = []
				reason = "현재 사본"
			"phase":
				module["current"]["phase"] = "timing"
				reason = "저장 가능한 단계"
			"cursor":
				point["cursor"]["index"] = 9
				reason = "커서"
			"hash":
				damaged["script_hash"] = "다른 해시"
				reason = "해시"
			"no_scene":
				module["current"]["discard"] = true
				reason = "복원 씬을 준비"
			"volume":
				point["stage"]["music_volume"] = 101
				reason = "music_volume"
		if not _write(_slot("2"), damaged):
			return
		var bytes := FileAccess.get_file_as_bytes(_slot("2"))
		view._load_slot(2, true)
		var message: Label = view.get_node("Slots/Margin/Layout/Message")
		_check(
			(
				"슬롯 2" in message.text
				and not view._confirm.visible
				and reason in message.text
				and view._history.current == before
				and view._history.previous == past
				and view._module_call == call
				and duel.cancellations == 0
				and bytes == FileAccess.get_file_as_bytes(_slot("2"))
			),
			"로드 실패는 원인을 알리고 진행·호출·슬롯을 보존한다: %s · %s" % [key, message.text]
		)


func _check_module_format(store: SlotStore, slot: int, index := -1) -> void:
	var location := "current" if index == -1 else "history[%d]" % index
	var cases := [
		["version", 1.5, "저장판"],
		["version", 2, "저장판"],
		["scene_autosave_pending", 1, "자동 저장"],
	]
	if index == -1:
		cases.append(["entry_backlog", null, "백로그"])
	else:
		cases.append(["current", {"turn": 4, "phase": "between"}, "진입 사본"])
		cases.append(["entry_backlog", [], "진입 사본"])
	for row: Array in cases:
		var result := store.load_slot(slot)
		if not _check(result.has("history"), "정상 모듈 슬롯을 읽는다: " + result.get("error", "")):
			return
		var history: History = result["history"]
		if not _check(store.save_slot(2, history).is_empty(), "덮어쓸 모듈 슬롯을 준비한다"):
			return
		var before := FileAccess.get_file_as_bytes(_slot("2"))
		var point: Dictionary = history.current if index == -1 else history.previous[index]
		point["module"][row[0]] = row[1]
		var error := store.save_slot(2, history)
		_check(
			(
				location in error
				and row[2] in error
				and FileAccess.get_file_as_bytes(_slot("2")) == before
			),
			"%s의 잘못된 모듈 %s 값으로 기존 슬롯을 덮어쓰지 않는다" % [location, row[0]]
		)
		var damaged: Dictionary = JSON.parse_string(before.get_string_from_utf8())
		damaged["current"] = history.current
		damaged["history"] = history.previous
		if not _write(_slot("2"), damaged):
			return
		var bytes := FileAccess.get_file_as_bytes(_slot("2"))
		var rejected := store.load_slot(2)
		var reason: String = rejected.get("error", "")
		_check(
			(
				location in reason
				and row[2] in reason
				and not rejected.has("history")
				and FileAccess.get_file_as_bytes(_slot("2")) == bytes
			),
			"같은 손상이 디스크에 있어도 위치와 원인을 알리고 원본을 보존한다: " + reason
		)


func _invalid_module_ids(view: View, saved: Dictionary, index := -1) -> void:
	var is_current := index == -1
	var path := _slot("quick" if is_current else "2")
	var location := "빠른 · current" if is_current else "슬롯 2 · history[%d]" % index
	var history := view._history
	var before := history.current.duplicate(true)
	var past := history.previous.duplicate(true)
	var call := view._module_call
	var duel := _duel(view)
	for id: Variant in [3, true, {}, [], null, "다른모듈"]:
		var damaged := saved.duplicate(true)
		var point: Dictionary = damaged["current"] if is_current else damaged["history"][index]
		point["module"]["id"] = id
		if not _write(path, damaged):
			return
		var bytes := FileAccess.get_file_as_bytes(path)
		var message: String
		if is_current:
			_key(KEY_F9)
			message = view.get_node("SaveMessage").text
		else:
			view._load_slot(2, true)
			message = view.get_node("Slots/Margin/Layout/Message").text
		if not _check(
			(
				location in message
				and not view._confirm.visible
				and "모듈 ID" in message
				and view._history == history
				and history.current == before
				and history.previous == past
				and view._module_call == call
				and duel.cancellations == 0
				and bytes == FileAccess.get_file_as_bytes(path)
			),
			"손상된 모듈 ID에서도 슬롯·호출·이력을 보존한다: %s · %s · %s" % [location, str(id), message]
		):
			return


func _finish_and_rewind(view: View, duel: Duel) -> void:
	var auto_before := FileAccess.get_file_as_bytes(_slot("auto"))
	var window: Window = view.get_node("Slots")
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	await process_frame
	var close: Button = window.get_node("Margin/Layout/Close")
	close.grab_focus()
	_key(KEY_ENTER, window)
	_check(
		not window.visible and duel.play_events == 0 and _duel(view) == duel,
		"복원한 모듈은 슬롯 닫기 입력을 받지 않는다"
	)
	_key(KEY_ENTER)
	var played := duel.play_events
	await process_frame
	_check(
		played == 2 and view._history.current["state"] == Duel.WIN,
		"슬롯을 닫자마자 별도로 누른 Enter만 연결자를 거쳐 첫 결과 묶음을 적용한다"
	)
	_check(
		auto_before == FileAccess.get_file_as_bytes(_slot("auto")),
		"이미 대사를 본 같은 장면에서는 모듈 복원 뒤에도 자동 저장하지 않는다"
	)
	var history := view._history.previous
	_check(
		history.size() == 2 and history.back()["module"]["entry"]["turn"] == 1,
		"결과 직전 상태와 진입 사본을 한 번만 이력에 둔다"
	)
	view._save_slot(3)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(_slot("3")))
	view._load_slot(3)
	_check(view._history.current["state"] == Duel.WIN, "이력이 있는 후속 대기점을 재대입 없이 불러온다")
	if not _check(view.rewind(), "로드한 이력에서도 모듈 진입으로 되감는다"):
		return
	var replay := _duel(view)
	if not _check(
		(
			replay != null
			and replay.starts == 0
			and replay.progress == {"turn": 1, "phase": "entry"}
			and view._module_call.entry["state"] == INITIAL
			and view._module_call.backlog.size() == 1
		),
		"되감기는 저장 불가능한 초기 단계와 진입 당시 백로그를 복원한다"
	):
		return
	if _check(saved is Dictionary, "이력이 있는 슬롯을 손상 시험의 바탕으로 읽는다"):
		_invalid_module_ids(view, saved, 1)
		_check_module_format(view._slot_store, 3, 1)
	replay.finished.emit(Duel.LOSE)
	await process_frame
	_check(view._history.current["state"] == Duel.LOSE, "되감은 호출에서 다른 결과를 받는다")


func _title_round_trip(title: Title) -> void:
	var view := title.get_node_or_null("DialogueView") as View
	view._load_slot(1)
	var duel := _duel(view)
	if not _check(duel != null, "자동 저장을 위해 모듈을 다시 연다"):
		return
	duel.set_phase("between", 7)
	view._return_to_title()
	await process_frame
	_check(title.get_node_or_null("DialogueView") == null, "턴 사이에서는 복귀 직전 자동 저장을 허용한다")
	title._load_game(SlotStore.AUTO)
	view = title.get_node_or_null("DialogueView") as View
	duel = _duel(view) if view != null else null
	_check(
		duel != null and duel.starts == 0 and duel.progress["turn"] == 7,
		"타이틀의 자동 슬롯도 모듈을 같은 턴에서 연다"
	)


func _confirmation_boundaries(title: Title) -> void:
	var view := title.get_node_or_null("DialogueView") as View
	var duel := _duel(view) if view != null else null
	if not _check(duel != null, "복원한 비무에서 확인 경계를 시험한다"):
		return
	for phase: String in ["between", "timing"]:
		for accepted: bool in [false, true]:
			await _capture_before_overwrite(view, duel, phase, accepted)
	_prepare_quick_load()
	for quick: bool in [true, false]:
		await _fresh_restore(view, quick, false)
		await _fresh_restore(view, quick, true)
	for entry: bool in [false, true]:
		for quick: bool in [true, false]:
			duel = _duel(view)
			if not _check(duel != null, "기존 비무를 둔 채 승인 실패를 시험한다"):
				return
			await _failed_confirmed_restore(view, duel, quick, entry)
	await _failed_historical_entry(view)


func _capture_before_overwrite(view: View, duel: Duel, phase: String, accepted: bool) -> void:
	var path := _slot("1")
	var before := FileAccess.get_file_as_bytes(path)
	duel.set_phase("between", 7)
	var calls := duel.snapshot_calls
	_slot_input(view, false, "Save")
	if not _check(
		(
			view._confirm.visible
			and duel.snapshot_calls == calls + 1
			and not before.is_empty()
			and FileAccess.get_file_as_bytes(path) == before
		),
		"덮어쓰기 요청은 7턴 사본을 한 번 고정하되 파일은 바꾸지 않는다"
	):
		return
	var timer := Timer.new()
	timer.one_shot = true
	duel.add_child(timer)
	timer.timeout.connect(duel.set_phase.bind(phase, 8))
	timer.start(0.05)
	await timer.timeout
	timer.queue_free()
	_check(
		duel.progress["turn"] == 8 and FileAccess.get_file_as_bytes(path) == before,
		"확인 중 턴이 바뀌어도 기존 슬롯은 그대로다"
	)
	if accepted:
		_confirm_yes(view)
		var written: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_check(
			(
				written is Dictionary
				and written["current"]["module"]["current"]["turn"] == 7
				and written["current"]["module"]["current"]["phase"] == "between"
				and duel.progress["turn"] == 8
				and duel.snapshot_calls == calls + 1
			),
			"예에서 8턴이 아닌 요청 당시 7턴을 다시 캡처하지 않고 쓴다"
		)
	else:
		_key(KEY_ENTER, view._confirm)
		_check(FileAccess.get_file_as_bytes(path) == before, "아니요는 원래 슬롯 바이트를 보존한다")
	view.get_node("Slots").hide()


func _failed_confirmed_restore(view: View, duel: Duel, quick: bool, entry: bool) -> void:
	var path := _slot("quick" if quick else "1")
	var bytes := FileAccess.get_file_as_bytes(path)
	duel.set_phase("between", 9)
	var history := view._history
	var anchor := history.current.duplicate(true)
	var previous := history.previous.duplicate(true)
	var cancellations := duel.cancellations
	_slot_input(view, quick, "Load")
	_check(view._confirm.visible and _duel(view) == duel, "준비된 슬롯은 확인 전까지 9턴을 유지한다")
	await process_frame
	Duel.reject_current_restore = not entry
	Duel.reject_entry_restore = entry
	_confirm_yes(view)
	Duel.reject_current_restore = false
	Duel.reject_entry_restore = false
	var reason := "진입" if entry else "현재"
	var message: Label = view.get_node("SaveMessage" if quick else SLOT_UI + "Message")
	_check(
		(
			"current · " in message.text
			and "%s 사본을 복원할 수 없습니다" % reason in message.text
			and (quick or view.get_node("Slots").visible)
			and _duel(view) == duel
			and duel.progress["turn"] == 9
			and duel.cancellations == cancellations
			and view._history == history
			and history.current == anchor
			and history.previous == previous
			and FileAccess.get_file_as_bytes(path) == bytes
		),
		"예에서 %s 복원이 실패하면 진행·이력·슬롯과 번호 창을 보존한다" % reason
	)
	view.get_node("Slots").hide()


func _failed_historical_entry(view: View) -> void:
	# 지연 조각이 없는 원래 슬롯에서 결과를 내어 되감기용 모듈 이력을 만든다.
	view._load_slot(1)
	var duel := _duel(view)
	if not _check(duel != null and not view._module_call.lines_playing, "이력에 남길 비무를 연다"):
		return
	view.playback_settings.instant_text = true
	duel.finished.emit(Duel.WIN)
	await process_frame
	if not _check(
		view._history.previous.size() == 2 and view._history.previous[1].has("module"),
		"복귀 대사 전 이력에 모듈 진입 사본을 남긴다"
	):
		return
	for slot: int in [SlotStore.QUICK, 1]:
		_check(view._write_slot(slot).is_empty(), "모듈 이력이 있는 복귀 대사를 저장한다")
	for quick: bool in [true, false]:
		await process_frame
		_advance(view)
		_check(
			view.status.text == "엔딩" and view._history.current["event"]["값"] == "끝",
			"복귀 대사가 아니라 엔딩에서 불러온다"
		)
		var history := view._history
		var point := history.current.duplicate(true)
		var previous := history.previous.duplicate(true)
		var bytes := _slot_bytes()
		_slot_input(view, quick, "Load")
		if _check(view._confirm.visible, "유효한 모듈 이력을 먼저 확인한다"):
			await process_frame
			Duel.reject_entry_restore = true
			_confirm_yes(view)
			Duel.reject_entry_restore = false
			var message: Label = view.get_node("SaveMessage" if quick else SLOT_UI + "Message")
			_check(
				(
					"history[1]" in message.text
					and "진입 사본을 복원할 수 없습니다" in message.text
					and view.status.text == "엔딩"
					and view._history.current["event"]["값"] == "끝"
					and view._history == history
					and history.current == point
					and history.previous == previous
					and _slot_bytes() == bytes
					and (quick or view.get_node("Slots").visible)
				),
				"예에서 이력의 진입 복원이 실패하면 엔딩·이력·파일과 번호 창을 보존한다"
			)
		view.get_node("Slots").hide()


func _fresh_restore(view: View, quick: bool, with_lines: bool) -> void:
	var old := _duel(view)
	if not _check(old != null, "복원 전 비무를 얻는다"):
		return
	old.set_phase("between", 9)
	var path := _slot("quick" if quick else "1")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not _check(saved is Dictionary, "7턴 시험의 정상 슬롯을 읽는다"):
		return
	var requested: Dictionary = saved.duplicate(true)
	var current: Dictionary = requested["current"]["module"]["current"]
	if with_lines:
		current["pending_line"] = true
	else:
		current["remaining_ms"] = 500
	if not _write(path, requested):
		return
	_slot_input(view, quick, "Load")
	if not _check(view._confirm.visible, "슬롯을 먼저 검증하고 확인 창을 연다"):
		return
	await create_timer(0.05 if with_lines else 0.70).timeout
	_check(_duel(view) == old and old.progress["turn"] == 9, "질문 중에는 기존 9턴을 유지한다")
	if with_lines and not quick:
		# 응답은 파일을 다시 읽지 않고 질문을 연 시점의 사본을 사용한다.
		current["turn"] = 11
		current.erase("pending_line")
		_write(path, requested)
	var bytes := FileAccess.get_file_as_bytes(path)
	_confirm_yes(view)
	var restored := _duel(view)
	if _check(restored != null and restored != old, "예에서 새 비무를 장착한다"):
		await physics_frame
		await process_frame
		_check(restored.progress["turn"] == 7 and restored.can_save(), "예에서 7턴 사이 상태로 연다")
		if with_lines:
			var keys: Array = view._module_call.backlog.map(
				func(line: Dictionary) -> String: return line["text_key"]
			)
			var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
			_check(
				(
					restored.restore_line_requests == 1
					and restored.paused_lines == 1
					and keys.count("새 조각") == 1
					and body.is_visible_in_tree()
					and body.text == "새 조각"
				),
				"새 복원의 지연된 첫 조각 요청을 받아 화면과 백로그에 한 번 표시한다"
			)
		else:
			_check(restored.remaining_on_attach > 0, "확인 대기가 저장된 남은 시간을 줄이지 않는다")
	_check(FileAccess.get_file_as_bytes(path) == bytes, "복원은 현재 파일을 다시 쓰지 않는다")
	_write(path, saved)


func _slot_input(view: View, quick: bool, action: String) -> void:
	if quick:
		_key(KEY_F5 if action == "Save" else KEY_F9)
	else:
		view.get_node("HistoryControls/OpenSlots").pressed.emit()
		_key(KEY_S if action == "Save" else KEY_L, view.get_node("Slots"))
		var button: Button = view.get_node(SLOT_UI + "Slot1/" + action)
		button.grab_focus()
		_key(KEY_ENTER, view.get_node("Slots"))


func _scene_autosave(title: Title) -> void:
	var new_game: Button = title.get_node("Menu/Buttons/NewGame")
	var first_auto: PackedByteArray
	var result_auto: Dictionary
	for restored: bool in [false, true]:
		new_game.pressed.emit()
		var view := title.get_node_or_null("DialogueView") as View
		if not _check(view != null, "장면 전환 확인용 새 게임을 시작한다"):
			return
		var auto := _slot("auto")
		if restored:
			_check(FileAccess.get_file_as_bytes(auto) == first_auto, "새 게임은 이전 장면부터 저장한다")
			_key(KEY_F9)
			_confirm_yes(view)
			_check(FileAccess.get_file_as_bytes(auto) == first_auto, "모듈 로드 자체는 자동 저장하지 않는다")
		else:
			first_auto = FileAccess.get_file_as_bytes(auto)
			view.playback_settings.instant_text = true
			view.get_node("Dialogue").sync_playback_controls()
			_advance(view)
		var duel := _duel(view)
		if not _check(duel != null, "첫 대사를 보기 전의 경기장 모듈을 연다"):
			return
		var stage: Stage = view.get_node("Stage")
		var music: AudioStreamPlayer = stage.get_node("Music")
		if restored:
			_check(
				stage._effects.is_empty() and is_equal_approx(music.volume_linear, 0.37),
				"모듈 복원은 페이드를 다시 재생하지 않고 끝 음량을 즉시 적용한다"
			)
		else:
			_check(
				stage._effects.has("music") and music.volume_linear > 0.37, "병행 음량 연출 중 모듈을 저장한다"
			)
			duel.set_phase("between", 3)
			_check(view._write_slot(1).is_empty(), "음량 연출 중인 모듈을 번호 슬롯에 저장한다")
			_prepare_quick_load()
			var quick := view._slot_store.load_slot(SlotStore.QUICK)
			_check(
				quick.has("history") and quick["history"].current["stage"]["music_volume"] == 37,
				"모듈 슬롯에는 페이드 중간값이 아니라 목표 음량을 쓴다"
			)
		duel.finished.emit(Duel.WIN)
		await process_frame
		var slot := view._slot_store.load_slot(SlotStore.AUTO)
		if not _check(slot.has("history"), "자동 슬롯을 읽는다: " + slot.get("error", "")):
			return
		var current: Dictionary = slot["history"].current
		if restored:
			_check(current == result_auto, "복원한 턴에서 결과를 내도 새 장면 첫 대사를 자동 저장한다")
		else:
			result_auto = current
			_check(
				(
					current["cursor"]["scene"] == "경기장"
					and current["event"].get("글") == "복귀"
					and current["state"] == Duel.WIN
				),
				"복원하지 않고 진행해도 경기장 첫 대사를 자동 저장한다"
			)
		view._return_to_title()
		await process_frame


func _call_replacement() -> void:
	var view := preload("res://scenes/dialogue/view.tscn").instantiate() as View
	view.autostart = false
	view.slots_path = _directory.path_join("saves")
	view.playback_settings.instant_text = true
	root.add_child(view)
	view.play(_program(false), "module-lifecycle")
	_advance(view)
	var first := _duel(view)
	first.set_phase("between", 3)
	_check(view._write_slot(3).is_empty(), "비무 중 재진입할 슬롯을 만든다")
	var anchor := view._history.current.duplicate(true)
	first.request_lines.emit("안내")
	view._load_slot(3, true)
	first.finished.emit(Duel.WIN)
	_confirm_yes(view)
	var second := _duel(view)
	if not _check(second != null and second != first, "조각 중 같은 비무를 새 호출로 불러온다"):
		view.free()
		return
	# 같은 씬·커서로 복원한 직후에도 이전 호출의 모든 신호를 무시한다.
	first.request_lines.emit("새안내")
	first.save_allowed_changed.emit(false)
	first.finished.emit(Duel.LOSE)
	_check(
		(
			first.cancellations == 1
			and first.resumed_lines == 0
			and first.paused_lines == 1
			and view._module_call.save_allowed
			and not view._module_call.answered
			and view._history.current == anchor
			and not view.get_node("Dialogue/Line").visible
		),
		"취소된 조각·저장 신호·반환이 재진입한 호출을 변경하지 않는다"
	)

	# 확인 창에서 결과 적용을 기다리는 동안 불러오기로 다시 교체한다.
	view._load_slot(3, true)
	second.finished.emit(Duel.WIN)
	await process_frame
	_check(view._confirm.visible and view._module_call.answered, "반환을 보류한다")
	_confirm_yes(view)
	var last := _duel(view)
	_check(second.cancellations == 1 and last != second, "확인 후 이전 호출을 한 번 취소한다")
	await process_frame
	if not _check(
		last != null and last == _duel(view) and view._history.current == anchor, "옛 반환을 버린다"
	):
		view.free()
		return

	# 마지막 줄의 입력이 끝나기 전에 확인 창을 열면 재개도 결정을 기다린다.
	last.request_lines.emit("안내")
	await process_frame
	_advance(view)
	view._load_slot(3, true)
	await _drain_input()
	_check(view._confirm.visible and last.resumed_lines == 0, "로드 확인 중에는 조각을 재개하지 않는다")
	_key(KEY_ENTER, view._confirm)
	await _drain_input()
	_check(not view._confirm.visible and last.resumed_lines == 1, "로드 취소 뒤 현재 호출만 한 번 재개한다")
	last.finished.emit(Duel.WIN)
	last.finished.emit(Duel.LOSE)
	await process_frame
	_check(
		(
			view._module_call == null
			and view._history.current.state == Duel.WIN
			and view._history.previous.size() == 2
		),
		"첫 결과와 호출 이력을 한 번만 반영한다"
	)
	view.free()


func _drain_input() -> void:
	for frame in 4:
		await physics_frame
		await process_frame


func _program(across_scene: bool) -> Dictionary:
	var program := {
		"entry": "시작",
		"characters": {},
		"assets": {},
		"variables":
		{
			"호감": {"타입": "정수", "최소": 0, "최대": 10, "기본값": 0},
			"승패": {"타입": "문자열열거", "허용값": ["미정", "승리", "패배"], "기본값": "미정"},
		},
		"modules":
		{
			"비무":
			{
				"씬": DUEL_SCENE,
				"인자형": {"층": "정수"},
				"대사조각": ["안내", "새안내"],
				"결과": [Duel.WIN, Duel.LOSE],
				"저장판": 1,
			}
		},
		"scenes":
		{
			"시작":
			[
				{"op": "대사", "인물": null, "글": "진입"},
				{
					"op": "플레이",
					"값":
					{
						"모듈": "비무",
						"인자": {"층": 2},
						"받기": {"호감": {"더함": "호감"}, "승패": {"설정": "승패"}},
					}
				},
				{"op": "대사", "인물": null, "글": "복귀"},
				{"op": "엔딩", "값": "끝"},
			],
			"안내": [{"op": "대사", "인물": null, "글": "조각"}],
			"새안내": [{"op": "대사", "인물": null, "글": "새 조각"}]
		},
	}
	if across_scene:
		var scenes: Dictionary = program["scenes"]
		var first: Array = scenes["시작"]
		scenes["경기장"] = (
			[
				{
					"op": "무대 연출",
					"값": {"종류": "음량", "목표": 37, "시간": 30000, "기다림": false},
				}
			]
			+ first.slice(1)
		)
		scenes["시작"] = [first.front(), {"op": "이동", "값": "경기장"}]
	return program


func _duel(view: View) -> Duel:
	return view._module_call.scene as Duel if view._module_call != null else null


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _key(key: Key, window: Window = null) -> void:
	var viewport := root if window == null else window
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		viewport.push_input(event, true)


func _confirm_yes(view: View) -> void:
	if _check(view._confirm.visible, "슬롯을 교체하거나 복원하기 전에 확인한다"):
		_key(KEY_TAB, view._confirm)
		_key(KEY_ENTER, view._confirm)


func _slot(name: String) -> String:
	return _directory.path_join("saves/%s.json" % name)


func _slot_bytes() -> Array:
	return [
		FileAccess.get_file_as_bytes(_slot("1")),
		FileAccess.get_file_as_bytes(_slot("quick")),
		FileAccess.get_file_as_bytes(_slot("auto"))
	]


func _write(path: String, data: Dictionary, prefix := PackedByteArray()) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "시험 파일을 연다: " + path):
		return false
	var written := file.store_buffer(prefix + JSON.stringify(data).to_utf8_buffer())
	file.close()
	return _check(written, "시험 파일을 쓴다: " + path)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
