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
	var labels := options.get_children().map(func(button: Button) -> String: return button.text)
	if not _check(
		labels == ["길을 물어본다.", "혼자 찾아본다.", "시연용 견본 길로 들어간다.", "〈감정서 제402호〉 (0장 시험)"],
		"기존 세 선택지 뒤에 0장 시험용 입구를 한국어로 표시한다"
	):
		return
	options.get_child(index).pressed.emit()
	_check(body.is_visible_in_tree() and view.status.text.is_empty(), "선택한 갈래의 대사를 표시한다")
	await process_frame
	advance.pressed.emit()
	await process_frame
	advance.pressed.emit()
	_check(view.status.text == "엔딩 · " + ending, "시험 대본의 엔딩 " + ending)


func _race_and_stage(program: Dictionary) -> void:
	var translation := Translation.new()
	translation.locale = "ko"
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
			var button: Button = options.get_child(0)
			var rival: Button = options.get_child(1)
			fast.requests[1].given.emit(99)
			_check(_results.is_empty(), "목록 밖 번호는 선택으로 확정하지 않는다")
			button.pressed.emit()
			button.pressed.emit()
			rival.pressed.emit()
			slow.requests[1].given.emit(1)
			_check(
				stage.snapshot()["order"] == ["나", "가"] and _at(stage, -1, 2.0 / 3.0),
				"재등장한 인물을 맨 뒤에 배치한다"
			)
			_check(not stage.snapshot().has("sound"), "일회성 효과음을 무대 상태에 남기지 않는다")
	view.queue_free()
	TranslationServer.remove_translation(translation)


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
