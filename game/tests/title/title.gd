extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const View = preload("res://scenes/dialogue/view.gd")
const Playback = preload("res://dialogue/playback.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const SlotsWindow = preload("res://scenes/dialogue/slots.gd")
const FIXTURE := "res://tests/dialogue/fixtures/slots/program.json"
const BUTTONS := "Menu/Buttons/"
const SLOT_UI := "Slots/Margin/Layout/"
const RETURN_BUTTON := "HistoryControls/ReturnToTitle"
const KST_OFFSET := 32400

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(8).timeout.connect(quit.bind(2))
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--quit-confirmation":
		await _exercise_quit(args[1])
		return
	var base := ProjectSettings.globalize_path("res://../build/tmp")
	var directory := base.path_join("title-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	if _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 전용 경로를 만든다"):
		await _exercise_menu(directory)
		_check_quit_process(directory)
		_cleanup(directory)
	# 오디오 서버가 효과음 재생 종료를 처리할 시간을 준다.
	await create_timer(0.3).timeout
	if _failures == 0:
		print("Title menu and confirmation checks passed")
	quit(0 if _failures == 0 else 1)


func _exercise_menu(directory: String) -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var title := (load(main_scene) as PackedScene).instantiate() as Title
	if not _check(title != null, "시작 씬은 타이틀 화면이다"):
		return
	title.program_path = FIXTURE
	title.data_directory = directory
	root.add_child(title)
	await process_frame

	var resume: Button = title.get_node(BUTTONS + "Continue")
	_check(resume.disabled, "슬롯이 없을 때 이어하기가 비활성이다")
	title.get_node(BUTTONS + "OpenSettings").pressed.emit()
	var settings: Window = title.get_node("Settings")
	_check(settings.visible, "타이틀에서 기존 진행 설정 창을 연다")
	settings.setting_changed.emit("instant_text", true)
	settings.close_requested.emit()

	title.get_node(BUTTONS + "NewGame").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	if not _check(view != null, "새 게임에서 대사 화면을 연다"):
		return
	_check(not resume.is_visible_in_tree(), "대사 화면에서는 타이틀 메뉴를 숨긴다")
	_check(
		view._history.current["cursor"]["scene"] == "시작" and view.playback_settings.instant_text,
		"시작 장면에서 타이틀의 설정을 적용한다"
	)
	var auto_path := directory.path_join("saves/auto.json")
	_check(FileAccess.file_exists(auto_path), "새 게임의 첫 입력 대기점에서 자동 저장한다")
	var auto_before := FileAccess.get_file_as_bytes(auto_path)
	await _check_return_cancel(view)
	_check(FileAccess.get_file_as_bytes(auto_path) == auto_before, "복귀 취소는 자동 슬롯을 보존한다")
	_advance(view)
	_choose_first(view)
	var slot_path := directory.path_join("saves/1.json")
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node(SLOT_UI + "Slot1/Save").pressed.emit()
	_check(FileAccess.file_exists(slot_path), "대사 화면에서 시험 슬롯을 저장한다")
	_check_overwrite_time(view, slot_path)
	view.get_node(SLOT_UI + "Close").pressed.emit()
	await process_frame
	_advance(view)
	_choose_first(view)
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == "우회", "새 게임에서 엔딩에 도착한다"
	)
	_confirm_return(view)
	await process_frame
	_check(
		resume.is_visible_in_tree() and not resume.disabled and not title.has_node("DialogueView"),
		"엔딩에서 돌아오면 타이틀을 표시하고 이어하기를 활성화한다"
	)

	var saved := View.read_slot_start(FIXTURE, auto_path.get_base_dir(), SlotStore.AUTO)
	_check(
		saved.has("history") and saved["history"].current["event"]["op"] == "엔딩",
		"타이틀로 돌아가기 직전의 엔딩을 자동 저장한다"
	)
	_check(DirAccess.remove_absolute(auto_path) == OK, "일반 슬롯만 검사하도록 자동 슬롯을 제거한다")
	_check(DirAccess.rename_absolute(slot_path, slot_path + ".bak") == OK, "시험 슬롯을 백업만 남은 상태로 옮긴다")
	view = null
	title.queue_free()
	await process_frame
	title = (load(main_scene) as PackedScene).instantiate() as Title
	title.program_path = FIXTURE
	title.data_directory = directory
	root.add_child(title)
	resume = title.get_node(BUTTONS + "Continue")
	_check(not resume.disabled, "재시작 뒤 백업만 남은 슬롯도 이어할 수 있다")
	resume.pressed.emit()
	var slot_window: SlotsWindow = title.get_node("Slots")
	_check(
		slot_window.visible and not title.get_node(SLOT_UI + "Slot1/Save").visible,
		"이어하기에서 기존 슬롯 창을 불러오기 용도로 연다"
	)
	var empty_load: Button = title.get_node(SLOT_UI + "Slot2/Load")
	var empty_label: Label = title.get_node(SLOT_UI + "Slot2/Summary")
	var backup_label: Label = title.get_node(SLOT_UI + "Slot1/Summary")
	var requested: Array[int] = []
	slot_window.load_requested.connect(func(slot: int) -> void: requested.append(slot))
	empty_load.pressed.emit()
	var message: Label = title.get_node(SLOT_UI + "Message")
	_check(
		(
			empty_load.disabled
			and empty_load.focus_mode == Control.FOCUS_NONE
			and empty_label.text == "비어 있음"
			and message.text.is_empty()
			and requested.is_empty()
			and slot_window.visible
		),
		"빈 슬롯을 표시하고 불러오기를 요청하지 않는다"
	)
	var backup_time := _kst(slot_path + ".bak")
	_check(
		(
			backup_label.text == "우회\n%s · 최신 저장" % backup_time
			and backup_label.tooltip_text == backup_label.text
		),
		"백업만 남은 슬롯의 장면과 정확한 한국 시각을 표시한다"
	)
	_check_time_boundaries(slot_window)
	if not await _check_latest_slot(title, slot_window, slot_path, auto_before, requested):
		return
	view = await _exercise_latest_entry_points(title, slot_window, requested)
	if view == null:
		return
	var backup_path := slot_path.get_base_dir().path_join("3.json.bak")
	_check(
		(
			FileAccess.get_file_as_bytes(slot_path) == auto_before
			and (
				FileAccess.get_file_as_bytes(backup_path)
				== FileAccess.get_file_as_bytes(slot_path + ".bak")
			)
		),
		"손상 슬롯을 건너뛰고 복원한 뒤에도 정상 저장 파일을 보존한다"
	)

	_confirm_return(view)
	await process_frame
	title.get_node(BUTTONS + "NewGame").pressed.emit()
	view = title.get_node_or_null("DialogueView") as View
	if not _check(view != null, "이어하기 뒤 다시 새 게임을 시작할 수 있다"):
		return
	_check(
		(
			view._history.current["cursor"]["scene"] == "시작"
			and view._history.current["state"]["점수"] == 1
			and view._history.previous.is_empty()
			and view.playback_settings.instant_text
			and view.get_node("Dialogue")._read_history.has_read("history_intro")
		),
		"새 게임은 상태·이력을 초기화하고 설정·읽음 기록을 유지한다"
	)
	for file: String in [
		slot_path,
		slot_path + ".bak",
		slot_path.get_base_dir().path_join("2.json"),
		backup_path,
	]:
		_check(DirAccess.remove_absolute(file) == OK, "특수 슬롯만 검사하도록 일반 슬롯을 제거한다")
	_advance(view)
	if not await _retry_title_after_save_error(title, view, auto_path):
		title.queue_free()
		await process_frame
		return
	view = _continue_special(title, "Auto", "자동")
	if view != null:
		_check(view._history.current["event"]["op"] == "선택", "타이틀에서 자동 슬롯의 선택 대기점을 복원한다")
		view.get_node("Dialogue/QuickControls/Save").pressed.emit()
		_choose_first(view)
		_confirm_return(view)
		await process_frame
		_check(DirAccess.remove_absolute(auto_path) == OK, "빠른 슬롯만 남긴다")
		title.queue_free()
		await process_frame
		title = (load(main_scene) as PackedScene).instantiate() as Title
		title.program_path = FIXTURE
		title.data_directory = directory
		root.add_child(title)
		view = _continue_special(title, "Quick", "빠른")
		if view != null:
			_check(view._history.current["event"]["op"] == "선택", "타이틀에서 빠른 슬롯의 선택 대기점을 복원한다")
	title.queue_free()
	await process_frame


