extends SceneTree

const Controls = preload("res://tests/dialogue/module_save_controls.gd")

const Duel = preload("res://scenes/dialogue/modules/duel/duel.gd")
const MapScene = preload("res://scenes/dialogue/modules/wuxia_map/map.gd")
const Search = preload("res://dialogue/search.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")

var _view: View
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var data := View.SlotRestore.read_program(View.PROGRAM_PATH)
	if not _check(not data.has("error"), "실행 대본을 읽는다"):
		quit(1)
		return
	var report := Search.explore_pack(data.program)
	_check(report.ok and report.complete, "전체 분기 검사 통과: %s" % [report.diagnostics])
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var directory := parent.path_join(
		"wuxia-map-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	data.program.entry = "시연강호1층"
	for second in ["인연", "수련"]:
		for third in ["비무", "사건"]:
			_view = ViewScene.instantiate()
			_view.autostart = false
			_view.playback_settings.instant_text = true
			_view.slots_path = directory
			root.add_child(_view)
			_view.play(data.program, data.hash)
			await _route(["객잔", second, third, "결전"])
			_view.free()
	for seen: bool in [false, true]:
		await _encounter(data.program.duplicate(true), directory, seen)
		_view.free()
	if DirAccess.dir_exists_absolute(directory):
		_check(DirAccess.remove_absolute(directory.path_join("1.json")) == OK, "시험 슬롯을 지운다")
		var checkpoints := directory.path_join("checkpoints")
		if DirAccess.dir_exists_absolute(checkpoints):
			for file: String in DirAccess.get_files_at(checkpoints):
				_check(DirAccess.remove_absolute(checkpoints.path_join(file)) == OK, "복귀점을 지운다")
			_check(DirAccess.remove_absolute(checkpoints) == OK, "복귀점 폴더를 지운다")
		_check(DirAccess.remove_absolute(directory) == OK, "시험 폴더를 지운다")
	if not _failed:
		print("강호 지도 네 경로와 저장·복원·되감기 검사 통과")
	quit(1 if _failed else 0)


func _route(route: Array) -> void:
	var train: bool = route[1] == "수련"
	var investigate: bool = route[2] == "사건"
	for i in route.size():
		if not _check(_view._module_call != null, "다음 층을 부른다: %d" % (i + 1)):
			return
		var scene: MapScene = _view._module_call.scene
		_check(Controls.matches(_view, false), "모듈 입력 중 빠른 버튼을 숨긴다")
		_check(Controls.checks_quick_keys(_view), "저장 가능 단계에서 F5는 슬롯을 보존하고 F9 확인 취소는 호출을 유지한다")
		var response := "미선택"
		if i == 3 and investigate:
			response = "반격" if train else "선공"
		_check_progress(scene, route.slice(0, i), response)
		if i == 3 and investigate and not train:
			_check(_view._write_slot(1).is_empty(), "선공을 고른 4층 지도를 저장한다")
		var index := int((i == 1 and train) or (i == 2 and investigate))
		var use_mouse := train == investigate
		if i == 1 and train and investigate:
			_save_and_load(scene)
			scene = _view._module_call.scene
		elif use_mouse:
			var move := InputEventMouseMotion.new()
			move.position = scene._node_rect(i, index).get_center()
			root.push_input(move, true)
		elif index == 1:
			_tap(KEY_DOWN)
		var expected := {"층": i + 1, "단계": "선택", "초점": route[i]}
		if not _check(scene.snapshot() == expected, "선택 대기: %s" % expected):
			return
		var results: Array[Dictionary] = []
		scene.finished.connect(func(row: Dictionary) -> void: results.append(row))
		# 지난 층과 앞으로 갈 층의 개요는 행선지 버튼이 아니다.
		for other in [0, 3]:
			if other != i:
				_click(scene._position(other, 0))
		if i == 1 or i == 2:
			_click(scene._candidate_rect(0).get_center(), scene._candidate_rect(1).get_center())
		_check(scene.can_save() and results.is_empty(), "같은 후보에서 누르고 놓아야 하며 이전 층·결전으로 건너뛸 수 없다")
		if use_mouse:
			var point := scene._node_rect(i, index) if train else scene._candidate_rect(index)
			_click(point.get_center())
		else:
			_tap(KEY_ENTER)
		_tap(KEY_ENTER)
		_check(results == [{"노드": route[i]}] and not scene.can_save(), "결과는 한 번만 반환한다")
		_check(Controls.rejects_save(_view, "플레이 모듈"), "저장 불가 단계에서 F5로 거절 이유를 알린다")
		await process_frame
		var current := _view._history.current
		if not _check(current.event.get("글") == "강호시연_" + route[i], "고른 노드 대본을 연다"):
			return
		_check(Controls.matches(_view, true), "대사로 돌아오면 빠른 버튼을 다시 표시한다")
		for previous in i + 1:
			_check(current.state["강호.층%d" % (previous + 1)] == route[previous], "층별 선택을 유지한다")
		if i == 3 and investigate and not train:
			if not _check(_view.rewind(), "결전에서 4층 지도 진입으로 되감는다"):
				return
			_check_progress(_view._module_call.scene, route.slice(0, i), response)
			_tap(KEY_ENTER)
			await process_frame
		if i == 2 and investigate:
			if not _check(_view.rewind(), "사건에서 되감는다"):
				return
			_check(
				_view._module_call.scene.snapshot()["초점"] == "비무" and _view._clues.has("시연강호흔적"),
				"3층 첫 후보로 돌아가도 단서는 남는다"
			)
			_check_progress(_view._module_call.scene, route.slice(0, i))
			_tap(KEY_RIGHT)
			_tap(KEY_ENTER)
			await process_frame
		_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
		if route[i] == "비무":
			await _duel(train)
		elif route[i] == "사건":
			await _prepare(train)
	if investigate and not train:
		await _regress_and_reload(route.slice(0, 3))
	_pick("강호시연_마침")
	_check(
		_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "시연강호결전",
		"네 곳을 지나 결전에 도착한다"
	)


func _check_progress(scene: MapScene, passed: Array, response := "미선택") -> void:
	var trail: Label = scene.get_node_or_null("Route/Trail")
	var preparation: Label = scene.get_node_or_null("Route/Response")
	if passed.is_empty():
		_check(trail == null, "아직 지난 곳이 없으면 경로를 표시하지 않는다")
	else:
		_check(
			trail != null and trail.text == "지나온 길  ·  " + " → ".join(passed),
			"지난 층의 노드만 차례로 표시한다: %s" % [passed]
		)
	if scene.snapshot()["층"] == 4:
		_check(preparation != null and preparation.text == "결전 준비  ·  " + response, response)
	else:
		_check(preparation == null, "결전 준비는 4층에서 표시한다")


func _regress_and_reload(passed: Array) -> void:
	_pick("강호시연_도전")
	for i in 3:
		_tap(KEY_ENTER)
	await process_frame
	_check(_view._history.current.state["강호.판정"] == "막힘", "선공은 첫 강공에 막힌다")
	await _read("강호시연_봉쇄")
	var state: Dictionary = _view._history.current.state
	_check(
		(
			state["강호.층2"] == passed[1]
			and state["강호.층3"] == passed[2]
			and state["강호.층4"] == "미선택"
			and state["강호.판정"] == "미결"
		),
		"봉쇄 뒤 지도와 판정은 3층 복귀점으로 돌아간다"
	)
	_check(state["강호.대응"] == "미선택", "회귀하면 직전에 고른 대응이 사라진다")
	_check(_view._clues.has("시연강공박자"), "회귀해도 강공의 박자는 기억한다")
	_pick("강호시연_반격")
	await process_frame
	if not _check(
		_view._module_call != null and _view._module_call.scene is MapScene, "회귀 후 4층으로 다시 간다"
	):
		return
	_check_progress(_view._module_call.scene, passed, "반격")
	await _win_showdown()
	var error := _view._restore_slot(1)
	if not _check(error.is_empty(), "회귀 전에 저장한 4층으로 복원한다: " + error):
		return
	_check_progress(_view._module_call.scene, passed, "선공")
	_tap(KEY_ENTER)
	await _read("강호시연_결전")


func _win_showdown() -> void:
	_tap(KEY_ENTER)
	await _read("강호시연_결전")
	_check(
		_view._history.current.event.options == ["강호시연_마침", "강호시연_도전"], "결전 진입 때는 대응을 다시 고르지 않는다"
	)
	_pick("강호시연_도전")
	var duel := _view._module_call.scene as Duel
	_check(duel.snapshot()["인자"]["간파"], "회귀 뒤 고른 반격을 결전에 넘긴다")
	if not duel.timing_enabled:
		_tap(KEY_T)
	for key in [KEY_ENTER, KEY_ENTER, KEY_DOWN, KEY_RIGHT, KEY_ENTER]:
		_tap(key)
	duel._process(0.45)
	_tap(KEY_ENTER)
	_check(duel.can_save() and duel.snapshot()["기록"][1]["보정"] == 2, "강공을 실제로 쳐낸다")
	for key in [KEY_ENTER, KEY_DOWN, KEY_RIGHT, KEY_ENTER, KEY_ENTER]:
		_tap(key)
	await _read("시연_비무승리")
	_check(
		_view.status.text == "엔딩" and _view._history.current["event"]["값"] == "시연비무승리",
		"실제 결전에서 승리 엔딩까지 간다"
	)


func _save_and_load(scene: MapScene) -> void:
	var settings := _view._system_settings
	var old: bool = settings.value("reduce_shake_flash")
	_check(settings.change("reduce_shake_flash", true), "동작 줄이기를 켠다")
	_tap(KEY_DOWN)
	_check_dial(scene, 1, "키보드")
	var move := InputEventMouseMotion.new()
	move.position = scene._candidate_rect(0).get_center()
	root.push_input(move, true)
	_check_dial(scene, 0, "마우스")
	_tap(KEY_RIGHT)
	var saved := scene.snapshot()
	_check(_view._write_slot(1).is_empty(), "둘째 후보에서 저장한다")
	_tap(KEY_RIGHT)
	var slots: Window = _view.get_node("Slots")
	slots.open()
	_view._load_slot(1, true)
	_view._confirm._finish(false)
	_tap(KEY_ENTER)
	_check(
		slots.visible and scene.can_save() and scene.snapshot()["초점"] == "인연",
		"확인만 닫아도 슬롯 창이 지도를 가린다"
	)
	_view._load_slot(1, true)
	_view._confirm._finish(true)
	var restored: MapScene = _view._module_call.scene
	_check(not scene.can_save() and restored.snapshot() == saved, "기존 입력을 취소하고 수련으로 복원한다")
	_check_progress(restored, ["객잔"])
	_check_dial(restored, 1, "두 번째 후보 복원")
	_check(settings.change("reduce_shake_flash", old), "동작 줄이기를 되돌린다")
	for patch: Dictionary in [{"초점": "비무"}, {"층": 1}, {"단계": "반환"}, {"층": 2.5}, {"추가": 0}]:
		var wrong := saved.merged(patch, true)
		_check(
			not restored.restore({"층": 2}, wrong) and restored.snapshot() == saved,
			"다른 층·단계·형식의 사본은 기존 진행을 보존하고 거절한다"
		)


func _tap(code: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = pressed
		root.push_input(key, true)


func _click(point: Vector2, release := Vector2.INF) -> void:
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.position = point if pressed or release == Vector2.INF else release
		button.pressed = pressed
		root.push_input(button, true)


func _check(ok: bool, message: String) -> bool:
	if not ok:
		_failed = true
		push_error(message)
	return ok


func _pick(key: String) -> void:
	for option: Button in _view.get_node("Dialogue/Options/Margin").get_child(0).get_children():
		if option.text == _view.tr(key):
			option.pressed.emit()
			return
	_check(false, "시연 선택지가 보인다: " + key)


func _duel(win: bool) -> void:
	if (_view._module_call.scene as Duel).timing_enabled:
		_tap(KEY_T)
	for i in 6:
		_tap(KEY_ENTER)
	if win:
		_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	await process_frame
	var result := "승리" if win else "패배"
	_check(_view._history.current.event.get("글") == "강호시연_" + result, "실제 대련의 후속 대사: " + result)
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _prepare(seen: bool) -> void:
	await _read("강호시연_누각")
	var investigation := _view._module_call
	_tap(KEY_ENTER)
	await _read("강호시연_문고리")
	await investigation.scene.area_checked
	await process_frame
	_tap(KEY_RIGHT)
	_tap(KEY_ENTER)
	await _read("강호시연_문틈")
	await investigation.completed
	await process_frame
	_check(_view._history.current.state["강호.누각조사완료"], "두 곳을 확인하고 대응을 고른다")
	var response := "반격" if seen else "선공"
	_pick("강호시연_" + response)
	await process_frame
	_check(_view._module_call.entry.state["강호.대응"] == response, "고른 대응을 다음 모듈로 넘긴다")


func _read(key: String) -> void:
	await process_frame
	var body: Label = _view.get_node("Dialogue/Line/Margin/Text/Body")
	_check(body.is_visible_in_tree() and body.text == _view.tr(key), "조사 대사 " + key)
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _encounter(program: Dictionary, directory: String, seen: bool) -> void:
	program.entry = "시연강호4층"
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.playback_settings.instant_text = true
	_view.slots_path = directory
	root.add_child(_view)
	# 이전 시연에서 발자국을 기억해도 누각 조사를 건너뛸 수 없다.
	_view.clues_path = directory.path_join("clues.json")
	var old := '{"clues":["시연강호흔적","시연수문방향","시연표식"],"version":1}'
	var clues := FileAccess.open(_view.clues_path, FileAccess.WRITE)
	_check(clues.store_string(old), "이전 시연의 단서 파일을 준비한다")
	clues.close()
	_view.play(program, JSON.stringify(program).sha256_text())
	_check(
		_view._clues.size() == 3 and _view._clues.has_all(["시연강호흔적", "시연수문방향", "시연표식"]),
		"기존 단서를 읽는다"
	)
	_check_progress(_view._module_call.scene, [])
	_tap(KEY_ENTER)
	await process_frame
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	_pick("강호시연_도전")
	_check(not _view._history.current.state["강호.누각조사완료"], "발자국만으로 조사를 마치지 않는다")
	await _prepare(seen)
	_check(FileAccess.get_file_as_string(_view.clues_path) == old, "조사로 기존 단서 파일을 바꾸지 않는다")
	var args: Dictionary = _view._module_call.entry.event["값"]["인자"]
	_check(args["상대"] == 2 and args["간파"] == seen, "선택한 대응에 맞는 결전 인자를 사용한다")
	if not (_view._module_call.scene as Duel).timing_enabled:
		_tap(KEY_T)
	_tap(KEY_ENTER)
	var reason := _view._write_slot(1)
	if reason.is_empty():
		reason = _view._restore_slot(1)
	if not _check(reason.is_empty(), "첫 합 뒤 복원: " + reason):
		return
	if seen:
		_nested_pause(directory.path_join("1.json"))
	var path := directory.path_join("1.json")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var point: Dictionary = saved.current.module.current
	point["다음합"] = 3
	point["기록"].append({"초식": "흘림", "심법": "호신", "보정": 0})
	var bytes := JSON.stringify(saved).to_utf8_buffer()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var live := _view._module_call
	var error := _view._restore_slot(1)
	if seen:
		if not _check(error.is_empty(), "간파한 결전에는 둘째 합도 가능하다: " + error):
			return
		_check(_view._module_call.scene.snapshot()["다음합"] == 3, "3합 예고 직전부터 시작한다")
	else:
		_check("현재 사본" in error and _view._module_call == live, "봉쇄 이후 사본은 진행을 보존하고 거절한다")
		_tap(KEY_ENTER)
		_check(not live.scene.can_save() and not live.scene.is_processing(), "봉쇄 예고 중에는 시계와 저장이 없다")
		_tap(KEY_ENTER)
		await process_frame
		_check(_view._history.current.state["강호.판정"] == "막힘", "첫 강공에서 봉쇄된다")
	_check(FileAccess.get_file_as_bytes(path) == bytes, "검증으로 슬롯을 바꾸지 않는다")
	_check(DirAccess.remove_absolute(_view.clues_path) == OK, "시험 단서 파일을 지운다")


func _nested_pause(path: String) -> void:
	var duel: Duel = _view._module_call.scene
	var before := FileAccess.get_file_as_bytes(path)
	var anchor := duel.snapshot()
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	duel._process(0.399)
	var slots: Window = _view.get_node("Slots")
	slots.open()
	_view._load_slot(1, true)
	duel._process(1.0)
	_view._confirm._finish(false)
	duel._process(1.0)
	_check(slots.visible and is_equal_approx(duel._elapsed, 0.399), "확인만 닫은 동안에는 399ms로 유지한다")
	slots.hide()
	duel._process(0.001)
	_tap(KEY_ENTER)
	_check(duel.can_save() and duel.snapshot()["기록"][1]["보정"] == 2, "마지막 창을 닫고 1ms 후 성공한다")
	_check(_view._restore_slot(1).is_empty(), "강공 직전으로 복원한다")
	duel = _view._module_call.scene
	_tap(KEY_ENTER)
	_tap(KEY_ENTER)
	duel._process(0.399)
	slots.open()
	_view._load_slot(1, true)
	_view._confirm._finish(true)
	duel._process(1.0)
	_check(
		(
			not duel.is_processing()
			and _view._module_call.scene.snapshot() == anchor
			and FileAccess.get_file_as_bytes(path) == before
		),
		"불러오기를 확정하면 이전 시계를 버린다"
	)


func _check_dial(scene: MapScene, index: int, source: String) -> void:
	var dial := scene._answers._dial
	_check(
		(
			dial.angles == Vector2(6, 30) * (1 if index else -1)
			and (dial._motion == null or not dial._motion.is_running())
		),
		source + "에서 동작을 줄이면 이동 후보 바늘이 즉시 멈춘다"
	)
