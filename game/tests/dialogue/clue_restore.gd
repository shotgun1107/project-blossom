extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const FIXTURE := "res://tests/dialogue/fixtures/clue_restore/program.json"
const SLOT_UI := "Slots/Margin/Layout/"
const OLD_OPTIONS := ["복원_도전", "복원_위험"]
const NEW_OPTIONS := ["복원_도전", "복원_기억"]
const EMPTY_ERROR := "보이는 선택지가 없습니다."

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var base := ProjectSettings.globalize_path("res://../build/tmp")
	base = base.path_join("clue-restore-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	for label: String in ["restore", "blocked"]:
		var directory := base.path_join(label)
		if _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 경로를 만든다"):
			if label == "restore":
				await _follows_current_clues(directory)
			else:
				await _preserves_progress_when_empty(directory)
			_cleanup(directory)
	_check(DirAccess.remove_absolute(base) == OK, "시험 상위 폴더를 정리한다")
	if _failures == 0:
		print("전역 단서 복원 검사 통과")
	quit(0 if _failures == 0 else 1)


func _follows_current_clues(directory: String) -> void:
	var title := _open_title(directory)
	var view := await _reach_gate(title)
	if not _check(_options(view) == OLD_OPTIONS and view._clues.is_empty(), "처음에는 옛 선택지만 보인다"):
		title.free()
		return
	var checkpoint := view._history.current.duplicate(true)
	_save(view, "Slot1")
	view.get_node("Dialogue/QuickControls/Save").pressed.emit()
	var old_slots := _slot_contents(directory)
	_check(old_slots.size() == 3, "일반·자동·빠른 슬롯에 단서 없이 저장한다")

	_pick(view, 0)
	_save(view, "Slot2")
	old_slots["2.json"] = FileAccess.get_file_as_string(directory.path_join("saves/2.json"))
	_rejects_malformed_options(view, old_slots)
	_load(view, "Slot2")
	_check(
		view._history.current["event"].get("글") == "복원_실패직전" and view._clues.is_empty(),
		"다른 슬롯에서 실패 직전 대기점을 불러온다"
	)
	# 복원과 같은 프레임에는 확인 입력을 무시한다.
	var restored_frame := Engine.get_process_frames()
	while Engine.get_process_frames() == restored_frame:
		await process_frame
	_advance(view)
	var clues := FileAccess.get_file_as_string(directory.path_join("clues.json"))
	var saved_clues: Variant = JSON.parse_string(clues)
	_check(
		(
			view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "실패"
			and view._history.current["state"] == {"준비": false}
			and saved_clues is Dictionary
			and saved_clues.get("version") == 1
			and saved_clues.get("clues") == ["표식"]
		),
		(
			"실패하기 전에 일반 상태가 바뀌고 단서를 파일에 남긴다: %s, %s, %s"
			% [view.status.text, view._history.current["state"], clues]
		)
	)

	_check(view.rewind() and view.rewind(), "실패 뒤 두 대기점을 되감는다")
	_check_restored(view, checkpoint, "되감기")
	_load(view, "Slot2")
	_check(view.rewind(), "옛 슬롯의 선택 이력도 실제로 열 때 계산한다")
	_check_restored(view, checkpoint, "불러온 이력")
	_load(view, "Slot1")
	_check_restored(view, checkpoint, "실패 뒤 옛 체크포인트를 불러오는 회귀")
	_pick(view, 1)
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "기억",
		"복원으로 열린 버튼을 실제로 선택할 수 있다"
	)
	view.get_node("Dialogue/QuickControls/Load").pressed.emit()
	_confirm_load(view)
	_check_restored(view, checkpoint, "빠른 불러오기")
	_load(view, "Auto")
	_check_restored(view, checkpoint, "자동 불러오기")
	title.free()

	for row: String in ["Auto", "Quick"]:
		title = _open_title(directory)
		view = _continue_from(title, row)
		if _check(view != null, "타이틀에서 " + row + " 이어하기에 성공한다"):
			_check_restored(view, checkpoint, "타이틀 이어하기 " + row)
		title.free()
	_check(_slot_contents(directory) == old_slots, "복원은 옛 슬롯 파일을 다시 쓰지 않는다")
	_check(
		FileAccess.get_file_as_string(directory.path_join("clues.json")) == clues,
		"복원은 단서 파일을 다시 쓰지 않는다"
	)

	title = _open_title(directory)
	view = await _reach_gate(title)
	_check_restored(view, checkpoint, "새 게임")
	title.free()


