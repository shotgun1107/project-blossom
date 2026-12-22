extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Part = preload("res://scenes/dialogue/part.gd")
const FIXTURE := "res://tests/dialogue/fixtures/view/program.json"


class Reply:
	signal given(index: int)


class ImmediateChoice:
	extends Part
	var choice := -1
	var calls := 0

	func run_options(_options: Array) -> int:
		calls += 1
		return choice


class Probe:
	extends Part
	signal line_done

	var line_calls := 0
	var cancellations := 0
	var requests: Array[Reply] = []

	func run_line(_line: Dictionary) -> void:
		line_calls += 1
		await line_done

	func run_options(_options: Array) -> int:
		var request := Reply.new()
		requests.append(request)
		var index: int = await request.given
		return index

	func cancel_options() -> void:
		cancellations += 1


var _failures := 0
var _results: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(10).timeout.connect(_timeout)
	await _demo(0, "함께도착")
	await _demo(1, "혼자도착")
	var program: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	if program is Dictionary:
		await _race_and_stage(program)
		_check(_results == [{"ending": "정답"}], "선택 경합을 거쳐 엔딩까지 한 번 완료한다")
		await _immediate_choices()
		_all_abstain()
		await _showcase_choice_context()
	else:
		_check(false, "표시 시험 자료를 읽을 수 있다")
	# 오디오 서버가 재생 종료를 처리할 시간을 준다.
	await create_timer(0.3).timeout
	if _failures == 0:
		print("대사 표시 검사 통과")
	quit(0 if _failures == 0 else 1)


func _demo(index: int, ending: String) -> void:
	if change_scene_to_packed(ViewScene) != OK:
		_check(false, "대사 표시 씬을 열 수 있다")
		return
	await scene_changed
	var view := current_scene as View
	if not _check(view != null, "대사 표시 씬이 열렸다"):
		return
	var panel: Control = view.get_node("Dialogue")
	var body: Label = panel.get_node("Line/Margin/Text/Body")
	var speaker: Label = panel.get_node("Line/Margin/Text/Speaker")
	var advance: Button = panel.get_node("Line/Margin/Text/Advance")
	if not _check(body.is_visible_in_tree(), "준비된 시험 대본이 시작된다"):
		return
	_check(not speaker.visible, "서술에서 이름표를 숨긴다")
	_check(body.text.begins_with("갈림길에 도착했다."), "한국어 대사 원문을 표시한다")
	_check(body.visible_characters < body.get_total_character_count(), "처음에는 글자가 일부만 보인다")
	advance.pressed.emit()
	advance.pressed.emit()
	_check(
		body.visible_characters == -1 and body.is_visible_in_tree(), "첫 클릭과 중복 입력 뒤에도 같은 대사에 머문다"
	)
	await process_frame
	advance.pressed.emit()
	var options := _buttons(view)
	if not _check(options != null, "시작 선택창이 보인다"):
		return
	await process_frame
	_check(_choice_columns_separated(panel), "새 게임의 첫 질문과 선택지 영역이 겹치지 않는다")
	var labels := options.get_children().map(func(button: Button) -> String: return button.text)
	if not _check(
		labels == ["길을 물어본다.", "혼자 찾아본다.", "시연용 견본 길로 들어간다."], "기존 두 선택지 뒤에 시연 견본을 한국어로 표시한다"
	):
		return
	options.get_child(index).pressed.emit()
	_check(body.is_visible_in_tree() and view.status.text.is_empty(), "선택한 갈래의 대사를 표시한다")
	await process_frame
	advance.pressed.emit()
	await process_frame
	advance.pressed.emit()
	_check(
		view.status.text == "엔딩" and view._history.current["event"]["값"] == ending,
		"시험 대본의 엔딩 " + ending
	)