func _check_overwrite_time(view: View, slot_path: String) -> void:
	var original := FileAccess.get_file_as_bytes(slot_path)
	view.get_node(SLOT_UI + "Slot1/Save").pressed.emit()
	var confirm := view._confirm
	var question: Label = confirm.get_node("Layout/Question")
	_check(
		(
			confirm.visible
			and question.text.begins_with("슬롯 1 · 우회 · %s\n" % _kst(slot_path))
			and confirm.get_node("Layout/Buttons/No").has_focus()
		),
		"덮어쓰기 확인에 정확한 한국 시각을 표시하고 아니요에 초점을 둔다"
	)
	_key(confirm, KEY_ENTER)
	_check(
		not confirm.visible and FileAccess.get_file_as_bytes(slot_path) == original,
		"덮어쓰기를 취소하면 원래 슬롯을 보존한다"
	)


func _check_latest_slot(
	title: Title,
	window: SlotsWindow,
	slot_path: String,
	older: PackedByteArray,
	requested: Array[int]
) -> bool:
	window.hide()
	if not _write_bytes(slot_path, older):
		return false
	var backup := slot_path.get_base_dir().path_join("3.json.bak")
	var broken := slot_path.get_base_dir().path_join("2.json")
	await create_timer(1.1, true, false, true).timeout
	if not _write_bytes(backup, FileAccess.get_file_as_bytes(slot_path + ".bak")):
		return false
	# 요약의 장면은 읽을 수 있어도 복원할 수 없는 파일을 더 높은 순서에 둔다.
	var invalid := '{"current":{"cursor":{"scene":"손상된 기록"}}}'
	if not _write_bytes(broken, invalid.to_utf8_buffer()):
		return false
	var older_time := FileAccess.get_modified_time(slot_path)
	var latest_time := FileAccess.get_modified_time(backup)
	var broken_time := FileAccess.get_modified_time(broken)
	_check(
		older_time > 0 and latest_time > older_time and broken_time >= latest_time,
		"정렬 시험의 실제 파일 수정 시각을 확인한다"
	)
	title.get_node(BUTTONS + "Continue").pressed.emit()
	# 헤드리스 창 크기와 관계없이 행을 배치한 뒤 방향키로 이동한다.
	window.size = SlotsWindow.Tokens.SLOT_SIZE
	await process_frame
	var latest_load: Button = title.get_node(SLOT_UI + "Slot3/Load")
	var latest_label: Label = title.get_node(SLOT_UI + "Slot3/Summary")
	var older_label: Label = title.get_node(SLOT_UI + "Slot1/Summary")
	var broken_load: Button = title.get_node(SLOT_UI + "Slot2/Load")
	var broken_label: Label = title.get_node(SLOT_UI + "Slot2/Summary")
	var older_load: Button = title.get_node(SLOT_UI + "Slot1/Load")
	_check(
		latest_load.has_focus() and latest_label.text == "우회\n%s · 최신 저장" % _kst(backup),
		"목록 중간의 최신 정상 백업에 최신 표시와 기본 초점을 둔다"
	)
	_check(
		(
			older_label.text == "시작\n%s" % _kst(slot_path)
			and "불러오기 불가" in broken_label.text
			and "저장 버전" in broken_label.tooltip_text
			and "최신 저장" not in broken_label.text
		),
		"오래된 기록과 복원할 수 없는 기록은 최신으로 표시하지 않는다"
	)
	broken_load.pressed.emit()
	_check(
		(
			broken_load.disabled
			and broken_load.focus_mode == Control.FOCUS_NONE
			and requested.is_empty()
		),
		"복원할 수 없는 행은 초점과 불러오기 요청을 받지 않는다"
	)
	_key(window, KEY_UP)
	_check(older_load.has_focus(), "위 방향키로 손상된 2번을 건너뛰고 1번으로 이동한다")
	_key(window, KEY_DOWN)
	return _check(latest_load.has_focus(), "아래 방향키로 3번 백업에 돌아온다")