func _rejects_malformed_options(view: View, slots: Dictionary) -> void:
	var path := view.slots_path.path_join("quick.json")
	var current := view._history.current.duplicate(true)
	var previous := view._history.previous.duplicate(true)
	for slot: String in ["1.json", "2.json"]:
		var saved: Variant = JSON.parse_string(slots.get(slot, ""))
		if not _check(saved is Dictionary, "변조할 원본 슬롯을 읽는다: " + slot):
			continue
		var point: Dictionary = saved["current"] if slot == "1.json" else saved["history"].back()
		var location := (
			"current" if slot == "1.json" else "history[%d]" % (saved["history"].size() - 1)
		)
		for value: Variant in [3, true, {}, ["복원_도전"]]:
			point["event"]["options"] = [value]
			var contents := JSON.stringify(saved)
			if not _write_slot(path, contents):
				break
			view.get_node("Dialogue/QuickControls/Load").pressed.emit()
			var message: String = view.get_node("SaveMessage").text
			_check(
				("빠른 · " + location) in message and "표시 이벤트" in message,
				"잘못된 선택지 타입의 위치와 원인을 알린다: %s %s" % [location, var_to_str(value)]
			)
			_check(
				view._history.current == current and view._history.previous == previous,
				"손상 슬롯은 진행과 이력을 바꾸지 않는다"
			)
			_check(FileAccess.get_file_as_string(path) == contents, "손상 슬롯의 원본을 보존한다")
	_write_slot(path, slots["quick.json"])


func _write_slot(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "시험 슬롯 파일을 연다"):
		return false
	var written := file.store_string(contents)
	file.close()
	return _check(written, "시험 슬롯 파일에 쓴다")


func _preserves_progress_when_empty(directory: String) -> void:
	var title := _open_title(directory)
	var view := await _reach_gate(title)
	if not _check(_options(view) == OLD_OPTIONS, "막히는 대기점에 갈 수 있다"):
		title.free()
		return
	_pick(view, 1)
	_check(_options(view) == ["복원_유일"], "획득 전에는 유효한 선택지가 하나 있다")
	_save(view, "Slot1")
	view.get_node("Dialogue/QuickControls/Save").pressed.emit()
	_pick(view, 0)
	_check(
		(
			view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "실패"
			and view._clues.has("표식")
		),
		"실패 뒤에는 옛 선택지가 모두 닫힌다"
	)
	var current := view._history.current.duplicate(true)
	var previous := view._history.previous.duplicate(true)
	var old_slots := _slot_contents(directory)
	_check(
		not view.rewind() and EMPTY_ERROR in view.get_node("SaveMessage").text,
		"되감기 대상에 유효한 선택지가 없다는 오류를 표시한다"
	)
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node(SLOT_UI + "Slot1/Load").pressed.emit()
	_check(
		(
			not view._confirm.visible
			and view.get_node("Slots").visible
			and EMPTY_ERROR in view.get_node(SLOT_UI + "Message").text
		),
		"선택할 수 없는 옛 슬롯은 확인 대신 오류를 표시하고 슬롯 창을 유지한다"
	)
	view.get_node(SLOT_UI + "Close").pressed.emit()
	view.get_node("Dialogue/QuickControls/Load").pressed.emit()
	_check(
		not view._confirm.visible and EMPTY_ERROR in view.get_node("SaveMessage").text,
		"유효한 선택지가 없는 빠른 슬롯은 복원할 수 없어 확인 창 대신 오류만 표시한다"
	)
	_check(
		(
			view._history.current == current
			and view._history.previous == previous
			and view.status.text == "엔딩"
			and view._history.current["event"]["값"] == "실패"
			and view._clues == {"표식": true}
		),
		"실패한 되감기·불러오기는 현재 진행과 단서를 보존한다"
	)
	title.free()

	title = _open_title(directory)
	_check(
		(
			_continue_from(title, "Auto") == null
			and title.get_node("Slots").visible
			and title.get_node("Menu").visible
			and EMPTY_ERROR in title.get_node(SLOT_UI + "Message").text
		),
		"이어하기에 실패하면 타이틀에 머물고 원인을 표시한다"
	)
	_check(_slot_contents(directory) == old_slots, "실패한 복원은 슬롯 원본을 보존한다")
	title.free()


