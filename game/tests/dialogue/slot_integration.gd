extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const LinesStub = preload("res://tests/dialogue/fixtures/module_session/lines_stub.gd")
const LINES_SCENE := "res://tests/dialogue/fixtures/module_session/lines_stub.tscn"
const SLOT_UI := "Slots/Margin/Layout/"
const RETURN := "HistoryControls/ReturnToTitle"
const FRAGMENT := "module line"


class LatePart:
	extends Part
	signal release

	func run_line(line: Dictionary) -> void:
		if line["글"] == FRAGMENT:
			await release


var _directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
	"slot-integration-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
)
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 헤드리스 기본 64×64 창에서는 확인 버튼의 마우스 좌표를 쓸 수 없다.
	root.size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"),
	)
	await _run_case(_restore_during_effects)
	for mode: String in ["F9 취소", "F9 확인", "복귀 취소", "복귀 확인"]:
		await _run_case(_effect_confirmation.bind(mode))
	await _run_case(_restore_during_module)
	for accepted: bool in [false, true]:
		await _run_case(_module_fragment_confirmation.bind(accepted))
	for use_enter: bool in [false, true]:
		await _run_case(_module_input_ownership.bind(use_enter, false))
		await _run_case(_module_input_ownership.bind(use_enter, true))
	await _run_case(_autosave_and_clues.bind(false))
	await _run_case(_autosave_and_clues.bind(true))
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로를 정리한다")
	if _failures == 0:
		print("특수 슬롯·무대 연출·단서 통합 검사 통과")
	quit(0 if _failures == 0 else 1)


func _run_case(test_case: Callable) -> void:
	# 낮은 FPS에서 진행 중인 전체 시험이 아니라 멈춘 사례 하나를 감시한다.
	var deadline := Time.get_ticks_msec() + 10_000
	var watchdog := func() -> void:
		if Time.get_ticks_msec() >= deadline:
			push_error("슬롯 통합 검사 사례가 제한 시간 안에 끝나지 않았다: %s" % test_case.get_method())
			quit(2)
	process_frame.connect(watchdog)
	await test_case.call()
	process_frame.disconnect(watchdog)