func _race_and_stage(program: Dictionary) -> void:
	var translation := Translation.new()
	translation.locale = "ko"
	translation.add_message("엔딩제목_정답", "먼 길")
	translation.add_message("view_name_a", "가의 이름")
	translation.add_message("view_line", "표시 시험 대사입니다.")
	TranslationServer.add_translation(translation)

	var view := _new_view()
	var panel: Control = view.get_node("Dialogue")
	var stage: Part = view.get_node("Stage")
	var fast := Probe.new()
	var slow := Probe.new()
	view.add_child(fast)
	view.add_child(slow)
	view.parts.append_array([fast, slow])
	_play(view, program)

	var nameplate: Label = panel.get_node("Line/Margin/Text/Speaker")
	var body: Label = panel.get_node("Line/Margin/Text/Body")
	var advance: Button = panel.get_node("Line/Margin/Text/Advance")
	_check(nameplate.visible and nameplate.text == "가의 이름", "화자 이름을 번역한다")
	panel._process(0.1)
	_check(body.visible_characters == 3, "기본 속도 초당 30자로 표시한다")
	_check(fast.line_calls == 1 and slow.line_calls == 1, "모든 부품에서 대사를 동시에 시작한다")
	var before: Dictionary = stage.snapshot()
	var background: Color = stage.get_node("Backdrop").color
	var music: AudioStreamWAV = stage.get_node("Music").stream
	_check(before["background"] == "복도" and before["music"] == "아침", "배경과 음악을 적용한다")
	_check(music != null and music.loop_mode == AudioStreamWAV.LOOP_FORWARD, "음악을 반복 재생한다")
	_check(_at(stage, 4, 1.0 / 3.0) and _at(stage, 5, 2.0 / 3.0), "인물 둘을 등장 순서대로 배치한다")

	advance.pressed.emit()
	await process_frame
	advance.pressed.emit()
	fast.line_done.emit()
	_check(fast.requests.is_empty(), "모든 부품이 대사를 끝낼 때까지 기다린다")
	slow.line_done.emit()
	var options := _buttons(view)
	if _check(options != null and options.get_child_count() == 2, "숨은 항목을 빼고 선택 번호를 센다"):
		_check(panel._choice_previous.text == body.text, "일반 선택 중 직전 대사를 읽을 수 있다")
		var stale_button: Button = options.get_child(0)
		_check(
			stage.snapshot()["expressions"]["가"] == "웃음" and _at(stage, 4, 1.0 / 3.0),
			"표정을 바꿔도 위치를 유지한다"
		)
		fast.requests[0].given.emit(1)
		_check(slow.cancellations == 1, "첫 응답 확정 후 나머지 부품을 취소한다")
		_check(
			before["order"] == ["가", "나"] and before["expressions"]["가"] == "기본",
			"반환한 무대 상태는 독립된 사본이다"
		)
		_check(_at(stage, 5, 0.5), "퇴장 뒤 남은 인물을 중앙에 배치한다")
		_check(stage.get_node("Backdrop").color != background, "배경을 교체한다")
		_check(stage.get_node("Music").stream != music, "음악을 교체한다")
		var sounds: Node = stage.get_node("Sound")
		_check(sounds.get_child_count() == 2, "연속 효과음을 각각 재생한다")
		for player: AudioStreamPlayer in sounds.get_children():
			_check(player.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "효과음은 한 번만 재생한다")
		slow.requests[0].given.emit(1)
		stale_button.pressed.emit()
		_check(_results.is_empty() and slow.requests.size() == 2, "이전 대기점의 늦은 응답은 다음 선택에 반영되지 않는다")

		options = _buttons(view)
		if _check(options != null, "두 번째 선택을 기다린다"):
			_check(panel._choice_previous.text == "직전 선택 · second", "연속 선택에서 방금 고른 항목을 보여 준다")
			var button: Button = options.get_child(0)
			var rival: Button = options.get_child(1)
			fast.requests[1].given.emit(99)
			_check(_results.is_empty(), "목록 밖 번호는 선택으로 확정하지 않는다")
			button.pressed.emit()
			button.pressed.emit()
			rival.pressed.emit()
			slow.requests[1].given.emit(1)
			_check(view.status.text == "엔딩 · 먼 길", "엔딩 ID 대신 번역한 제목을 표시한다")
			_check(
				stage.snapshot()["order"] == ["나", "가"] and _at(stage, -1, 2.0 / 3.0),
				"재등장한 인물을 맨 뒤에 배치한다"
			)
			_check(not stage.snapshot().has("sound"), "일회성 효과음을 무대 상태에 남기지 않는다")
	view.queue_free()
	TranslationServer.remove_translation(translation)


