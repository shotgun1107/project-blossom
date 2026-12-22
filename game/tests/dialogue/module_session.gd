extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const DialoguePanel = preload("res://scenes/dialogue/panel.gd")
const Stub = preload("res://tests/dialogue/fixtures/module_session/stub.gd")
const StubScene = preload("res://tests/dialogue/fixtures/module_session/stub.tscn")
const RETURNED := {"호감": 1, "발견": true}

var _failures := 0
var _directory: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	_directory = parent.path_join("module-session-%d" % OS.get_process_id())
	await _return_once()
	await _reject_result()
	await _restore("되감기")
	await _restore("불러오기")
	for method: String in ["타이틀", "분리", "교체", "삭제", "모듈만 닫기"]:
		await _leave(method)
	await _synchronous_result()
	DirAccess.remove_absolute(_directory.path_join("1.json"))
	DirAccess.remove_absolute(_directory)
	if _failures == 0:
		print("플레이 세션 검사 통과")
	quit(0 if _failures == 0 else 1)


func _return_once() -> void:
	var view := _start()
	var panel: DialoguePanel = view.get_node("Dialogue")
	view.playback_settings.auto_advance = true
	panel._skip.set_pressed_no_signal(true)
	view._save_slot(1)
	var before := FileAccess.get_file_as_bytes(_directory.path_join("1.json"))
	_check(not before.is_empty(), "모듈 진입 전 슬롯을 저장한다")
	panel._on_advance()
	var stub := _stub(view)
	if stub != null:
		_check(stub.initial_args == {"층": 2, "즉시": false, "타이머": false}, "등록 씬을 띄워 인자 사본을 전달한다")
		var original: Dictionary = view._program["scenes"]["시작"][1]["값"]["인자"]
		_check(is_same(original["층"], 2.0), "씬에서 인자를 수정해도 실행 대본은 보존한다")
		_check(
			(
				not panel._skip.button_pressed
				and not view.playback_settings.auto_advance
				and not panel.is_processing()
			),
			"모듈에 진입하면 스킵과 자동 타이머가 모두 멈춘다"
		)
		panel._on_advance()
		panel._process(20.0)
		_check(view._history.current["cursor"]["index"] == 0, "대사 입력과 타이머가 모듈을 진행하지 않는다")
		_save_blocked(view)
		_check(
			before == FileAccess.get_file_as_bytes(_directory.path_join("1.json")), "저장 거절 시 슬롯 보존"
		)
		var bundle := Stub.SUCCESS.duplicate()
		stub.tree_exiting.connect(stub.emit_late)
		stub.finished.emit(bundle)
		bundle.clear()
		stub.finished.emit({"점수": 0, "발견": false})
		await process_frame
		var after: Dictionary = view._history.current
		_check(
			after["state"] == RETURNED and after["cursor"]["index"] == 2,
			"같은 호출의 결과를 전부 한 번만 적용하고 다음 대사를 표시한다"
		)
		_check(
			view.playback_settings.auto_advance and not panel._skip.button_pressed,
			"이전의 자동 진행만 재개한다"
		)
		_check(not is_instance_valid(stub), "성공한 씬을 닫는다")
		panel._process(view.playback_settings.auto_delay)
		_check(
			view.status.text == "엔딩" and view._history.current["event"]["값"] == "끝",
			"재개한 타이머가 다음 대사를 넘긴다"
		)
	view.free()


func _reject_result() -> void:
	var view := _start(10)
	view.get_node("Dialogue")._on_advance()
	var stub := _stub(view)
	if stub != null:
		var previous := view._history.current.duplicate(true)
		stub.finished.emit(Stub.SUCCESS)
		stub.finished.emit({"점수": 0, "발견": false})
		await process_frame
		_check("범위" in view.status.text, "실행기의 결과 거절 원인을 알린다")
		_check(
			view._history.current == previous and view._module_call != null,
			"묶음의 일부도 반영하지 않으며 같은 호출의 두 번째 응답을 버린다"
		)
		_save_blocked(view)
		_check(view.rewind() and view.status.text.is_empty(), "오류 뒤 되감으면 호출과 오류 표시를 지운다")
	view.free()
	await process_frame


func _restore(method: String) -> void:
	var view := _start()
	var intro := view._history.current.duplicate(true)
	view._save_slot(1)
	view.playback_settings.auto_advance = true
	var panel: DialoguePanel = view.get_node("Dialogue")
	panel._on_advance()
	var stub := _stub(view)
	if stub != null:
		if method == "되감기":
			_check(view.rewind(), "모듈 안에서 직전 대사까지 되감는다")
		else:
			view._load_slot(1)
		stub.emit_late()
		_check(
			(
				stub.turn.cancellations == 1
				and view._module_call == null
				and view._history.current == intro
			),
			method + " 뒤 cancel의 동기 신호와 늦은 신호가 상태를 진행시키지 않는다"
		)
		_check(
			not view.playback_settings.auto_advance and not panel._skip.button_pressed,
			method + " 뒤 두 모드가 꺼진다"
		)
		await process_frame
		panel._on_advance()
		var next := _stub(view)
		if next != null:
			next.save_allowed_changed.emit(true)
			_save_blocked(view)
			next.finished.emit(Stub.SUCCESS)
			await process_frame
			_check(
				(
					view._history.current["state"] == RETURNED
					and not view.playback_settings.auto_advance
				),
				"다시 진입한 새 호출만 끝날 수 있고 꺼져 있던 자동 진행은 재개하지 않는다"
			)
	view.free()
	await process_frame