func _restore_during_effects() -> void:
	var scenes := {
		"시작":
		[
			{"op": "배경", "값": "낮"},
			_say("first"),
			_say("checkpoint"),
			_effect({"종류": "번쩍임", "기다림": false, "색": "#FFFFFF", "밝기": 50}),
			_effect({"종류": "전환", "기다림": true, "배경": "밤", "색": "#000000"}),
			_say("after"),
			{"op": "엔딩", "값": "끝"},
		]
	}
	var title := _new_title("effects", scenes)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	var initial_auto := FileAccess.get_file_as_string(auto_path)
	_tap_window_key(root, KEY_F5)
	var quick := FileAccess.get_file_as_string(quick_path)
	_check(not quick.is_empty() and quick == initial_auto, "첫 대사에서 빠른·자동 슬롯을 만든다")
	var stage := view.get_node("Stage") as Stage
	for mode: String in ["F9", "자동", "타이틀"]:
		await process_frame
		_advance(view)
		await process_frame
		_advance(view)
		var fade: Stage.EffectPlayback = stage._effects.get("background")
		var flash: Stage.EffectPlayback = stage._effects.get("flash")
		if not _check(fade != null and flash != null, "전환 대기와 번쩍임이 병행 중이다: " + mode):
			break
		var pending := fade.tween
		var parallel := flash.tween
		var checkpoint := view._history.current
		_check(
			(
				checkpoint.get("event", {}).get("글") == "checkpoint"
				and not view.get_node("Dialogue/Line").visible
			),
			"연출 대기에서 마지막 대기점을 유지한다"
		)
		if mode == "F9":
			_tap_window_key(root, KEY_F5)
			_check(
				(
					FileAccess.get_file_as_string(quick_path) == quick
					and "무대 연출" in view.get_node("SaveMessage").text
				),
				"연출을 기다리는 동안 F5로 빠른 슬롯을 덮어쓸 수 없다"
			)
			_tap_window_key(root, KEY_F9)
			_confirm_yes(view)
		elif mode == "자동":
			view.get_node("HistoryControls/OpenSlots").pressed.emit()
			view.get_node(SLOT_UI + "Auto/Load").pressed.emit()
			_confirm_yes(view)
			_check(not view.get_node("Slots").visible, "게임 중 자동 슬롯 불러오기가 성공한다")
		else:
			var history := view._history.previous.duplicate()
			view.get_node(RETURN).pressed.emit()
			_confirm_yes(view)
			await process_frame
			if not _check(is_instance_valid(view), "연출 대기 중 자동 저장을 거절하고 게임에 남는다"):
				break
			_check(
				(
					pending.is_valid()
					and parallel.is_valid()
					and view._history.current == checkpoint
					and view._history.previous == history
					and FileAccess.get_file_as_string(auto_path) == initial_auto
					and "무대 연출" in view.get_node("SaveMessage").text
				),
				"쓰기 가능한 자동 슬롯도 연출 대기 중에는 덮어쓰지 않는다"
			)
			pending.custom_step(101.0)
			if not _check(_at(view, "after") and parallel.is_valid(), "대기를 끝내고 병행 재생 중인 대사에 도착한다"):
				break
			checkpoint = view._history.current
			var backup := auto_path + ".bak"
			if not _block_auto(auto_path):
				break
			view.get_node(RETURN).pressed.emit()
			_confirm_yes(view)
			await process_frame
			if not _check(is_instance_valid(view), "자동 저장 실패 때 대사 화면을 유지한다"):
				break
			_check(
				(
					parallel.is_valid()
					and view._history.current == checkpoint
					and FileAccess.get_file_as_string(backup) == initial_auto
					and "자동" in view.get_node("SaveMessage").text
				),
				"복귀 직전 쓰기에 실패하면 재생과 기존 자동 저장을 보존한다"
			)
			_check(DirAccess.remove_absolute(auto_path) == OK, "자동 슬롯에 다시 쓸 수 있게 한다")
			view.get_node(RETURN).pressed.emit()
			_confirm_yes(view)
			_check(not pending.is_valid() and not parallel.is_valid(), "복귀 성공 즉시 모든 연출을 취소한다")
			fade.completed.emit()
			flash.completed.emit()
			_check(view._history.current == checkpoint, "복귀 중 늦은 완료로 진행하지 않는다")
			await process_frame
			_check(not title.has_node("DialogueView"), "타이틀로 돌아온다")
			var saved := FileAccess.get_file_as_string(auto_path)
			title.get_node("Menu/Buttons/Continue").pressed.emit()
			title.get_node(SLOT_UI + "Auto/Load").pressed.emit()
			var loaded := title.get_node_or_null("DialogueView") as View
			if _check(loaded != null, "타이틀에서 자동 슬롯을 이어한다"):
				_check(
					(
						loaded._history.current == checkpoint
						and loaded._history.previous.size() == 2
						and loaded.get_node("Stage")._effects.is_empty()
						and loaded.get_node("Stage")._shown_background == "밤"
						and not saved.is_empty()
						and FileAccess.get_file_as_string(auto_path) == saved
					),
					"타이틀 복귀 직전 대기점과 이력을 재생·재저장 없이 복원한다"
				)
			break
		fade.completed.emit()
		flash.completed.emit()
		_check(
			(
				not pending.is_valid()
				and not parallel.is_valid()
				and stage._effects.is_empty()
				and stage._shown_background == "낮"
				and _at(view, "first")
				and view._history.previous.is_empty()
				and FileAccess.get_file_as_string(auto_path) == initial_auto
			),
			"%s 복원은 재생을 버리고 늦은 완료와 자동 저장을 발생시키지 않는다" % mode
		)
	_finish(title)


