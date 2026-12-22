extends SceneTree

const Title = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const ADVANCE := "Dialogue/Line/Margin/Text/Advance"
const MENU := "HistoryControls/"
const ROW := "Margin/Layout/Slot1/"
var _view: View
var _title: Control
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var folder := parent.path_join("focus-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "시험 경로 생성")
	_title = Title.instantiate()
	_title.data_directory = folder
	root.add_child(_title)
	await process_frame
	await _title_settings()
	await _menus()
	await _fork(4)
	await _investigate()
	await _duel()
	await _to_title()
	await _continue()
	await _river()
	_title.free()
	# 오디오 스레드에서 재생 중인 시연 음악을 해제할 시간을 준다.
	await create_timer(0.3).timeout
	for path in [folder.path_join("saves/checkpoints"), folder.path_join("saves"), folder]:
		if DirAccess.dir_exists_absolute(path):
			for file in DirAccess.get_files_at(path):
				_check(DirAccess.remove_absolute(path.path_join(file)) == OK, "파일 정리")
			_check(DirAccess.remove_absolute(path) == OK, "시험 폴더 정리")
	if not _failed:
		print("키보드로 타이틀·메뉴·갈림길·조사·비무·이어하기·강호 지도·누각 조사 확인")
	quit(1 if _failed else 0)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error("%s (현재 포커스 %s)" % [message, root.gui_get_focus_owner()])
		quit(1)


func _tab_to(control: Control) -> void:
	for attempt in 24:
		if control.has_focus():
			return
		await _key(KEY_TAB)
	_check(false, "Tab으로 도달하지 못함: " + str(control.get_path()))


func _until(test: Callable, message: String) -> void:
	var limit := Time.get_ticks_msec() + 6000
	while not test.call():
		if Time.get_ticks_msec() > limit:
			_check(false, message)
			return
		await process_frame


func _line(key: String) -> void:
	await _until(
		func() -> bool:
			return (
				_view.get_node(ADVANCE).has_focus()
				and _view._history.current.get("event", {}).get("글") == key
			),
		key
	)
	await _key(KEY_ENTER)


func _module(id: String) -> void:
	await _until(
		func() -> bool:
			return (
				_view._module_call != null
				and _view._module_call.entry["module"]["id"] == id
				and _view._module_call.scene.has_focus()
			),
		id
	)


func _title_settings() -> void:
	var settings: Window = _title.get_node("Settings")
	var button: Button = _title.get_node("Menu/Buttons/OpenSettings")
	await _key(KEY_DOWN)
	_check(button.has_focus(), "빈 이어하기를 건너뛴다")
	await _key(KEY_ENTER)
	var reading := settings.find_child("읽기", true, false) as BaseButton
	_check(reading.has_focus(), "설정 첫 초점은 읽기 분류에 둔다")
	await _key(KEY_RIGHT)
	_check(settings.find_child("진행", true, false).has_focus(), "→로 다음 분류에 도달한다")
	await _key(KEY_LEFT)
	await _tab_to(settings._instant)
	await _key(KEY_ENTER)
	_check(settings._instant.button_pressed, "즉시 출력을 켠다")
	await _tab_to(reading)
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	await _tab_to(settings._skip)
	await _key(KEY_ENTER)
	_check(settings._skip.get_popup().visible, "설정 목록을 연다")
	await _key(KEY_ESCAPE)
	_check(settings.visible and not settings._skip.get_popup().visible, "목록만 닫는다")
	await _tab_to(settings.find_child("진행", true, false))
	await _key(KEY_END)
	await _key(KEY_ENTER)
	var reset: Button = _title._clue_reset.get_node("Reset")
	await _tab_to(reset)
	await _key(KEY_ENTER)
	_check(_title._confirm.visible, "단서 초기화 확인")
	await _key(KEY_ESCAPE)
	_check(settings.visible and not _title._confirm.visible and reset.has_focus(), "확인만 취소")
	await _key(KEY_ESCAPE)
	_check(not settings.visible and button.has_focus(), "설정에서 타이틀로 복귀")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	_view = _title.get_node("DialogueView")
	var error := preload("res://tests/dialogue/main_route.gd").restore_start(_view)
	_check(error.is_empty(), "이전 시작 슬롯 복원 · " + error)
	await process_frame


func _focus_choice(key: String) -> Button:
	var options: Array = _view._history.current["event"]["options"]
	var index := options.find(key)
	if index < 0:
		_check(false, "선택지 없음 · " + key)
		return null
	var choices: Control = _view.get_node("Dialogue")._choices
	var target: Button = choices.get_child(index)
	for _step in options.size():
		if target.has_focus():
			return target
		await _key(KEY_DOWN)
	_check(false, "방향키로 선택지에 도달하지 못함 · " + key)
	return null


func _menus() -> void:
	await _mouse_menu_restores(_view.get_node(ADVANCE))
	await _line("시험_시작")
	var solo := await _focus_choice("시험_혼자선택")
	await _mouse_menu_restores(solo)
	var choice := await _focus_choice("시연_선택")
	_check(choice.has_focus(), "시연 선택지에 도달")
	for menu in ["OpenSettings", "OpenBacklog", "OpenSlots"]:
		await _key(KEY_ESCAPE)
		_check(_view.get_node(MENU + "Resume").has_focus(), "Esc 시스템 메뉴에 도달")
		await _tab_to(_view.get_node(MENU + menu))
		await _key(KEY_ENTER)
		if menu == "OpenSlots":
			var slots: Window = _view.get_node("Slots")
			_check(slots.get_node("Margin/Layout/Auto/Load").has_focus(), "자동 슬롯부터 불러올 수 있다")
			_check(slots.get_node(ROW + "Load").disabled, "빈 1번 슬롯은 불러올 수 없다")
			await _key(KEY_S)
			await _tab_to(slots.get_node(ROW + "Save"))
			_check(slots.get_node(ROW + "Save").has_focus(), "저장할 슬롯을 직접 고른다")
			await _key(KEY_ENTER)
			_check(not slots.get_node(ROW + "Load").disabled, "저장 직후 같은 창에서 불러올 수 있다")
			await _key(KEY_L)
			await _key(KEY_ENTER)
			_check(_view._confirm.visible, "불러오기 확인")
			await _key(KEY_ESCAPE)
			_check(slots.visible and slots.get_node(ROW + "Load").has_focus(), "슬롯만 남긴다")
		await _key(KEY_ESCAPE)
		_check(_view.get_node(MENU + menu).has_focus(), "닫으면 출발한 메뉴로 돌아온다 " + menu)
		await _key(KEY_ESCAPE)
		_check(choice.has_focus(), "닫으면 같은 선택지로 돌아온다: " + menu)
	await _click(_view.get_node("Dialogue/QuickControls/Menu"))
	await _click(_view.get_node(MENU + "QuickSave"))
	var quick_path := _view.slots_path.path_join("quick.json")
	_check(FileAccess.file_exists(quick_path), "빠른 저장 버튼으로 저장한다")
	await _key(KEY_ESCAPE)
	await _tab_to(_view.get_node(MENU + "QuickLoad"))
	await _key(KEY_ENTER)
	_check(_view._confirm.visible, "시스템 메뉴의 빠른 불러오기로 확인창을 연다")
	await _key(KEY_ESCAPE)
	_check(DirAccess.remove_absolute(quick_path) == OK, "모듈 진입 전 빠른 슬롯을 비운다")
	await _tab_to(choice)
	await _key(KEY_ENTER)


func _mouse_menu_restores(play_focus: Control) -> void:
	await _until(play_focus.has_focus, "마우스로 메뉴를 열기 전 플레이 초점")
	var menu: Button = _view.get_node("Dialogue/QuickControls/Menu")
	await _click(menu)
	var quit_button: Button = _view.get_node(MENU + "Quit")
	var resume: Button = _view.get_node(MENU + "Resume")
	await _move_mouse(quit_button.get_global_rect().get_center())
	_check(quit_button.has_focus(), "포인터 이동은 시스템 메뉴 초점을 옮긴다")
	await _key(KEY_DOWN)
	_check(
		(
			resume.has_focus()
			and quit_button.get_theme_stylebox("hover") == quit_button.get_theme_stylebox("normal")
		),
		"포인터를 그대로 둬도 키보드 항목 하나만 강조한다"
	)
	await _key(KEY_ESCAPE)
	_check(play_focus.has_focus(), "마우스로 연 메뉴를 Esc로 닫으면 플레이 초점에 돌아간다")
	await _click(menu)
	await _click(resume)
	_check(play_focus.has_focus(), "돌아가기 버튼으로 닫아도 플레이 초점에 돌아간다")


func _click(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		click.global_position = at
		root.push_input(click, true)
	await process_frame


func _fork(branch: int) -> void:
	await _line("시연_무대인사")
	await _line("시연_지도열기")
	await _module("시연지도")
	await _key(KEY_ENTER)
	_check(_view.get_node(ADVANCE).has_focus(), "지도 안내 조각이 포커스를 받는다")
	await _key(KEY_TAB)
	_check(not _view._module_call.scene.has_focus(), "조각 뒤 지도에 Tab이 들어가지 않는다")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _tab_to(_view.get_node(ADVANCE))
	await _key(KEY_ENTER)
	await _module("시연지도")
	await _key(KEY_RIGHT)
	var map: Control = _view._module_call.scene
	_check(map.has_focus() and map.get_node("Trail").button_pressed, "오솔길로 이동")
	await _key(KEY_TAB)
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	_check(map.has_focus(), "메뉴에서 갈림길로 복귀")
	if branch == 4:
		await _key(KEY_F5)
		_check(
			not FileAccess.file_exists(_view.slots_path.path_join("quick.json")), "지도에서 F5 저장 거절"
		)
		_check(_view._write_slot(View.SlotStore.QUICK).is_empty(), "F9로 복원할 지도 사본을 준비한다")
		await _key(KEY_LEFT)
		await _key(KEY_F9)
		await _key(KEY_TAB)
		await _key(KEY_ENTER)
		await _module("시연지도")
		_check(_view._module_call.scene.get_node("Trail").button_pressed, "갈림길 선택을 복원한다")
	await _key(KEY_LEFT)
	await _key(KEY_ENTER)
	await _line("시연_표식획득")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _line("시연_표식길도착")
	for i in branch:
		await _key(KEY_DOWN)
	await _key(KEY_ENTER)


func _investigate() -> void:
	for key in ["시연_조명겹침", "시연_조명교체", "시연_조명해제"]:
		await _line(key)
	await _key(KEY_ENTER)
	await _line("시연_조사안내")
	await _module("시연수문조사")
	await _menu_help()
	for key in [KEY_RIGHT, KEY_LEFT]:
		await _module("시연수문조사")
		await _key(key)
		var id := "손잡이" if key == KEY_RIGHT else "안내판"
		_check(_view._module_call.scene.get_focus_id() == id, "화살표로 조사 대상 선택")
		await _key(KEY_ENTER)
		_check(
			(
				_view.get_node(ADVANCE).has_focus()
				and _view._module_call.scene.focus_mode == Control.FOCUS_NONE
			),
			"조사 조각 입력 우선"
		)
		await _key(KEY_ENTER)
	await _until(func() -> bool: return _view.get_node("Dialogue/Options").visible, "수문 앞")
	await _key(KEY_ENTER)
	await _line("시연_수문실패")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _line("시연_수문통과")


func _menu_help() -> void:
	var hint: Label = _view.get_node("MenuHint")
	_check(not hint.visible, "기본 빌드에는 개발용 조작 문구를 숨긴다")
	hint.show()
	var help: Label = hint.get_node("Help")
	var module: Control = _view._module_call.scene
	var copy := hint.tooltip_text
	await _move_mouse(Vector2(460, 40))
	_check(help.visible and help.text == copy and not copy.is_empty(), "감사 위치에서 제한 설명 표시")
	var menu: Control = _view.get_node("Dialogue/PlaybackControls")
	_check(help.get_global_rect().end.y <= menu.get_global_rect().position.y, "메뉴 위에 설명을 표시한다")
	_check(module.has_focus(), "마우스 안내가 조사 초점을 뺏지 않는다")
	await _key(KEY_TAB)
	await _key(KEY_ESCAPE)
	await _key(KEY_TAB)
	_check(_view.get_node(MENU + "Rewind").has_focus(), "설명 중에도 Tab은 되감기로 간다")
	await _key(KEY_ESCAPE)
	_check(module.has_focus(), "설명 중에도 Esc는 조사로 돌아간다")
	hint.tooltip_text += " 조사 결과를 확인한 뒤 원래 선택 위치에서 플레이를 이어갈 수 있습니다."
	await process_frame
	await process_frame
	var font := help.get_theme_font(&"font")
	var font_size := help.get_theme_font_size(&"font_size")
	var width := font.get_string_size(help.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_check(help.text == hint.tooltip_text and width <= help.size.x, "긴 제한 설명이 폭 안에 들어온다")
	hint.tooltip_text = copy
	_view._show_save_message("시험 저장 안내")
	await process_frame
	await process_frame
	_check(not help.visible, "저장 알림을 가리지 않는다")
	_view._show_save_message("")
	await process_frame
	await process_frame
	_check(help.visible, "알림이 끝나면 설명이 돌아온다")
	await _move_mouse(Vector2(460, 200))
	_check(not help.visible, "포인터가 벗어나면 설명을 숨긴다")
	hint.hide()


func _move_mouse(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	await process_frame
	await process_frame


func _duel() -> void:
	await _module("시험대련")
	await _key(KEY_ESCAPE)
	await _tab_to(_view.get_node(MENU + "OpenSlots"))
	await _key(KEY_ENTER)
	var slots: Window = _view.get_node("Slots")
	_check(slots.get_node(ROW + "Load").has_focus(), "저장 금지 중에는 불러오기에 둔다")
	await _key(KEY_ESCAPE)
	_check(not slots.visible and root.gui_get_focus_owner() == null, "다음 키는 비무가 받는다")
	await _key(KEY_DOWN)
	await _key(KEY_RIGHT)
	_check(_view._module_call.scene._choice == [0, 1], "슬롯을 닫자마자 방향키로 심법 선택")
	await _key(KEY_LEFT)
	await _key(KEY_T)
	for i in 8:
		await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)
	await _tab_to(_view.get_node(MENU + "OpenBacklog"))
	# 글꼴에 관계없이 목록이 한 화면보다 길도록 한다.
	_view.get_node("Backlog").anchor_bottom = 0.55
	await _key(KEY_ENTER)
	var scroll: ScrollContainer = _view.get_node("Backlog/Layout/Scroll")
	await process_frame
	var latest := scroll.scroll_vertical
	_check(latest > 0, "최근 대사부터 읽는다")
	await _key(KEY_UP)
	_check(scroll.scroll_vertical < latest, "위 키로 앞선 대사를 더 읽는다")
	await _key(KEY_DOWN)
	_check(scroll.scroll_vertical == latest, "아래 키로 최근 대사까지 돌아온다")
	for _step in 32:
		if scroll.scroll_vertical == 0:
			break
		await _key(KEY_UP)
	_check(scroll.scroll_vertical == 0, "위 키로 처음까지 돌아온다")
	await _key(KEY_ESCAPE)
	_check(_view.get_node(MENU + "OpenBacklog").has_focus(), "기록을 닫으면 대사 기록에 돌아온다")
	await _key(KEY_ESCAPE)
	var copied: Array[String] = []
	_view._ending._copy_text = func(text: String) -> bool:
		copied.append(text)
		return true
	await _line("시연_비무패배")
	var row := _view.get_node("Dialogue/Ending/Layout/Row")
	_check(row.get_node("Copy").has_focus() and copied.is_empty(), "엔딩에서 복사 버튼이 새 입력을 기다린다")
	await _key(KEY_ENTER)
	_check(copied == [row.get_node("Code").text], "Enter로 현재 엔딩 코드를 한 번 복사한다")


func _to_title() -> void:
	var button: Button = _view.get_node(MENU + "ReturnToTitle")
	await _key(KEY_ESCAPE)
	await _tab_to(button)
	_check(button.has_focus(), "엔딩에서 타이틀로 이동할 수 있다")
	await _key(KEY_ENTER)
	_check(_view._confirm.visible, "시스템 메뉴의 타이틀 복귀로 확인창을 연다")
	await _key(KEY_ESCAPE)
	_check(not _view._confirm.visible and button.has_focus(), "복귀를 취소하면 타이틀로 버튼에 머문다")
	# 수정 시각의 초 단위가 겹치지 않게 한 뒤 복귀 자동 저장을 만든다.
	await create_timer(1.1, true, false, true).timeout
	await _key(KEY_ENTER)
	await _key(KEY_TAB)
	await _key(KEY_ENTER)
	await _until(func() -> bool: return _title.get_node("Menu/Buttons/Resume").has_focus(), "타이틀")


func _continue() -> void:
	await _key(KEY_DOWN)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	var slots: Window = _title.get_node("Slots")
	_check(slots.get_node("Margin/Layout/Auto/Load").has_focus(), "최신 자동 슬롯에 초점을 둔다")
	await _key(KEY_RIGHT)
	_check(slots.get_node(ROW + "Load").has_focus(), "빈 슬롯과 숨긴 저장 버튼을 건너뛰어 1번에 초점을 둔다")
	await _key(KEY_ENTER)
	_view = _title.get_node("DialogueView")
	_check(_view.get_node("Dialogue")._choices.get_child(0).has_focus(), "선택을 불러온다")


func _river() -> void:
	await _focus_choice("시연_선택")
	await _key(KEY_ENTER)
	await _fork(3)
	var route := ["객잔", "수련", "사건", "결전"]
	for i in route.size():
		await _module("강호%d층" % (i + 1))
		if i == 1 or i == 2:
			await _key(KEY_RIGHT)
			await _key(KEY_TAB)
			await _key(KEY_ESCAPE)
			await _key(KEY_ESCAPE)
			_check(_view._module_call.scene.has_focus(), "강호 지도에서 포커스를 되찾는다")
		await _key(KEY_ENTER)
		await _line("강호시연_" + route[i])
		if route[i] == "사건":
			await _investigate_pavilion()
	await _key(KEY_ENTER)
	_check(
		_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "시연강호결전",
		"강호 지도 마지막까지 키보드로 진행한다"
	)


func _investigate_pavilion() -> void:
	await _line("강호시연_누각")
	for id: String in ["문고리", "문틈"]:
		await _module("시연누각조사")
		var investigation: Control = _view._module_call.scene
		if id == "문틈":
			await _key(KEY_RIGHT)
		_check(investigation.has_focus() and investigation.get_focus_id() == id, "조사 대상 " + id)
		await _key(KEY_ENTER)
		var line := "강호시연_" + id
		var body: Label = _view.get_node("Dialogue/Line/Margin/Text/Body")
		_check(_view.get_node(ADVANCE).has_focus() and body.text == _view.tr(line), "조사 대사 " + line)
		await _key(KEY_ENTER)
	await _until(func() -> bool: return _view.get_node("Dialogue/Options").visible, "결전 준비")
	var choices: Control = _view.get_node("Dialogue")._choices
	_check(choices.get_child(0).has_focus(), "조사 뒤 첫 대응에 포커스")
	await _key(KEY_DOWN)
	_check(choices.get_child(1).has_focus(), "반격 선택지에 포커스")
	await _key(KEY_ENTER)
