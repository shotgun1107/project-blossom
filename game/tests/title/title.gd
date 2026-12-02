extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const View = preload("res://scenes/dialogue/view.gd")
const Playback = preload("res://dialogue/playback.gd")
const FIXTURE := "res://tests/dialogue/fixtures/slots/program.json"
const BUTTONS := "Menu/Buttons/"
const SLOT_UI := "Slots/Margin/Layout/"
const RETURN_BUTTON := "HistoryControls/ReturnToTitle"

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
	await _check_return_cancel(view)
	_advance(view)
	_choose_first(view)
	var slot_path := directory.path_join("saves/1.json")
	view.get_node("HistoryControls/OpenSlots").pressed.emit()
	view.get_node(SLOT_UI + "Slot1/Save").pressed.emit()
	view.get_node(SLOT_UI + "Close").pressed.emit()
	_check(FileAccess.file_exists(slot_path), "대사 화면에서 시험 슬롯을 저장한다")
	await process_frame
	_advance(view)
	_choose_first(view)
	_check(view.status.text == "엔딩 · 우회", "새 게임에서 엔딩에 도착한다")
	_confirm_return(view)
	await process_frame
	_check(
		resume.is_visible_in_tree() and not resume.disabled and not title.has_node("DialogueView"),
		"엔딩에서 돌아오면 타이틀을 표시하고 이어하기를 활성화한다"
	)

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
	var slot_window: Window = title.get_node("Slots")
	_check(
		slot_window.visible and not title.get_node(SLOT_UI + "Slot1/Save").visible,
		"이어하기에서 기존 슬롯 창을 불러오기 용도로 연다"
	)
	title.get_node(SLOT_UI + "Slot2/Load").pressed.emit()
	var message: Label = title.get_node(SLOT_UI + "Message")
	_check(
		slot_window.visible and "슬롯 2 · 슬롯 파일을 열 수 없습니다" in message.text,
		"없는 슬롯의 기존 오류를 표시하고 타이틀에 머문다"
	)
	title.get_node(SLOT_UI + "Slot1/Load").pressed.emit()
	view = title.get_node_or_null("DialogueView") as View
	if not _check(view != null and not slot_window.visible, "성공하면 슬롯 창을 닫고 대사 화면을 연다"):
		return
	_check(
		(
			view._history.current["cursor"]["scene"] == "우회"
			and view._history.current["state"]["점수"] == 2
			and view._history.previous.size() == 2
		),
		"백업 슬롯의 장면·상태·이력을 복원한다"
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
	_confirm_return(view)
	await process_frame
	title.queue_free()
	await process_frame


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


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _choose_first(view: View) -> void:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	if _check(margin.get_child_count() == 1, "선택지를 표시한다"):
		margin.get_child(0).get_child(0).pressed.emit()


func _cleanup(directory: String) -> void:
	for relative: String in [
		"saves/1.json", "saves/1.json.bak", "saves", "settings.json", "read.json"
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