func _effect_confirmation(mode: String) -> void:
	var scenes := {
		"시작":
		[
			_say("first"),
			_say("checkpoint"),
			_effect({"종류": "대기", "시간": 200}),
			{"op": "이동", "값": "다음"},
		],
		"다음": [{"op": "단서획득", "값": "표식"}, _say("found"), {"op": "엔딩", "값": "끝"}],
	}
	var title := _new_title("effect-confirm-" + mode, scenes, {"표식": {}})
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var f9 := mode.begins_with("F9")
	var auto_path := view.slots_path.path_join("auto.json")
	var clue_path := view.clues_path
	var first_auto := FileAccess.get_file_as_bytes(auto_path)
	var first := view._history.current.duplicate(true)
	_tap_window_key(root, KEY_F5)
	_advance(view)
	await process_frame
	_advance(view)
	var checkpoint := view._history.current.duplicate(true)
	var point := view._effect_wait
	if not _check(point != null, "확인 전 무대 대기에 들어간다: " + mode):
		_finish(title)
		return
	if f9:
		_tap_window_key(root, KEY_F9)
	else:
		view.get_node(RETURN).pressed.emit()
	# 연출 전체 시간보다 길게 기다려도 대본과 파일은 움직이지 않는다.
	await create_timer(0.30).timeout
	var confirm := view._confirm
	_check(
		(
			confirm.visible
			and view._effect_wait == point
			and view._history.current == checkpoint
			and not FileAccess.file_exists(clue_path)
			and FileAccess.get_file_as_bytes(auto_path) == first_auto
		),
		"응답 전에는 대기·진행·단서·자동 슬롯을 보존한다: " + mode
	)
	if mode.ends_with("취소") or not f9:
		if mode.ends_with("취소"):
			if confirm.visible:
				_tap_window_key(confirm, KEY_ENTER)
		else:
			_confirm_yes(view)
			_check(
				(
					title.has_node("DialogueView")
					and "무대 연출" in view.get_node("SaveMessage").text
					and not FileAccess.file_exists(clue_path)
					and FileAccess.get_file_as_bytes(auto_path) == first_auto
				),
				"승인해도 대기 중 복귀 자동 저장은 거절하고 파일을 보존한다"
			)
		_check(
			not confirm.visible and view._effect_wait == point, "취소 또는 거절 뒤 같은 대기에서 재개한다: " + mode
		)
		await create_timer(0.30).timeout
		_check(
			(
				_at(view, "found")
				and view._clue_store.load_clues().get("clues") == {"표식": true}
				and FileAccess.get_file_as_bytes(auto_path) != first_auto
			),
			"재개해 대기를 마친 뒤에만 단서와 새 자동 저장을 확정한다: " + mode
		)
	else:
		_confirm_yes(view)
		await create_timer(0.30).timeout
		_check(not FileAccess.file_exists(clue_path), "예는 옛 대기 뒤의 단서를 획득하지 않는다: " + mode)
		_check(
			(
				view._history.current == first
				and FileAccess.get_file_as_bytes(auto_path) == first_auto
			),
			"F9 확인은 대기를 취소해 첫 대사를 복원하고 자동 슬롯을 보존한다"
		)
	_finish(title)


func _restore_during_module() -> void:
	var request := {
		"모듈": "시험",
		"인자": {"층": 2, "즉시": false, "타이머": false},
		"받기": {},
	}
	var scenes := {
		"시작":
		[
			_say("first"),
			_say("checkpoint"),
			{"op": "플레이", "값": request},
			_say("after"),
			{"op": "엔딩", "값": "끝"},
		],
		"안내": [_say(FRAGMENT)],
	}
	var modules := {
		"시험":
		{
			"씬": LINES_SCENE,
			"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
			"대사조각": ["안내"],
			"결과": [LinesStub.SUCCESS],
		},
	}
	var title := _new_title("module", scenes, {}, modules)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var late := LatePart.new()
	view.add_child(late)
	view.parts.append(late)
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	_tap_window_key(root, KEY_F5)
	var auto := FileAccess.get_file_as_bytes(auto_path)
	var quick := FileAccess.get_file_as_bytes(quick_path)
	_check(not quick.is_empty() and quick == auto, "모듈에 들어가기 전에 두 슬롯을 저장한다")
	var first := view._history.current.duplicate(true)
	for fragment: bool in [false, true]:
		await process_frame
		_advance(view)
		var checkpoint := view._history.current.duplicate(true)
		_check(_at(view, "checkpoint"), "슬롯에 없는 대사까지 진행한다")
		await process_frame
		_advance(view)
		var stub := view.get_node_or_null("ModuleHost/ModuleStub") as LinesStub
		if not _check(stub != null, "등록된 모듈 호출을 시작한다"):
			break
		var reason := "대사 조각 재생 중" if fragment else "플레이 모듈 진행 중"
		if fragment:
			stub.request_lines.emit("안내")
			view.playback_settings.auto_advance = true
			_check(stub.pauses == 1 and view._module_call.line_wait != null, "대사 조각을 재생한다")
			_check(_slot_buttons_visible(view), "대사 조각을 읽을 때는 버튼을 표시한다")
		var call := view._module_call
		var line_wait := call.line_wait
		var message: Label = view.get_node("SaveMessage")
		_tap_window_key(root, KEY_F5)
		_check(
			reason in message.text and FileAccess.get_file_as_bytes(quick_path) == quick,
			"F5는 이유를 알리고 기존 빠른 슬롯을 보존한다: " + reason
		)
		message.text = ""
		if fragment:
			_tap_window_key(root, KEY_ESCAPE)
			await process_frame
			var center: Vector2 = view.get_node(RETURN).get_global_rect().get_center()
			_push_click(center, true)
			_push_click(center, false)
			_confirm_yes(view)
		else:
			view._return_to_title()
		if not _check(not view._leaving, "복귀 직전 자동 저장을 거절하고 게임에 남는다: " + reason):
			break
		_check(
			(
				reason in message.text
				and FileAccess.get_file_as_bytes(auto_path) == auto
				and view._history.current == checkpoint
				and view._module_call == call
				and call.line_wait == line_wait
				and stub.turn.cancellations == 0
				and view.playback_settings.auto_advance == fragment
			),
			"자동 저장 거절은 슬롯·대기점·호출·재생을 바꾸지 않는다: " + reason
		)
		_tap_window_key(root, KEY_F9)
		_confirm_yes(view)
		late.release.emit()
		stub.emit_late()
		_check(stub.turn.cancellations == 1 and stub.resumes == 0, "F9는 모듈을 한 번만 취소한다")
		await process_frame
		_check(
			(
				not is_instance_valid(stub)
				and view._module_call == null
				and view._history.current == first
				and view._history.previous.is_empty()
				and _at(view, "first")
				and not view.playback_settings.auto_advance
			),
			"F9는 호출과 조각을 취소하고 늦은 응답 없이 대사·상태·이력을 복원한다: " + reason
		)
		_check(_slot_buttons_visible(view), "F9로 모듈을 취소하면 버튼을 다시 표시한다")
	_finish(title)


