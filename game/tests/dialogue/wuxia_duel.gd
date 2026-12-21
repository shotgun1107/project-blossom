extends SceneTree

const Controls = preload("res://tests/dialogue/module_save_controls.gd")

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Duel = preload("res://scenes/dialogue/modules/duel/duel.gd")

var _view: View
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var data := View.SlotRestore.read_program(View.PROGRAM_PATH)
	if not _check(not data.has("error"), "시연 대본을 읽는다"):
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var directory := parent.path_join("duel-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.slots_path = directory
	root.add_child(_view)
	# 실제 컴파일한 대본에서 비무 장면부터 입력한다.
	data.program.entry = "시연비무"
	_view.play(data.program, data.hash)
	if _check(_view._module_call != null, "시연비무가 등록한 씬을 연다"):
		await _exercise(directory.path_join("1.json"))
	_view.free()
	if DirAccess.dir_exists_absolute(directory):
		_check(DirAccess.remove_absolute(directory.path_join("1.json")) == OK, "시험 슬롯을 지운다")
		_check(DirAccess.remove_absolute(directory) == OK, "시험 폴더를 지운다")
	if not _failed:
		print("비무 시연의 승패·저장·타이밍 검사 통과")
	quit(1 if _failed else 0)


func _exercise(path: String) -> void:
	var duel: Duel = _view._module_call.scene
	_check(Controls.matches(_view, false), "모듈 입력 중 빠른 버튼을 숨긴다")
	_check(Controls.rejects_save(_view, "플레이 모듈"), "저장 불가 단계에서 F5로 거절 이유를 알린다")
	var entry := duel.snapshot()
	var allowed: Array[bool] = []
	duel.save_allowed_changed.connect(func(value: bool) -> void: allowed.append(value))
	_check(not duel.can_save() and not _view._write_slot(1).is_empty(), "첫 패 선택 중에는 저장하지 않는다")
	_tap(KEY_ENTER)
	var point := duel.snapshot()
	if not _check(allowed == [true] and _view._write_slot(1).is_empty(), "첫 합을 마치고 저장한다"):
		return
	_check(Controls.checks_quick_keys(_view), "저장 가능 단계에서 F5는 슬롯을 보존하고 F9 확인 취소는 호출을 유지한다")
	var before := FileAccess.get_file_as_bytes(path)
	var invalid := point.duplicate(true)
	invalid["기록"][0]["초식"] = "되치기"
	_check(not duel.restore(entry["인자"], invalid) and duel.snapshot() == point, "첫 손에 없는 패는 거절한다")
	if not _timing_cases(path, before):
		return
	_check(allowed == [true, false, true, false], "선택·정산·복원에 따른 저장 허가 변경만 알린다")
	await _without_timing(entry)


func _timing_cases(path: String, before: PackedByteArray) -> bool:
	for ms in [399, 400, 649, 650, 800]:
		var duel: Duel = _view._module_call.scene
		_tap(KEY_ENTER)
		_tap(KEY_ENTER)
		if not _check(
			not duel.can_save() and not _view._write_slot(1).is_empty(), "쳐내기 중 저장을 거절한다"
		):
			return false
		_check(
			not before.is_empty() and before == FileAccess.get_file_as_bytes(path), "슬롯 바이트를 보존한다"
		)
		var slots: Window = _view.get_node("Slots")
		slots.open()
		duel._process(Duel.TIMEOUT)
		slots.hide()
		duel._process(ms / 1000.0)
		if ms == 649:
			_click(Duel.STRIP.get_center())
		elif ms < 800:
			_tap(KEY_ENTER)
		var bonus := 2 if ms in [400, 649] else 0
		if not _check(
			duel.can_save() and duel.snapshot()["기록"][1]["보정"] == bonus, "창을 닫고 %dms 판정" % ms
		):
			return false
		if not _check(_view._restore_slot(1).is_empty(), "두 번째 합 직전으로 복원한다"):
			return false
	return true


func _without_timing(entry: Dictionary) -> void:
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	var old: Duel = _view._module_call.scene
	if not _check(_view._restore_slot(1).is_empty(), "쳐내기 도중 이전 슬롯을 불러온다"):
		return
	old._process(Duel.TIMEOUT)
	_check(not old.can_save() and not old.is_processing(), "취소된 판정은 다시 저장을 열지 않는다")
	_tap(KEY_T)
	if not _check(_view._restore_slot(1).is_empty(), "켜짐 상태에서 저장한 슬롯을 불러온다"):
		return
	var duel: Duel = _view._module_call.scene
	_tap(KEY_ENTER)
	_check(not duel.can_save() and not _view._write_slot(1).is_empty(), "꺼도 패를 고르는 동안에는 저장을 막는다")
	_click(duel._card_rect(3).get_center())
	_click(Duel.CONFIRM.get_center())
	if not _check(
		duel.can_save() and duel.snapshot()["기록"][1] == {"초식": "흘림", "심법": "축기", "보정": 1},
		"현재 끄기 설정으로 강공을 기다리지 않고 정산한다"
	):
		return
	if not _check(
		_view._write_slot(1).is_empty() and _view._restore_slot(1).is_empty(), "축기 직후 복원한다"
	):
		return
	duel = _view._module_call.scene
	var results: Array[Dictionary] = []
	duel.finished.connect(func(row: Dictionary) -> void: results.append(row))
	_tap(KEY_ENTER)
	_tap(KEY_DOWN)
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	_check(duel._phase == Duel.Phase.RESULT and results.is_empty(), "최종 합을 표시하고 새 입력을 기다린다")
	_tap(KEY_ENTER)
	await process_frame
	if not _check(results == [{"판정": "승리"}] and _at_result("승리"), "되치기와 집중에 축기를 더해 승리 한 번만 반환한다"):
		return
	_check(Controls.matches(_view, true), "대사로 돌아오면 빠른 버튼을 다시 표시한다")
	if not _check(_view.rewind() and _view._module_call.scene.snapshot() == entry, "첫 패로 되감는다"):
		return
	for i in 7:
		_tap(KEY_ENTER)
	duel = _view._module_call.scene
	_check(
		duel._phase == Duel.Phase.RESULT and duel._result_text() == "패배 · 양쪽 체력이 0",
		"동시 0이 패배인 이유를 표시한다"
	)
	_click(Duel.CONFIRM.get_center())
	await process_frame
	_check(_at_result("패배"), "쳐내기를 끈 채 네 합 모두 첫 패를 내면 동시 0으로 패배한다")


func _at_result(result: String) -> bool:
	var point := _view._history.current
	return point["state"]["강호.판정"] == result and point["event"]["글"] == "시연_비무" + result


func _tap(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event, true)


func _check(ok: bool, message: String) -> bool:
	if not ok:
		_failed = true
		push_error(message)
	return ok
