extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const DialoguePanel = preload("res://scenes/dialogue/panel.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const Playback = preload("res://dialogue/playback.gd")
const Stub = preload("res://tests/dialogue/fixtures/module_session/stub.gd")
const LinesStub = preload("res://tests/dialogue/fixtures/module_session/lines_stub.gd")
const STUB_SCENE := "res://tests/dialogue/fixtures/module_session/stub.tscn"
const LINES_SCENE := "res://tests/dialogue/fixtures/module_session/lines_stub.tscn"
const FIRST := "{설화:이/가} 안내한다."
const SECOND := "안내 끝"


class LatePart:
	extends Part
	signal release

	func run_line(line: Dictionary) -> void:
		if line["글"] == SECOND:
			await release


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
	_directory = parent.path_join("module-lines-%d" % OS.get_process_id())
	await _read_and_return()
	await _accept_input(0)
	await _accept_input(6)
	await _without_hooks()
	await _skip(true)
	await _skip(false)
	await _restore(false)
	await _restore(true)
	await _leave_with_backlog()
	await _leave_during_confirmation()
	_check(DirAccess.remove_absolute(_directory.path_join("1.json")) == OK, "시험 슬롯을 정리한다")
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로를 정리한다")
	if _failures == 0:
		print("모듈 대사 조각 검사 통과")
	quit(0 if _failures == 0 else 1)


func _read_and_return() -> void:
	var view := _start(LINES_SCENE, true)
	var panel := _panel(view)
	view.playback_settings.auto_advance = true
	view._save_slot(1)
	var slot := _directory.path_join("1.json")
	var saved := FileAccess.get_file_as_bytes(slot)
	panel._on_advance()
	var stub := _stub(view) as LinesStub
	if stub == null:
		view.free()
		return
	var entry := view._history.current.duplicate(true)
	stub.request_lines.emit("다른모듈안내")
	_check(stub.pauses == 0 and "등록되지 않은" in view.status.text, "다른 모듈에만 등록된 조각은 거절한다")
	stub.request_lines.emit("안내")
	_check(
		_body(panel).text == "설화가 안내한다." and stub.pauses == 1 and not panel._auto.button_pressed,
		"동기 정지 후 기존 대사창에서 치환한 첫 줄을 수동으로 시작한다"
	)
	stub.request_lines.emit("안내")
	_check(stub.pauses == 1 and "새 조각" in view.status.text, "재생 중 다시 요청해도 처음부터 재생하지 않는다")
	stub.finished.emit(Stub.SUCCESS)
	_check("결과를 반환" in view.status.text, "조각 도중 결과를 거절한다")
	stub.save_allowed_changed.emit(true)
	view._save_slot(1)
	var message: Label = view.get_node("Slots/Margin/Layout/Message")
	_check(
		"대사 조각 재생 중" in message.text and saved == FileAccess.get_file_as_bytes(slot),
		"이유를 알리고 슬롯은 보존한다"
	)
	await create_timer(Stub.TURN_DELAY + 0.05).timeout
	_check(_body(panel).text == "설화가 안내한다." and stub.turn.timeouts == 0, "본편 자동 진행과 모듈 턴 타이머가 멈춘다")
	_check(not process_frame.is_connected(stub.turn.on_frame), "턴의 프레임 콜백도 정지한다")
	panel._on_advance()
	_check(
		_body(panel).text == SECOND and view._read_history.has_read(FIRST),
		"첫 줄을 읽음 기록에 남기고 다음 줄을 보여 준다"
	)
	_check(
		view._history.current == entry and view._history.previous.is_empty(),
		"조각은 본편의 상태·커서·되감기 이력을 건드리지 않는다"
	)
	view._open_backlog()
	var entries := view.get_node("Backlog/Layout/Scroll/Entries")
	var labels := entries.get_children().filter(func(node: Node) -> bool: return node is Label)
	_check(
		labels.size() == 4 and labels[2].text == "설화\n설화가 안내한다.",
		"기존 백로그에 화자와 치환값으로 한 번씩 표시한다"
	)
	view._close_backlog()
	await process_frame
	var line: Control = panel.get_node("Line")
	var position := line.get_global_rect().position + Vector2(4, 4)
	# 헤드리스 창의 대사창에는 뷰포트 좌표로도 누름을 전달한다.
	root.push_input(_mouse(position, true), true)
	_check(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "시험 입력이 전역 누름 상태에 반영된다")
	_check(view._read_history.has_read(SECOND) and stub.inputs == 0, "마지막 누름은 대사만 넘긴다")
	for frame in range(6):
		await process_frame
	_check(stub.resumes == 0 and stub.input_paused, "마지막 클릭을 누른 동안 모듈이 멈춘다")
	_mouse(position, false)
	_check(stub.releases == 0, "마지막 클릭을 놓는 이벤트도 모듈로 보내지 않는다")
	await _input_frames()
	if not is_instance_valid(stub):
		_check(false, "새로 누르기 전에는 결과를 받지 않는다")
		view.free()
		return
	_check(
		stub.resumes == 1 and not stub.input_paused and view._history.current == entry,
		"마지막 클릭이 끝나면 결과 없이 같은 모듈 씬에 한 번 복귀한다"
	)
	await create_timer(Stub.TURN_DELAY + 0.05).timeout
	_check(stub.turn.timeouts == 1, "복귀 뒤 멈췄던 턴 타이머가 한 번 만료된다")
	_mouse(position, true)
	_mouse(position, false)
	_check(
		stub.inputs == 1 and stub.releases == 1,
		"새 클릭만 받는다 (누름 %d회, 해제 %d회)" % [stub.inputs, stub.releases]
	)
	await process_frame
	var current := view._history.current
	_check(
		current["state"] == {"호감": 1, "발견": true} and view._history.previous == [entry],
		"복귀 후의 유효한 결과만 적용한다"
	)
	var backlog: Array = current["backlog"]
	_check(
		(
			backlog.size() == 4
			and (
				backlog[1]
				== {"name_key": "설화", "text_key": FIRST, "substitutions": {"설화:이/가": "설화가"}}
			)
		),
		"다음 본편 대기점에 조각의 영구 글 키와 표시 당시 값을 남긴다"
	)
	_check(view.playback_settings.auto_advance, "모듈을 끝낸 뒤 본편 자동 진행을 되살린다")
	view._save_slot(1)
	view._load_slot(1)
	_check(
		view._history.current == current and view._module_call == null,
		"조각 이후 슬롯 복원은 백로그를 보존하고 조각을 다시 재생하지 않는다"
	)
	view.free()


func _accept_input(held_frames: int) -> void:
	var view := _start()
	var panel := _panel(view)
	panel._on_advance()
	var stub := _stub(view) as LinesStub
	if stub == null:
		view.free()
		return
	var accept := stub.accept
	var lines: Array = view._program["scenes"]["안내"]
	lines.pop_front()
	stub.request_lines.emit("안내")
	await process_frame
	var context := "같은 프레임 Enter" if held_frames == 0 else "길게 누른 Enter"
	_enter(true)
	for frame in range(held_frames):
		await process_frame
	_check(accept.presses == 0 and stub.resumes == 0, context + ": 누르는 동안에는 모듈이 멈춘다")
	_enter(false)
	_check(view._read_history.has_read(SECOND), "Enter가 마지막 줄을 넘긴다")
	await _input_frames()
	var idle := accept.presses == 0 and accept.releases == 0 and view._module_call != null
	_check(idle, context + ": 마지막 Enter의 누름·해제로 결과를 반환하지 않는다")
	if idle:
		_check(stub.resumes == 1, context + ": 입력이 끝난 뒤 한 번 재개한다")
		_enter(true)
		await _input_frames()
		_enter(false)
		await _input_frames()
		_check(accept.presses == 1 and accept.releases == 1, context + ": 다음 Enter만 읽는다")
		_check(
			view._module_call == null and view._history.current["state"]["호감"] == 1,
			context + ": 다음 Enter로 결과를 한 번 반환한다"
		)
	view.free()


func _without_hooks() -> void:
	var view := _start(STUB_SCENE)
	_panel(view)._on_advance()
	var stub := _stub(view)
	if stub != null:
		stub.request_lines.emit("안내")
		_check(
			"pause_for_lines" in view.status.text and not _panel(view).is_processing(),
			"정지·재개 메서드가 없으면 이유를 표시하고 거절한다"
		)
		stub.finished.emit(Stub.SUCCESS)
		await process_frame
		_check(view._module_call == null, "거절된 요청이 정상 결과 반환을 막지 않는다")
	view.free()


func _skip(read_only: bool) -> void:
	var view := _start()
	var panel := _panel(view)
	panel._on_advance()
	var stub := _stub(view) as LinesStub
	if stub == null:
		view.free()
		return
	view.playback_settings.skip_mode = (
		Playback.SkipMode.READ_ONLY if read_only else Playback.SkipMode.ALL_LINES
	)
	if read_only:
		view._read_history.confirm(FIRST)
	stub.request_lines.emit("안내")
	panel._skip.button_pressed = true
	await process_frame
	panel._process(0.0)
	await process_frame
	panel._process(0.0)
	if read_only:
		_check(
			_body(panel).text == SECOND and stub.resumes == 0 and not panel._skip.button_pressed,
			"읽은 줄만 스킵하고 미독 줄에서 멈춘다"
		)
		panel._auto.button_pressed = true
		panel._process(view.playback_settings.auto_delay)
		_check(view._read_history.has_read(SECOND), "명시적 자동 진행으로 넘긴 줄은 읽음으로 남긴다")
	else:
		_check(
			not view._read_history.has_read(FIRST) and not view._read_history.has_read(SECOND),
			"전체 스킵은 기존 규칙대로 미독 줄을 읽음으로 바꾸지 않는다"
		)
	_check(
		stub.resumes == 0 and not panel._skip.button_pressed, "스킵과 자동 진행을 끝에서 끄고 콜백 도중에는 복귀하지 않는다"
	)
	await _input_frames()
	_check(
		stub.resumes == 1 and not panel._auto.button_pressed and not panel.is_processing(),
		"콜백 이후 모듈에만 복귀한다"
	)
	view.free()


func _restore(load: bool) -> void:
	var view := _start()
	var panel := _panel(view)
	var entry := view._history.current.duplicate(true)
	view._save_slot(1)
	var late := LatePart.new()
	view.add_child(late)
	view.parts.append(late)
	panel._on_advance()
	var stub := _stub(view) as LinesStub
	if stub == null:
		view.free()
		return
	stub.request_lines.emit("안내")
	await process_frame
	panel._on_advance()
	if load:
		await process_frame
		panel._on_advance()
		view._load_slot(1)
	else:
		_check(view.rewind(), "조각 도중 직전 대본 대기점으로 되감는다")
	late.release.emit()
	stub.emit_late()
	_check(stub.turn.cancellations == 1 and stub.resumes == 0, "복원은 모듈을 한 번 취소하고 늦은 완료로 재개하지 않는다")
	_check(
		(
			view._module_call == null
			and view._history.current == entry
			and view._history.previous.is_empty()
		),
		"불러오기와 되감기 모두 조각 백로그를 버리고 원래 상태를 복원한다"
	)
	_check(
		_body(panel).text == "진입" and view._read_history.has_read(SECOND) == load,
		"복원한 대사에 머물고 실제 넘긴 줄만 읽음으로 보존한다"
	)
	view.free()
	await process_frame


func _leave_with_backlog() -> void:
	var view := _start()
	_panel(view)._on_advance()
	var stub := _stub(view) as LinesStub
	if stub != null:
		var turn := stub.turn
		stub.request_lines.emit("안내")
		view._open_backlog()
		var backlog: Control = view.get_node("Backlog")
		_check(backlog.is_visible_in_tree(), "이탈 전에 조각 백로그를 연다")
		root.remove_child(view)
		_check(turn.cancellations == 1 and not backlog.visible, "이탈하면 포커스 없이 백로그와 호출을 정리한다")
	view.free()
	await process_frame


func _leave_during_confirmation() -> void:
	var view := _start()
	var entry := view._history.current.duplicate(true)
	view._save_slot(1)
	_panel(view)._on_advance()
	var stub := _stub(view) as LinesStub
	if stub == null:
		view.free()
		return
	var call := view._module_call
	var turn := stub.turn
	view._load_slot(1, true)
	stub.request_lines.emit("안내")
	_check(view._confirm.visible and stub.pauses == 1, "확인 중 조각은 표시 전에 멈춘다")
	root.remove_child(view)
	stub.emit_late()
	view._confirm.dismissed.emit()
	_check(stub.resumes == 0 and turn.cancellations == 1, "이탈 후 확인이 끝나도 재개하지 않는다")
	await process_frame
	_check(
		(
			call.line_wait == null
			and not call.answered
			and view._module_call == null
			and view._history.current == entry
			and call.backlog == entry.backlog
		),
		"이탈한 호출의 조각·응답은 백로그와 대본 대기점을 바꾸지 않는다"
	)
	view.free()


func _start(path := LINES_SCENE, timer := false) -> View:
	var view: View = ViewScene.instantiate()
	view.autostart = false
	view.slots_path = _directory
	view.playback_settings.instant_text = true
	root.add_child(view)
	var program := {
		"entry": "시작",
		"assets": {},
		"characters": {"설화": {"이름": "설화", "표정": []}},
		"variables":
		{
			"호감": {"타입": "정수", "최소": 0, "최대": 10, "기본값": 0},
			"발견": {"타입": "논리", "기본값": false},
		},
		"modules":
		{
			"시험":
			{
				"씬": path,
				"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
				"대사조각": ["안내"],
				"결과": [Stub.SUCCESS],
			},
			"다른모듈": {"대사조각": ["다른모듈안내"]},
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
						"모듈": "시험",
						"인자": {"층": 2, "즉시": false, "타이머": timer},
						"받기": {"점수": {"더함": "호감"}, "발견": {"설정": "발견"}},
					}
				},
				{"op": "대사", "인물": null, "글": "복귀"},
				{"op": "엔딩", "값": "끝"},
			],
			"안내": [{"op": "대사", "인물": "설화", "글": FIRST}, {"op": "대사", "인물": null, "글": SECOND}],
			"다른모듈안내": [{"op": "대사", "인물": null, "글": "권한 없음"}],
		},
	}
	view.play(program, "module-lines-test")
	return view


func _stub(view: View) -> Stub:
	var stub := view.get_node_or_null("ModuleHost/ModuleStub") as Stub
	_check(stub != null, "등록된 모듈 씬이 붙는다")
	return stub


func _panel(view: View) -> DialoguePanel:
	return view.get_node("Dialogue")


func _body(panel: DialoguePanel) -> Label:
	return panel.get_node("Line/Margin/Text/Body")


func _mouse(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = position
	click.global_position = position
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	return click


func _enter(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _input_frames() -> void:
	for frame in range(3):
		await physics_frame
		await process_frame
	await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
