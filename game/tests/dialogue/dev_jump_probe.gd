extends Node

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const PROGRAM := {
	"entry": "출발",
	"characters": {},
	"variables":
	{
		"횟수": {"타입": "정수", "최소": 0, "최대": 3, "기본값": 1},
		"승리": {"타입": "논리", "기본값": false},
		"방향": {"타입": "문자열열거", "허용값": ["좌", "우"], "기본값": "좌"},
	},
	"clues":
	{
		"표식": {"타입": "논리", "기본값": false},
		"지도": {"타입": "논리", "기본값": false},
	},
	"modules": {"시험": {"대사조각": ["조각"]}},
	"scenes":
	{
		"출발":
		[
			{"op": "선택", "값": [{"글": "기본"}, {"글": "추가", "조건": ["==", "단서.표식", true]}]},
			{"op": "엔딩", "값": "끝"},
		],
		"목표":
		[
			{"op": "단서획득", "값": "지도"},
			{"op": "복귀점", "값": "시험"},
			{"op": "대사", "인물": null, "글": "도착"},
			{"op": "엔딩", "값": "끝"},
		],
		"조각": [{"op": "대사", "인물": null, "글": "안내"}],
		"확인":
		[
			{"op": "선택", "값": [{"글": "통과", "조건": ["==", "단서.표식", true]}]},
			{"op": "엔딩", "값": "끝"},
		],
	},
}

var _failures := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := ViewScene.instantiate() as View
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var dir := parent.path_join("dev-jump-%d" % Time.get_ticks_usec())
	view.autostart = false
	view.slots_path = dir.path_join("saves")
	view.clues_path = dir.path_join("clues.json")
	view.read_path = dir.path_join("read.json")
	add_child(view)
	view.play(PROGRAM, JSON.stringify(PROGRAM).sha256_text())
	view.autosave_enabled = true
	await get_tree().process_frame
	_key(KEY_F12)
	var panel := view.get_node_or_null("DevJump")
	if OS.is_debug_build():
		_check(panel != null and panel.visible, "F12로 패널 열기")
		if panel != null:
			await _exercise(view, panel)
	else:
		_check(panel == null and view._slots_available(), "릴리스에는 패널과 단축키가 없다")
		_check(not ResourceLoader.has_cached("res://scenes/dev/jump.gd"), "릴리스에서는 패널 코드를 로드하지 않음")
		_check(view._history.current.cursor.scene == "출발", "릴리스에서 위치 유지")
	_check(not DirAccess.dir_exists_absolute(dir), "일반 저장·단서·읽음·복귀점 파일을 만들지 않음")
	view.free()
	if OS.is_debug_build():
		await _after_slot_confirmation(dir)
		await _story_routes()
	if not _failures:
		print("개발 이동 검사 통과 · debug=", OS.is_debug_build())
	get_tree().quit(0 if not _failures else 1)


func _story_routes() -> void:
	var view := ViewScene.instantiate() as View
	add_child(view)
	await get_tree().process_frame
	var panel := view.get_node("DevJump")
	var scenes: OptionButton = panel._scenes
	var routes := {
		"시작": "시험_시작",
		"안내길": "시험_안내길",
		"혼잣길": "시험_혼잣길",
		"시연무대": "시연_무대인사",
	}
	for scene: String in routes:
		_key(KEY_F12)
		_check(panel.visible, "본편에서 F12 열기")
		for index in range(1, scenes.item_count):
			if scenes.get_item_text(index) == scene:
				scenes.select(index)
				break
		panel._apply()
		# 시연무대의 전환 연출이 끝나야 첫 대기점이 생긴다.
		var deadline := Time.get_ticks_msec() + 4000
		while view._history.current.is_empty() and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		_check(
			not panel.visible and view._history.current.get("event", {}).get("글") == routes[scene],
			"개발 이동 첫 대사 · " + scene
		)
	view.free()
	await get_tree().create_timer(0.3).timeout  # 오디오 스레드가 시연 음악을 해제할 때까지 기다린다.