func _module_fragment_confirmation(accepted: bool) -> void:
	var request := {"모듈": "시험", "인자": {"층": 2, "즉시": false, "타이머": false}, "받기": {}}
	var scenes := {
		"시작": [_say("first"), {"op": "플레이", "값": request}, {"op": "이동", "값": "다음"}],
		"안내": [_say(FRAGMENT), _say("second module line")],
		"다음": [{"op": "단서획득", "값": "표식"}, _say("found"), {"op": "엔딩", "값": "끝"}],
	}
	var modules := {
		"시험":
		{
			"씬": LINES_SCENE,
			"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
			"대사조각": ["안내"],
			"결과": [LinesStub.SUCCESS],
		},
	}
	var title := _new_title("module-fragment-confirm-%s" % accepted, scenes, {"표식": {}}, modules)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	_tap_window_key(root, KEY_F5)
	var first := view._history.current.duplicate(true)
	_advance(view)
	var stub := view.get_node_or_null("ModuleHost/ModuleStub") as LinesStub
	if not _check(stub != null, "타이머가 있는 모듈을 연다"):
		_finish(title)
		return
	var call := view._module_call
	var backlog := call.backlog.duplicate(true)
	var turn := stub.turn
	var auto_path := view.slots_path.path_join("auto.json")
	var before_auto := FileAccess.get_file_as_bytes(auto_path)
	var result_timer := stub.schedule_result(0.15)
	_parse_key(KEY_F9, true)
	_parse_key(KEY_F9, false)
	var confirm := view._confirm
	if not _check(confirm.visible, "조각을 요청하기 전에 F9 확인 창을 연다"):
		_finish(title)
		return
	# 두 타이머의 만료 순서가 아니라 확인 창이 열린 시점에 조각을 먼저 요청한다.
	stub.request_lines.emit("안내")
	_check(stub.pauses == 1 and result_timer.paused, "조각 요청이 돌아오기 전에 결과 타이머를 멈춘다")
	# 결과 타이머가 멈추지 않았다면 만료될 시간을 준다.
	await create_timer(0.20).timeout
	if not _check(
		(
			confirm.visible
			and view._module_call == call
			and not call.answered
			and call.line_wait == null
			and call.backlog == backlog
			and stub.pauses == 1
			and result_timer.paused
			and not result_timer.is_stopped()
			and FileAccess.get_file_as_bytes(auto_path) == before_auto
			and not FileAccess.file_exists(view.clues_path)
			and not view.get_node("Dialogue/Line").visible
		),
		"확인 중 먼저 요청한 조각이 결과 타이머를 멈추되 화면·백로그·파일은 바꾸지 않는다"
	):
		_finish(title)
		return
	if accepted:
		_confirm_yes(view)
		await process_frame
		_check(
			(
				turn.cancellations == 1
				and view._module_call == null
				and call.line_wait == null
				and call.backlog == backlog
				and view._history.current == first
				and _at(view, "first")
			),
			"예는 옛 호출을 한 번 취소하고 대기 중이던 조각을 표시하지 않는다"
		)
	else:
		_tap_window_key(confirm, KEY_ENTER)
		await process_frame
		var expected := backlog + [{"name_key": "", "text_key": FRAGMENT, "substitutions": {}}]
		var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
		_check(
			(
				not confirm.visible
				and view._module_call == call
				and turn.cancellations == 0
				and stub.pauses == 1
				and call.lines_playing
				and call.backlog == expected
				and body.is_visible_in_tree()
				and body.text == FRAGMENT
			),
			"아니요 뒤 같은 호출에서 조각의 첫 줄을 한 번만 표시하고 백로그에 넣는다"
		)
		_advance(view)
		_check(body.text == "second module line" and result_timer.paused, "두 번째 줄 동안 결과도 기다린다")
		await process_frame
		_advance(view)
		await result_timer.timeout
		await process_frame  # 지연 호출로 예약된 결과 반영을 기다린다.
		_check(
			(
				view._module_call == null
				and _at(view, "found")
				and FileAccess.get_file_as_bytes(auto_path) != before_auto
				and view._clue_store.load_clues().get("clues") == {"표식": true}
			),
			"조각 두 줄 뒤에만 모듈 결과·단서·자동 저장을 확정한다"
		)
	_finish(title)