func _open_title(directory: String) -> Title:
	var title := TitleScene.instantiate() as Title
	title.program_path = FIXTURE
	title.data_directory = directory
	root.add_child(title)
	return title


func _reach_gate(title: Title) -> View:
	title.get_node("Menu/Buttons/OpenSettings").pressed.emit()
	title.get_node("Settings").setting_changed.emit("instant_text", true)
	title.get_node("Settings").close_requested.emit()
	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	var view := title.get_node("DialogueView") as View
	await process_frame
	_advance(view)
	return view


func _continue_from(title: Title, row: String) -> View:
	title.get_node("Menu/Buttons/Continue").pressed.emit()
	title.get_node(SLOT_UI + row + "/Load").pressed.emit()
	return title.get_node_or_null("DialogueView") as View


func _check_restored(view: View, checkpoint: Dictionary, label: String) -> void:
	var expected := checkpoint.duplicate(true)
	expected["event"]["options"] = NEW_OPTIONS
	_check(
		(
			view._history.current == expected
			and _options(view) == NEW_OPTIONS
			and view._clues == {"표식": true}
		),
		label + ": 저장된 위치·일반 상태·백로그와 지금 단서로 고른 버튼을 복원한다"
	)


func _options(view: View) -> Array[String]:
	var result: Array[String] = []
	var buttons: VBoxContainer = view.get_node("Dialogue")._choices
	if buttons != null:
		for button: Button in buttons.get_children():
			result.append(button.text)
	return result


func _pick(view: View, index: int) -> void:
	var buttons: VBoxContainer = view.get_node("Dialogue")._choices
	if _check(buttons != null and index < buttons.get_child_count(), "누를 선택지에 도달한다"):
		buttons.get_child(index).pressed.emit()


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _save(view: View, row: String) -> void:
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node(SLOT_UI + row + "/Save").pressed.emit()
	view.get_node(SLOT_UI + "Close").pressed.emit()


func _load(view: View, row: String) -> void:
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node(SLOT_UI + row + "/Load").pressed.emit()
	_confirm_load(view)


func _confirm_load(view: View) -> void:
	if _check(view._confirm.visible, "게임 중 복원 전에 확인한다"):
		view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()


func _slot_contents(directory: String) -> Dictionary:
	var path := directory.path_join("saves")
	var contents := {}
	for slot: String in DirAccess.get_files_at(path):
		contents[slot] = FileAccess.get_file_as_string(path.path_join(slot))
	return contents


func _cleanup(directory: String) -> void:
	for path: String in _slot_contents(directory):
		_check(
			DirAccess.remove_absolute(directory.path_join("saves").path_join(path)) == OK,
			"슬롯 정리: " + path
		)
	for path: String in ["saves", "clues.json", "settings.json", "read.json", ""]:
		var target := directory.path_join(path)
		if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):
			_check(DirAccess.remove_absolute(target) == OK, "시험 경로 정리: " + path)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