func _showcase_choice_context() -> void:
	var data := View.SlotRestore.read_program(View.PROGRAM_PATH)
	if not _check(not data.has("error"), "선택 문맥에 쓸 시연 대본을 읽는다"):
		return
	var program: Dictionary = data["program"]
	program["entry"] = "시연나루"
	_add_choice_context_routes(program["scenes"])
	var view := _new_view()
	var path := "user://view-choice-clue-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	view.clues_path = path
	view.playback_settings.instant_text = true
	view.play(program)
	var panel: Control = view.get_node("Dialogue")
	var advance: Button = panel.get_node("Line/Margin/Text/Advance")
	advance.pressed.emit()
	var options := _buttons(view)
	if _check(options != null and options.get_child_count() == 2, "단서를 얻고 갈림길에 닿는다"):
		var finish: Button = options.get_child(0)
		var explore: Button = options.get_child(1)
		_check(
			(
				panel._choice_question.text == "갈림길에서 어디로 갈까요?"
				and panel._choice_previous.text == view.tr("시연_표식획득")
				and finish.text == view.tr("시연_마침선택")
				and explore.text == view.tr("시연_표식선택")
				and _badge(finish) == "견본 종료"
				and _badge(explore) == "단서로 열린 길"
			),
			"갈림길의 질문, 직전 관찰, 견본 종료 및 단서 표시를 읽을 수 있다"
		)
		_check(
			explore.has_focus() and explore.get_node(explore.focus_neighbor_top) == finish,
			"진행에 먼저 초점을 두고 위 방향으로 견본 종료를 고를 수 있다"
		)
		explore.pressed.emit()
		await process_frame
		advance.pressed.emit()
		await _check_deck_context(view, panel)
	view.free()
	if FileAccess.file_exists(path):
		_check(DirAccess.remove_absolute(path) == OK, "시험 단서 파일을 정리한다")


func _add_choice_context_routes(scenes: Dictionary) -> void:
	# 고정 견본은 숨은 길에서 바로 비무로 간다. 상대 선택까지 이어지는 대기점을 붙인다.
	var routes: Array = scenes["시연기억길"][1]["값"]
	routes.resize(3)
	routes[2]["이동"] = "시연덱선택"
	for key: String in ["강호시연_선택", "시연_비무장행", "강호시연_도전"]:
		routes.append({"글": key})
	scenes["시연덱선택"] = [
		{
			"op": "선택",
			"값":
			[
				{"글": "비무_소멸형", "이동": "시연소멸형"},
				{"글": "비무_연쇄형", "이동": "시연연쇄형"},
				{"글": "비무_누적형", "이동": "시연누적형"},
			]
		}
	]
	for scene: String in ["시연소멸형", "시연연쇄형", "시연누적형"]:
		scenes[scene] = [{"op": "선택", "값": [{"글": "정공형 상대"}]}]


func _check_deck_context(view: View, panel: Control) -> void:
	var options := _buttons(view)
	if not _check(options != null and options.get_child_count() == 6, "숨은 길의 여섯 선택지를 유지한다"):
		return
	await process_frame
	_check(
		(
			panel._context_panel.position.y >= panel.size.y * 0.6
			and panel._options.position.y >= panel.size.y * 0.6
		),
		"문맥과 선택지가 인물 표시 영역 아래에 놓인다"
	)
	options.get_child(2).pressed.emit()
	options = _buttons(view)
	if not _check(options != null and options.get_child_count() == 3, "덱 선택을 연다"):
		return
	options.get_child(2).pressed.emit()
	_check(
		(
			panel._choice_question.text == "어떤 상대와 비무할까요?"
			and panel._choice_previous.text == "고른 덱 · 누적형"
		),
		"상대를 고를 때 선택한 덱 이름을 함께 표시한다"
	)
	if not _check(view.rewind(), "상대 선택에서 덱 선택으로 돌아간다"):
		return
	options = _buttons(view)
	if _check(options != null and options.get_child_count() == 3, "되감기 뒤 덱을 다시 고른다"):
		options.get_child(1).pressed.emit()
		_check(panel._choice_previous.text == "고른 덱 · 연쇄형", "새로 고른 덱으로 문맥을 갱신한다")
		var point := view._history.current
		var loaded := _resume_choice(view._program, point, view._clues)
		await process_frame
		var resumed: Control = loaded.get_node("Dialogue")
		_check(
			_choice_columns_separated(resumed) and resumed._choice_previous.text == "고른 덱 · 연쇄형",
			"새 화면을 이어하기로 열면 고른 덱과 상대 선택지가 각 영역에 보인다"
		)
		loaded.free()
		await _check_resumed_checkpoint_layout(point["stage"])