func _module_input_ownership(use_enter: bool, use_confirmation: bool) -> void:
	var request := {
		"모듈": "시험",
		"인자": {"층": 2, "즉시": false, "타이머": false},
		"받기": {"점수": {"더함": "호감"}},
	}
	var scenes := {
		"시작": [_say("first"), {"op": "플레이", "값": request}, {"op": "이동", "값": "발견"}],
		"발견": [{"op": "단서획득", "값": "표식"}, _say("found"), {"op": "엔딩", "값": "끝"}],
	}
	var modules := {
		"시험":
		{
			"씬": LINES_SCENE,
			"인자형": {"층": "정수", "즉시": "논리", "타이머": "논리"},
			"결과": [LinesStub.SUCCESS],
		},
	}
	var variables := {"호감": {"타입": "정수", "최소": 0, "최대": 10, "기본값": 0}}
	var label := "module-input-%s-%s" % [use_enter, use_confirmation]
	var title := _new_title(label, scenes, {"표식": {}}, modules, variables)
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	var auto := FileAccess.get_file_as_bytes(auto_path)
	var first := view._history.current.duplicate(true)
	var save_control: Button = view.get_node("Dialogue/QuickControls/Save")
	save_control.grab_focus()
	_check(_slot_buttons_visible(view) and save_control.has_focus(), "일반 대사에서 버튼에 포커스를 준다")
	_advance(view)
	var stub := view.get_node_or_null("ModuleHost/ModuleStub") as LinesStub
	if not _check(stub != null, "지도 모듈을 연다"):
		_finish(title)
		return
	var releases_focus := func(button: Button) -> bool:
		return button.focus_mode == Control.FOCUS_NONE and not button.has_focus()
	_check(_slot_buttons_visible(view), "지도에 진입해도 빠른 명령이 보인다")
	_check(_playback_buttons(view).all(releases_focus), "지도에 진입하면 기록·저장 초점을 놓는다")
	var call := view._module_call
	_parse_key(KEY_F9, true)
	_parse_key(KEY_F9, false)
	_check(
		(
			"파일이 없습니다" in view.get_node("SaveMessage").text
			and view._module_call == call
			and view._history.current == first
			and view._history.previous.is_empty()
			and not auto.is_empty()
			and FileAccess.get_file_as_bytes(auto_path) == auto
			and not FileAccess.file_exists(quick_path)
			and not FileAccess.file_exists(view.clues_path)
		),
		"지도에 F9를 눌러 빠른 파일이 없으면 안내만 표시한다"
	)
	_check(stub.quick_key_events == 0, "빠른 슬롯이 없어도 F9 누름·해제를 모듈에 넘기지 않는다")
	await _walk_slot_rows(view, false, use_enter)
	if not _check(view._module_call == call, "슬롯 창을 닫아도 같은 모듈 입력을 기다린다"):
		_finish(title)
		return
	_check(
		(
			stub.inputs == 0
			and stub.releases == 0
			and stub.accept.presses == 0
			and stub.accept.releases == 0
			and view._history.current == first
			and view._history.previous.is_empty()
			and FileAccess.get_file_as_bytes(auto_path) == auto
			and not FileAccess.file_exists(quick_path)
			and not FileAccess.file_exists(view.clues_path)
			and not FileAccess.file_exists(view.slots_path.path_join("1.json"))
		),
		"메뉴 열기·저장 클릭·Tab·Enter는 모듈 입력과 진행·슬롯·단서를 바꾸지 않는다"
	)
	if use_confirmation:
		if not _write(quick_path, auto.get_string_from_utf8()):
			_finish(title)
			return
		await _walk_slot_rows(view, false, use_enter)
		await _cancel_quick_load_during_module(view, stub, use_enter)
		if not _check(view._module_call == call, "확인 창을 취소해도 같은 모듈을 유지한다"):
			_finish(title)
			return
		_check(
			(
				view._history.current == first
				and view._history.previous.is_empty()
				and stub.turn.cancellations == 0
				and FileAccess.get_file_as_bytes(auto_path) == auto
				and FileAccess.get_file_as_bytes(quick_path) == auto
				and not FileAccess.file_exists(view.clues_path)
			),
			"빠른 불러오기 취소는 모듈·진행·슬롯·단서를 바꾸지 않는다"
		)
	# 슬롯 창 또는 확인 창을 막 닫았을 때 프레임을 기다리지 않고 새 누름을 보낸다.
	await _first_play_input(stub, use_enter)
	await process_frame
	_check(
		(
			view._module_call == null
			and _at(view, "found")
			and view._history.current["state"]["호감"] == 1
			and view._history.previous == [first]
			and view._clue_store.load_clues().get("clues") == {"표식": true}
			and FileAccess.get_file_as_bytes(auto_path) != auto
		),
		"첫 지도 입력만 결과·단서·자동 저장을 확정한다"
	)
	_check(_slot_buttons_visible(view), "모듈을 정상 종료하면 버튼을 다시 표시한다")
	await process_frame
	if use_confirmation:
		_check(DirAccess.remove_absolute(quick_path) == OK, "정상 복귀 뒤 빠른 저장을 시험할 칸을 비운다")
	var save_button: Button = view.get_node("Dialogue/QuickControls/Save")
	var center := save_button.get_global_rect().get_center()
	_push_click(center, true)
	_push_click(center, false)
	_check(FileAccess.file_exists(quick_path), "복귀한 대사 화면에서 빠른 저장 버튼이 동작한다")
	await _walk_slot_rows(view, true)
	_finish(title)