func _exercise(view: View, panel: Node) -> void:
	_check(panel._location.text.begins_with("출발:1"), "복사할 현재 위치")
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		panel._copy_location()
		_check(panel._location.get_selected_text() == panel._location.text, "클립보드가 없으면 위치 선택")
	var scenes: OptionButton = panel._scenes
	_check(scenes.item_count == 4 and scenes.get_item_text(1) == "목표", "조각 제외, 장면 정렬")
	panel._editors["승리"].button_pressed = true
	_key(KEY_F12)
	_check(not panel.visible and view._slots_available(), "취소하면 저장 유지")
	_key(KEY_F12)
	_check(not panel._editors["승리"].button_pressed, "취소한 값은 반영되지 않음")
	panel._editors["횟수"].text = "4"
	panel._apply()
	_check(panel.visible and view._slots_available(), "범위 밖 정수는 적용하지 않음")
	panel._editors["횟수"].text = "3"
	panel._editors["승리"].button_pressed = true
	panel._editors["방향"].select(1)
	panel._clues["표식"].button_pressed = true
	panel._apply()
	_check(not panel.visible, "상태 변경 완료")
	var edited := {"횟수": 3, "승리": true, "방향": "우"}
	_check(view._history.current.state == edited, "세 종류의 상태를 반영")
	_check(view._history.current.event.options == ["기본", "추가"], "선택지 즉시 갱신")
	_check(not view._slots_available() and not view.autosave_enabled, "저장 차단")
	_key(KEY_F12)
	panel._clues["표식"].button_pressed = false
	scenes.select(1)
	panel._apply()
	await get_tree().process_frame
	_check(view._history.current.cursor == {"scene": "목표", "index": 2}, "장면 첫 명령부터 실행")
	_check(view._history.current.state == edited and view._clues == {"지도": true}, "단서 해제와 획득")
	_check(view._history.previous.is_empty(), "이전 장면 이력 제거")
	_check(view._history.current.current_checkpoint == "시험", "개발 전용 복귀점")
	var digest: String = view._history.current.checkpoint_refs["시험"]
	_check(view._slot_store.load_checkpoint("시험", digest).has("history"), "메모리 복귀점 읽기")
	view._read_history.confirm("도착")
	view._save_slot(1)
	_key(KEY_F5)
	_key(KEY_F12)
	scenes.select(2)
	panel._apply()
	await get_tree().process_frame
	_check(view._history.current.cursor.scene == "출발", "대사 대기 중 재이동")
	_check(view._history.current.event.options == ["기본"], "단서 해제 반영")
	_key(KEY_F12)
	scenes.select(3)
	panel._apply()
	_check(view._history.current.is_empty() and not view.status.text.is_empty(), "진입 조건 실패 표시")
	_key(KEY_F12)
	_check(panel.visible and panel._editors["횟수"].text == "3", "실패한 이동을 다시 편집")
	panel._clues["표식"].button_pressed = true
	panel._apply()
	_check(view._history.current.event.options == ["통과"], "조건 수정 뒤 재시도")
	view._return_to_title()


func _after_slot_confirmation(dir: String) -> void:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.slots_path = dir
	view.read_path = dir.path_join("read.json")
	add_child(view)
	var program := PROGRAM.duplicate(true)
	program.scenes["출발"] = [
		{"op": "대사", "인물": null, "글": "저장"},
		{"op": "대사", "인물": null, "글": "진행"},
		{"op": "엔딩", "값": "끝"},
	]
	view.playback_settings.instant_text = true
	view.play(program, JSON.stringify(program).sha256_text())
	await get_tree().process_frame
	var panel := view.get_node("DevJump")
	var slots: Window = view.get_node("Slots")
	slots.open()
	slots.get_node("Margin/Layout/Slot1/Save").pressed.emit()
	slots.hide()
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	_check(view._history.current.event["글"] == "진행", "저장 뒤 다음 대사로 진행")

	for answer: String in ["No", "Yes"]:
		slots.open()
		slots.get_node("Margin/Layout/Slot1/Load").pressed.emit()
		_check(view._confirm.visible and view._confirm.get_parent() == slots, "슬롯 위에 불러오기 확인")
		_key(KEY_F12)
		_check(not panel.visible, "확인 중에는 패널 차단")
		view._confirm.get_node("Layout/Buttons/" + answer).pressed.emit()
		if answer == "No":
			_check(slots.visible, "취소하면 슬롯 창 유지")
			slots.get_node("Margin/Layout/Close").pressed.emit()
		await get_tree().process_frame
		var expected := "진행" if answer == "No" else "저장"
		_check(not slots.visible and view._history.current.event["글"] == expected, "불러오기 " + answer)
		_key(KEY_F12)
		_check(panel.visible, "불러오기 확인 뒤 F12 열기 · " + answer)
		if panel.visible:
			_check(panel._point.event["글"] == expected, "패널이 현재 대사를 편집 · " + answer)
			_key(KEY_F12)
	view.free()
	for file in ["1.json", "read.json"]:
		_check(DirAccess.remove_absolute(dir.path_join(file)) == OK, "시험 파일 정리")
	_check(DirAccess.remove_absolute(dir) == OK, "시험 폴더 정리")


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)