func _check_resumed_checkpoint_layout(stage: Dictionary) -> void:
	var keys := ["중앙 고리", "작은 손잡이"]
	var program := {
		"characters": {},
		"scenes":
		{
			"수문":
			[
				{"op": "복귀점", "값": "시연수문"},
				{"op": "선택", "값": [{"글": keys[0]}, {"글": keys[1]}]},
			]
		},
	}
	var history := View.History.new()
	var cursor := {"scene": "수문", "index": 1}
	history.arrive(cursor, cursor, {}, stage, {"op": "선택", "options": keys})
	history.current["regression_notice"] = ["시연수문방향"]
	history.current["current_checkpoint"] = "시연수문"
	history.current["checkpoint_refs"] = {"시연수문": {}}
	var view := _resume_choice(program, history.current, {"시연수문방향": true})
	await process_frame
	var panel: Control = view.get_node("Dialogue")
	var rect: Rect2 = panel._options.get_rect()
	_check(
		(
			panel.get_node("Regression").visible
			and not panel._context_panel.visible
			and is_equal_approx(rect.position.x, panel.size.x * panel.Wall.SIDE)
			and is_equal_approx(rect.end.x, panel.size.x * (1 - panel.Wall.SIDE))
		),
		"수문 복귀점으로 바로 이어 하면 기억 안내와 함께 선택지가 가운데에 놓인다"
	)
	view.free()


func _resume_choice(program: Dictionary, point: Dictionary, clues: Dictionary) -> View:
	var history := View.History.new()
	history.current = point.duplicate(true)
	var view := ViewScene.instantiate() as View
	(
		view
		. prepare_slot_start(
			{
				"program": program,
				"history": history,
				"clues": clues,
				"clue_store": null,
				"store": null,
			}
		)
	)
	root.add_child(view)
	return view


func _choice_columns_separated(panel: Control) -> bool:
	var options: Control = panel._options
	var context: Control = panel._context_panel
	return options.visible and context.visible and options.position.x > context.get_rect().end.x


func _badge(button: Button) -> String:
	return button.get_child(0).text if button.get_child_count() == 1 else ""


func _immediate_choices() -> void:
	var view := _new_view()
	var first := ImmediateChoice.new()
	var second := ImmediateChoice.new()
	first.choice = 1
	second.choice = 0
	view.add_child(first)
	view.add_child(second)
	view.parts.assign([first, second])
	var choice := await view._run_options(["first", "second"])
	_check(choice == 1 and first.calls == 1 and second.calls == 1, "동기 응답도 먼저 도착한 번호를 사용한다")
	view.queue_free()


func _all_abstain() -> void:
	var view := _new_view()
	var silent := Part.new()
	view.add_child(silent)
	view.parts.assign([view.get_node("Stage"), silent])
	var program := {
		"entry": "시작",
		"variables": {},
		"characters": {},
		"scenes":
		{
			"시작": [{"op": "선택", "값": [{"글": "first"}]}, {"op": "엔딩", "값": "오답"}],
		}
	}
	_results.clear()
	_play(view, program)
	_check(_results.size() == 1 and _results[0].has("error"), "모든 응답이 -1이면 즉시 실패한다")
	var slow := Probe.new()
	view.add_child(slow)
	view.parts.append(slow)
	_results.clear()
	_play(view, program)
	_check(_results.is_empty(), "아직 답하지 않은 부품이 있으면 대기한다")
	slow.requests[0].given.emit(-1)
	_check(_results.size() == 1 and _results[0].has("error"), "마지막 부품이 포기하는 즉시 실패한다")
	view.queue_free()


func _play(view: View, program: Dictionary) -> void:
	_results.append(await view.play(program))


func _new_view() -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	root.add_child(view)
	return view


func _buttons(view: View) -> VBoxContainer:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	return margin.get_child(0) as VBoxContainer if margin.get_child_count() else null


func _at(stage: Control, child_index: int, fraction: float) -> bool:
	var actor := stage.get_child(child_index) as Label
	return actor != null and absf(actor.get_rect().get_center().x - stage.size.x * fraction) <= 1.0


func _timeout() -> void:
	push_error("표시 시험이 대기점을 완료하지 못했습니다.")
	quit(1)


func _check(condition: bool, label: String) -> bool:
	if not condition:
		_failures += 1
		push_error(label)
	return condition