func _first_play_input(stub: LinesStub, use_enter: bool) -> void:
	if use_enter:
		_parse_key(KEY_ENTER, true)
		_check(stub.accept.presses == 1 and stub.accept.releases == 0, "첫 지도 Enter 누름을 받는다")
		_parse_key(KEY_ENTER, false)
		_check(stub.accept.releases == 1, "첫 지도 Enter 해제도 한 번만 받는다")
	else:
		var center := root.get_visible_rect().get_center()
		_push_click(center, true)
		_check(stub.inputs == 1 and stub.releases == 0, "첫 지도 클릭 누름을 받는다")
		await process_frame
		_push_click(center, false)
		_check(stub.releases == 1, "첫 지도 클릭 해제도 한 번만 받는다")


func _cancel_quick_load_during_module(view: View, stub: LinesStub, use_enter: bool) -> void:
	# 모듈에 전달한 키가 남아 있다가 확인 창 뒤에서 끝나도 전달하지 않는다.
	_parse_key(KEY_A, true)
	var call := view._module_call
	_check(not call.input_presses.is_empty(), "확인 직전에는 모듈 누름을 기록한다")
	_parse_key(KEY_F9, true)
	var confirm := view._confirm
	_parse_key(KEY_F9, false)
	if not _check(confirm.visible and call.input_presses.is_empty(), "F9 확인은 이전 모듈 누름을 비운다"):
		_parse_key(KEY_A, false)
		return
	if use_enter:
		_parse_key(KEY_ENTER, true)
		await process_frame
		_check(confirm.visible, "아니요에 Enter를 누른 채 기다려도 모듈에 돌아가지 않는다")
		_parse_key(KEY_ENTER, false)
	else:
		# 헤드리스 DisplayServer가 화면 크기로 줄인 팝업을 다시 펼친다.
		confirm.size = Vector2i(440, 144)
		confirm.move_to_center()
		await process_frame
		var no: Button = confirm.get_node("Layout/Buttons/No")
		var center := Vector2(confirm.position) + no.get_global_rect().get_center()
		_push_click(center, true)
		_check(confirm.visible, "마우스를 누른 채로는 아니요를 확정하지 않는다")
		_push_click(center, false)
	_check(not confirm.visible, "아니요를 놓은 즉시 확인 창을 닫는다")
	_parse_key(KEY_A, false)
	_parse_key(KEY_ENTER, true, true)
	_parse_key(KEY_ENTER, false)
	_push_click(root.get_visible_rect().get_center(), false)
	_check(
		(
			stub.quick_key_events == 0
			and stub.accept.presses == 0
			and stub.accept.releases == 0
			and stub.inputs == 0
			and stub.releases == 0
		),
		"단축키·확인 창·닫힌 뒤의 짝 없는 해제나 반복은 모듈 입력으로 새지 않는다"
	)