func _exercise_latest_entry_points(
	title: Title, window: SlotsWindow, requested: Array[int]
) -> View:
	_key(window, KEY_ENTER)
	var view := _check_latest_restore(title, window, requested, "불러오기 목록")
	if view == null:
		return null
	# 같은 저장 파일로 다음 진입을 시험하도록 복귀 자동 저장 없이 타이틀을 연다.
	title._return_to_title(view)
	requested.clear()
	await process_frame
	_check(title.get_node(BUTTONS + "Resume").has_focus(), "이어하기에 타이틀 초점을 둔다")
	_key(root, KEY_ENTER)
	return _check_latest_restore(title, window, requested, "타이틀 이어하기")


func _check_latest_restore(
	title: Title, window: SlotsWindow, requested: Array[int], route: String
) -> View:
	var view := title.get_node_or_null("DialogueView") as View
	if not _check(view != null and not window.visible, "%s에서 대사 화면으로 간다" % route):
		return null
	_check(requested == [3], "%s에서 정상 3번 백업만 요청한다" % route)
	_check(
		(
			view._history.current["cursor"]["scene"] == "우회"
			and view._history.current["state"]["점수"] == 2
			and view._history.previous.size() == 2
		),
		"%s에서 백업 슬롯의 장면·상태·이력을 복원한다" % route
	)
	return view