func _leave(method: String) -> void:
	var clues_path := _directory.path_join("clues.json")
	var view := _start(0, false, clues_path)
	var history := view._history
	var before := history.current.duplicate(true)
	view.get_node("Dialogue")._on_advance()
	var stub := _stub(view)
	if stub == null:
		view.free()
		return
	var turn := stub.turn
	_check(process_frame.is_connected(turn.on_frame), "모듈이 프레임과 턴 타이머를 연결한다")
	match method:
		"교체":
			current_scene = view
			if change_scene_to_packed(StubScene) == OK:
				await scene_changed
			else:
				_check(false, "시험 씬을 교체할 수 있어야 한다")
		"삭제":
			stub.emit_late()
			view.queue_free()
		"분리":
			root.remove_child(view)
			stub.emit_late()
		"타이틀":
			view._return_to_title()
			stub.emit_late()
		"모듈만 닫기":
			stub.get_parent().remove_child(stub)
	await create_timer(Stub.TURN_DELAY + 0.05).timeout
	_check(turn.cancellations == 1 and turn.cleanups == 1, method + " 때 정리까지 한 번 마친다")
	_check(not process_frame.is_connected(turn.on_frame), method + " 뒤 프레임 연결을 해제한다")
	_check(turn.timeouts == 0, method + " 뒤 만료 시각에도 옛 타이머가 실행되지 않는다")
	if process_frame.is_connected(turn.on_frame):
		process_frame.disconnect(turn.on_frame)
	if method == "교체" and current_scene != null:
		unload_current_scene()
	if method == "모듈만 닫기":
		_check("결과 없이" in view.status.text, "뷰가 남아 있으면 중단 원인을 표시한다")
	_check(history.current == before and history.previous.is_empty(), method + " 때 커서·상태·이력 보존")
	_check(not FileAccess.file_exists(clues_path), method + " 중 늦은 응답이 단서 파일을 쓰지 않는다")
	if FileAccess.file_exists(clues_path):
		DirAccess.remove_absolute(clues_path)
	if is_instance_valid(view):
		view.free()


func _synchronous_result() -> void:
	var view := _start(0, true)
	view.get_node("Dialogue")._on_advance()
	await process_frame
	_check(
		view._module_call == null and view._history.current["state"] == RETURNED,
		"start 안의 즉시 반환을 놓치지 않고 중복도 버린다"
	)
	view.free()


func _start(score := 0, immediate := false, clues_path := "") -> View:
	var view: View = ViewScene.instantiate()
	view.autostart = false
	view.slots_path = _directory
	view.clues_path = clues_path
	view.playback_settings.instant_text = true
	root.add_child(view)
	var module := {
		"씬": StubScene.resource_path,
		"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
		"결과": [Stub.SUCCESS, {"점수": 0, "발견": false}],
	}
	var request := {
		"모듈": "시험",
		"인자": {"층": 2.0, "즉시": immediate, "타이머": not clues_path.is_empty()},
		"받기": {"점수": {"더함": "호감"}, "발견": {"설정": "발견"}},
	}
	var commands := [
		{"op": "대사", "인물": null, "글": "진입"},
		{"op": "플레이", "값": request},
		{"op": "대사", "인물": null, "글": "복귀"},
		{"op": "엔딩", "값": "끝"},
	]
	var variables := {
		"호감": {"타입": "정수", "최소": 0, "최대": 10, "기본값": score},
		"발견": {"타입": "논리", "기본값": false},
	}
	var program := {
		"entry": "시작",
		"characters": {},
		"assets": {},
		"variables": variables,
		"modules": {"시험": module},
		"scenes": {"시작": commands},
	}
	if not clues_path.is_empty():
		program["clues"] = {"표식": {}}
		commands.insert(2, {"op": "단서획득", "값": "표식"})
	view.play(program, "module-session-test")
	return view


func _stub(view: View) -> Stub:
	var stub := view.get_node_or_null("ModuleHost/ModuleStub") as Stub
	_check(stub != null, "등록된 대역 씬이 현재 호출에 붙는다")
	return stub


func _save_blocked(view: View) -> void:
	view._save_slot(1)
	var message: Label = view.get_node("Slots/Margin/Layout/Message")
	_check("모듈 진행 중" in message.text, "save_allowed_changed(true) 뒤에도 이유와 함께 저장 거절")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