func _walk_slot_rows(view: View, allow_special: bool, open_with_key := true) -> void:
	_tap_window_key(root, KEY_ESCAPE)
	var open_button: Button = view.get_node("HistoryControls/OpenSlots")
	if open_with_key:
		open_button.grab_focus()
		_tap_window_key(root, KEY_ENTER)
	else:
		await process_frame
		var center := open_button.get_global_rect().get_center()
		_push_click(center, true)
		_push_click(center, false)
	await process_frame
	var window: Window = view.get_node("Slots")
	if not _check(window.visible, "게임 중 슬롯 창을 연다"):
		return
	if not allow_special:
		_tap_window_key(window, KEY_S)
		window.size = Vector2i(568, 380)  # 헤드리스의 1×1 창을 마우스로 조작할 수 있게 한다.
		await process_frame
		var save: Button = window.get_node("Margin/Layout/Slot1/Save")
		var center := Vector2(window.position) + save.get_global_rect().get_center()
		_push_click(center, true)
		_push_click(center, false)
		var message: Label = window.get_node("Margin/Layout/Message")
		_check("플레이 모듈 진행 중" in message.text, "창 안 클릭은 일반 슬롯의 저장 거절 안내만 낸다")
	var close: Button = window.get_node("Margin/Layout/Close")
	_tap_window_key(window, KEY_L)
	window.get_node("Margin/Layout/Pages").tabs[2].grab_focus()
	_tap_window_key(window, KEY_ENTER)
	var special: Array[Button] = []
	for row: String in ["Auto", "Quick"]:
		var button: Button = window.get_node("Margin/Layout/%s/Load" % row)
		var text: String = button.get_node("../Summary").text
		var filled := row == "Auto" or FileAccess.file_exists(view.slots_path + "/quick.json")
		_check(button.is_visible_in_tree() and (" KST" in text) == filled, "%s 행의 시각 표시" % row)
		_check(button.disabled != allow_special, "지도에서는 %s 행을 잠근다" % row)
		_check(("F9" in text) == (row == "Quick" and not allow_special and filled), "빠른 저장의 F9 안내")
		special.append(button)
	if not allow_special:
		# 창에서 누른 키를 닫은 뒤 놓아도 모듈의 확인 입력이 되지 않는다.
		_parse_key(KEY_SPACE, true)
	var change: Button = window.get_node("Margin/Layout/Actions/Switch")
	for button: Button in (special if allow_special else []) + [change, close]:
		_parse_key(KEY_TAB, true)
		_parse_key(KEY_TAB, false)
		_check(button.has_focus(), "Tab은 표시된 버튼에만 포커스를 준다: " + str(button.get_path()))
	if close.has_focus() and allow_special:
		_tap_window_key(window, KEY_ENTER)
	elif close.has_focus():
		_parse_key(KEY_ENTER, true)
		await process_frame
		_parse_key(KEY_ENTER, false)
	_check(not window.visible, "닫기에 포커스를 둔 Enter로 슬롯 창을 닫는다")
	if not allow_special:
		_check(root.gui_get_focus_owner() == null, "모듈 위 슬롯 창을 닫으면 GUI 포커스가 없다")
		_parse_key(KEY_SPACE, true, true)
		_parse_key(KEY_SPACE, false)