func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return _check(file != null and file.store_buffer(bytes), "실제 슬롯 파일을 쓴다")


func _kst(path: String) -> String:
	var modified := FileAccess.get_modified_time(path)
	return Time.get_datetime_string_from_unix_time(modified + KST_OFFSET, true) + " KST"


func _check_time_boundaries(window: SlotsWindow) -> void:
	for sample: Array in [
		["2026-12-13T14:59:59", "2026-12-13 23:59:59 KST"],
		["2026-12-13T15:05:00", "2026-12-14 00:05:00 KST"],
		["2026-12-31T15:00:05", "2027-01-01 00:00:05 KST"],
	]:
		var modified := Time.get_unix_time_from_datetime_string(sample[0])
		_check(
			window._summary_text({"scene": "시작", "modified": modified}) == "시작\n" + sample[1],
			"날짜·연도 경계를 넘는 정확한 한국 시각을 표시한다: " + sample[0]
		)
	_check(
		window._summary_text({"scene": "시작", "modified": 0}) == "시작\n저장 시각 확인 불가",
		"수정 시각을 읽지 못하면 날짜를 만들어 표시하지 않는다"
	)


func _check_return_cancel(view: View) -> void:
	var before := view._history.current
	var skip: Button = view.get_node("Dialogue/PlaybackControls/Skip")
	view.get_node(RETURN_BUTTON).pressed.emit()
	var confirm := view._confirm
	_check(confirm.visible, "타이틀로 돌아가기 전에 확인 창을 연다")
	var settings := view.playback_settings
	settings.auto_delay = 0.0
	settings.auto_advance = true
	_advance(view)
	await process_frame
	await process_frame
	_check(view._history.current == before, "확인 중에는 수동 및 자동 진행을 멈춘다")
	settings.skip_mode = Playback.SkipMode.ALL_LINES
	skip.set_pressed_no_signal(true)
	await process_frame
	await process_frame
	_check(view._history.current == before, "확인 중에는 스킵도 멈춘다")
	_check(confirm.get_node("Layout/Buttons/No").has_focus(), "확인 창은 아니요에 기본 포커스를 둔다")
	_key(confirm, KEY_ENTER)
	_check(
		(
			not confirm.visible
			and view.is_inside_tree()
			and view._history.current == before
			and settings.auto_advance
			and skip.button_pressed
		),
		"아니요에 포커스된 Enter는 대사와 진행 모드를 유지한다"
	)
	settings.auto_advance = false
	skip.set_pressed_no_signal(false)


func _confirm_return(view: View) -> void:
	view.get_node(RETURN_BUTTON).pressed.emit()
	_accept_with_enter(view._confirm)


func _accept_with_enter(confirm: Window) -> void:
	_key(confirm, KEY_TAB)
	_check(confirm.get_node("Layout/Buttons/Yes").has_focus(), "Tab으로 예 버튼에 포커스를 옮긴다")
	_key(confirm, KEY_ENTER)


func _check_quit_process(directory: String) -> void:
	var output: Array = []
	var code := (
		OS
		. execute(
			OS.get_executable_path(),
			[
				"--headless",
				"--path",
				ProjectSettings.globalize_path("res://"),
				"--script",
				"res://tests/title/title.gd",
				"--",
				"--quit-confirmation",
				directory,
			],
			output,
			true
		)
	)
	var log := str(output.front()) if not output.is_empty() else ""
	_check(
		code == 0 and "Quit cancellation passed" in log and "ERROR:" not in log,
		"종료 취소 후 확인하면 실제로 종료된다 (코드 %d)\n%s" % [code, log]
	)


func _exercise_quit(directory: String) -> void:
	await process_frame
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var title := (load(main_scene) as PackedScene).instantiate() as Title
	title.program_path = FIXTURE
	title.data_directory = directory
	root.add_child(title)
	var quit_button: Button = title.get_node(BUTTONS + "Quit")
	quit_button.pressed.emit()
	var confirm := title._confirm
	_check(confirm.visible, "타이틀 종료 버튼에서 확인한다")
	confirm.get_node("Layout/Buttons/No").pressed.emit()
	_check(not confirm.visible and quit_button.is_visible_in_tree(), "종료를 취소하면 타이틀에 남는다")
	title.get_node(BUTTONS + "NewGame").pressed.emit()
	var view := title.get_node("DialogueView") as View
	root.close_requested.emit()
	_check(view._confirm.visible, "게임 화면에서 창을 닫으려 해도 확인한다")
	_key(view._confirm, KEY_ESCAPE)
	_check(not view._confirm.visible and view.is_inside_tree(), "창 닫기를 취소하면 게임에 남는다")
	root.close_requested.emit()
	if _failures != 0:
		quit(1)
		return
	print("Quit cancellation passed")
	_accept_with_enter(view._confirm)
	if _failures != 0:
		quit(1)


func _key(window: Window, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	window.push_input(event, true)
	event.pressed = false
	window.push_input(event, true)


func _retry_title_after_save_error(title: Title, view: View, auto_path: String) -> bool:
	var backup := auto_path + ".bak"
	var contents := FileAccess.get_file_as_string(auto_path)
	if not _check(
		(
			DirAccess.rename_absolute(auto_path, backup) == OK
			and DirAccess.make_dir_absolute(auto_path) == OK
		),
		"이전 자동 저장을 남겨 둔 채 자동 슬롯 경로에 쓰기를 막는다"
	):
		return false
	var current := view._history.current.duplicate(true)
	var previous := view._history.previous.duplicate(true)
	_confirm_return(view)
	await process_frame
	if not _check(is_instance_valid(view) and view.get_parent() == title, "저장 실패 때 대사 화면을 유지한다"):
		return false
	var message: Label = view.get_node("SaveMessage")
	_check(
		message.is_visible_in_tree() and "자동 · 슬롯 파일을 만들 수 없습니다" in message.text,
		"자동 저장 오류를 대사 화면에 표시한다"
	)
	_check(
		(
			view._history.current == current
			and view._history.previous == previous
			and view.get_node("Dialogue/Options").is_visible_in_tree()
			and not view.get_node("HistoryControls/OpenSlots").disabled
		),
		"선택지와 이력을 유지하고 게임 중 슬롯 창을 사용할 수 있다"
	)
	_check(FileAccess.get_file_as_string(backup) == contents, "쓰기 실패 때 이전 자동 저장을 보존한다")
	if not _check(
		(
			DirAccess.remove_absolute(auto_path) == OK
			and DirAccess.rename_absolute(backup, auto_path) == OK
		),
		"자동 슬롯을 다시 쓸 수 있게 복구한다"
	):
		return false
	_confirm_return(view)
	await process_frame
	return _check(not title.has_node("DialogueView"), "복구한 뒤 같은 버튼으로 타이틀에 돌아간다")


func _continue_special(title: Title, row: String, caption: String) -> View:
	var resume: Button = title.get_node(BUTTONS + "Continue")
	_check(not resume.disabled, "%s 슬롯만 있어도 이어하기를 활성화한다" % caption)
	resume.pressed.emit()
	var slot_row: Control = title.get_node(SLOT_UI + row)
	_check(
		(
			slot_row.is_visible_in_tree()
			and slot_row.identifier == caption
			and not slot_row.has_node("Save")
		),
		"불러오기 창에 읽기 전용 %s 칸을 따로 표시한다" % caption
	)
	slot_row.get_node("Load").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	_check(view != null, "%s 칸에서 대사 화면으로 이어한다" % caption)
	return view


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _choose_first(view: View) -> void:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	if _check(margin.get_child_count() == 1, "선택지를 표시한다"):
		margin.get_child(0).get_child(0).pressed.emit()


func _cleanup(directory: String) -> void:
	for relative: String in [
		"saves/1.json",
		"saves/1.json.bak",
		"saves/2.json",
		"saves/3.json.bak",
		"saves/auto.json",
		"saves/auto.json.bak",
		"saves/quick.json",
		"saves",
		"settings.json",
		"read.json"
	]:
		var path := directory.path_join(relative)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(directory)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