func _tap_window_key(window: Window, key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		window.push_input(event, true)


func _playback_buttons(view: View) -> Array[Button]:
	var quick: Control = view.get_node("Dialogue/QuickControls")
	return [quick.get_node("Save"), quick.get_node("Backlog")]


func _slot_buttons_visible(view: View) -> bool:
	if view._menu.visible or not view.get_node("Dialogue/QuickControls/Menu").is_visible_in_tree():
		return false
	var actions := _playback_buttons(view)
	return actions.all(func(button: Button) -> bool: return button.is_visible_in_tree())


func _parse_key(key: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _push_click(position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	root.push_input(event, true)


func _autosave_and_clues(block_auto: bool) -> void:
	var scenes := {
		"시작": [_say("first"), {"op": "이동", "값": "다음"}],
		"다음": [{"op": "단서획득", "값": "표식"}, _say("found"), {"op": "엔딩", "값": "끝"}],
	}
	var title := _new_title("clues-%s" % block_auto, scenes, {"표식": {}})
	if title == null:
		return
	var view := _new_game(title)
	if view == null:
		_finish(title)
		return
	var auto_path := view.slots_path.path_join("auto.json")
	var quick_path := view.slots_path.path_join("quick.json")
	var initial_auto := FileAccess.get_file_as_string(auto_path)
	_tap_window_key(root, KEY_F5)
	var quick := FileAccess.get_file_as_string(quick_path)
	var clue_path := view.clues_path
	var checkpoint := view._history.current
	if _write(clue_path, "{"):
		_advance(view)
		_check(
			(
				"전역 단서" in view.status.text
				and FileAccess.get_file_as_string(clue_path) == "{"
				and view.get_node("RetryClue").visible
				and view._clues.is_empty()
				and view._history.current == checkpoint
				and view._history.previous.is_empty()
				and not initial_auto.is_empty()
				and FileAccess.get_file_as_string(auto_path) == initial_auto
			),
			"새 장면의 단서 쓰기에 실패하면 진행·이력·자동 슬롯을 확정하지 않는다"
		)
		_tap_window_key(root, KEY_F5)
		_tap_window_key(root, KEY_F9)
		_check(
			(
				not quick.is_empty()
				and FileAccess.get_file_as_string(quick_path) == quick
				and view.get_node("RetryClue").visible
				and not view.get_node("Dialogue/Line").visible
			),
			"단서 재시도 중 F5·F9는 슬롯이나 대기점을 바꾸지 않는다"
		)
		_check(DirAccess.remove_absolute(clue_path) == OK, "단서 파일을 복구한다")
		if not block_auto or _block_auto(auto_path):
			await process_frame
			view.get_node("RetryClue").pressed.emit()
			_check(
				(
					_at(view, "found")
					and view._history.previous.size() == 1
					and view._history.previous[0] == checkpoint
					and not view.get_node("RetryClue").visible
					and view.status.text.is_empty()
					and view._clue_store.load_clues().get("clues") == {"표식": true}
				),
				"복구 시 단서를 확정하고 첫 대기점까지 한 번만 진행한다"
			)
			if block_auto:
				_check(
					(
						"자동" in view.get_node("SaveMessage").text
						and FileAccess.get_file_as_string(auto_path + ".bak") == initial_auto
					),
					"자동 슬롯 쓰기가 막혀도 단서 확정을 되돌리거나 재시도하지 않는다"
				)
			else:
				var saved := View.read_slot_start(
					title.program_path, view.slots_path, SlotStore.AUTO
				)
				_check(
					(
						saved.has("history")
						and saved["history"].current == view._history.current
						and saved["history"].previous.size() == 1
						and not FileAccess.get_file_as_string(auto_path).contains("clues")
					),
					"단서 쓰기 복구 뒤에만 새 장면을 자동 저장하며 슬롯은 단서와 분리한다"
				)
	_finish(title)


func _new_title(
	label: String, scenes: Dictionary, clues := {}, modules := {}, variables := {}
) -> Title:
	var directory := _directory.path_join(label)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 전용 경로를 만든다"):
		return null
	var path := directory.path_join("program.json")
	var program := {
		"entry": "시작",
		"characters": {},
		"variables": variables,
		"assets": {"낮": {"종류": "배경"}, "밤": {"종류": "배경"}},
		"scenes": scenes,
		"clues": clues,
		"modules": modules,
	}
	if not _write(path, JSON.stringify(program)):
		return null
	var title := TitleScene.instantiate() as Title
	title.program_path = path
	title.data_directory = directory
	root.add_child(title)
	title.get_node("Menu/Buttons/OpenSettings").pressed.emit()
	title.get_node("Settings").setting_changed.emit("instant_text", true)
	title.get_node("Settings").close_requested.emit()
	return title


func _new_game(title: Title) -> View:
	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	var view := title.get_node_or_null("DialogueView") as View
	_check(view != null, "타이틀에서 새 게임을 시작한다")
	return view


func _finish(title: Title) -> void:
	var directory := title.data_directory
	title.free()
	for relative: String in [
		"saves/auto.json",
		"saves/auto.json.bak",
		"saves/quick.json",
		"saves",
		"clues.json",
		"settings.json",
		"read.json",
		"program.json",
		"",
	]:
		var path := directory.path_join(relative)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			_check(DirAccess.remove_absolute(path) == OK, "시험 파일을 정리한다: " + relative)


func _block_auto(path: String) -> bool:
	return _check(
		(
			DirAccess.rename_absolute(path, path + ".bak") == OK
			and DirAccess.make_dir_absolute(path) == OK
		),
		"이전 파일을 보존하고 자동 슬롯 쓰기만 막는다"
	)


func _write(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "시험 파일을 연다: " + path):
		return false
	var written := file.store_string(contents)
	file.close()
	return _check(written, "시험 파일을 쓴다: " + path)


func _say(key: String) -> Dictionary:
	return {"op": "대사", "인물": null, "글": key}


func _effect(value: Dictionary) -> Dictionary:
	return {"op": "무대 연출", "값": value.merged({"시간": 100000})}


func _at(view: View, key: String) -> bool:
	return (
		view._history.current.get("event", {}).get("글") == key
		and view.get_node("Dialogue/Line").visible
	)


func _advance(view: View) -> void:
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _confirm_yes(view: View) -> void:
	if _check(view._confirm.visible, "진행을 바꾸기 전에 확인 창을 연다"):
		_tap_window_key(view._confirm, KEY_TAB)
		_tap_window_key(view._confirm, KEY_ENTER)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
