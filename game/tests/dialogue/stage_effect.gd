extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const CAST := {"가": {"이름": "가"}, "나": {"이름": "나"}}
const ENTER := {"인물": "가", "표정": "기본", "방향": "왼쪽"}
const EXIT := {"인물": "가", "방향": "오른쪽"}
const FADE := {"배경": "밤", "색": "#123456"}
const FLASH := {"색": "#345678", "밝기": 70}

var _view: View
var _stage: Stage
var _music: AudioStreamPlayer
var _completed: Array[String] = []
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	root.add_child(_view)
	await process_frame
	_stage = _view.get_node("Stage")
	_music = _stage.get_node("Music")
	_instant_and_defaults()
	_visuals_and_wait()
	_actors_and_replacement()
	_music_and_cancellation()
	_skip_reentrancy(true)
	_skip_reentrancy(false)
	_play("대기", 1000)
	var pending: Tween = _stage._effects["wait"].tween
	_view.free()
	_check(not pending.is_valid(), "타이틀로 돌아가 무대를 없애면 연출도 취소된다")
	# 같은 프레임에 시작·정지한 오디오를 엔진이 정리할 시간을 준다.
	await create_timer(0.3).timeout
	if _failures == 0:
		print("무대 연출 검사 통과")
	quit(0 if _failures == 0 else 1)


func _instant_and_defaults() -> void:
	var program: Dictionary = (
		JSON
		. parse_string(
			"""{"entry":"시작","characters":{},"variables":{},"stage_defaults":{"music_volume":35},
		"scenes":{"시작":[{"op":"음악","값":"낮"},{"op":"엔딩","값":"끝"}]}}"""
		)
	)
	_view.play(program)
	_check(_music.playing and _gain(0.35), "새 게임의 기존 음악 명령도 컴파일된 초기 음량을 쓴다")
	_play("음량", 0, {"목표": 0})
	_check(_gain(0.0), "음량 0은 즉시 무음이 된다")
	_play("음악 정지")
	_check(not _music.playing and _music.stream == null, "0ms 정지는 즉시 곡을 멈춘다")
	_play("음량", 0, {"목표": 60})
	_play("음악 시작", 0, {"음악": "아침"})
	_check(_music.playing and _gain(0.6), "무음 중에 바꾼 목표로 0ms 시작을 적용한다")
	var backdrop: ColorRect = _stage.get_node("Backdrop")
	var initial := backdrop.color
	_play("전환", 0, FADE)
	_check(backdrop.color != initial and _alpha("Transition", 0.0), "0ms 전환은 막 없이 배경을 바꾼다")
	_play("대기")
	_play("흔들림", 0, {"폭": 20})
	_play("번쩍임", 0, FLASH)
	_check(_stage.position.x == 0.0 and _alpha("Flash", 0.0), "0ms 흔들림과 번쩍임은 표시되지 않는다")
	_play("등장", 0, ENTER)
	_check(_stage.snapshot()["order"] == ["가"] and _at(_actor("가"), 0.5), "0ms 등장은 중앙에 놓인다")
	_play("퇴장", 0, EXIT)
	_check(_stage.snapshot()["order"].is_empty(), "0ms 퇴장은 인물을 없앤다")
	_check(
		_completed == ["음량", "음악 정지", "음량", "음악 시작", "전환", "대기", "흔들림", "번쩍임", "등장", "퇴장"],
		"모든 0ms 완료는 호출 중에 한 번씩 전달된다"
	)


func _visuals_and_wait() -> void:
	_stage.start_game(CAST, {"music_volume": 40})
	_play("등장", 0, ENTER)
	_completed.clear()
	var backdrop: ColorRect = _stage.get_node("Backdrop")
	var initial := backdrop.color
	var line: Control = _view.get_node("Dialogue/Line")
	var button: Control = _view.get_node("HistoryControls/Rewind")
	line.show()
	var line_position := line.global_position
	var button_position := button.global_position
	var flash: ColorRect = _stage.get_node("Flash")
	var transition: ColorRect = _stage.get_node("Transition")
	_play("전환", 1000, FADE)
	_play("흔들림", 1000, {"폭": 20})
	_play("번쩍임", 1000, FLASH)
	_play("대기", 1000)
	_check(
		_stage.snapshot()["background"] == "밤" and backdrop.color == initial, "전환 시작 때 논리 끝 상태만 바뀐다"
	)
	_step("background", 0.25)
	_check(_alpha("Transition", 0.5) and backdrop.color == initial, "전환막이 먼저 무대를 덮는다")
	_step("background", 0.26)
	_check(backdrop.color != initial and _alpha("Transition", 0.98), "완전히 덮은 뒤 배경을 바꾼다")
	_step("shake", 1.0 / 12.0)
	_step("flash", 0.5)
	_step("wait", 0.5)
	_check(is_equal_approx(_stage.position.x, _stage.size.x * 0.2), "폭은 무대 너비를 기준으로 한다")
	_check(
		_alpha("Flash", 0.7) and Color(flash.color, 1.0) == Color("#345678"),
		"번쩍임의 최고 불투명도와 색을 적용한다"
	)
	_check(
		(
			line.global_position == line_position
			and button.global_position == button_position
			and flash.global_position.is_equal_approx(transition.global_position)
			and is_zero_approx(flash.global_position.x)
			and flash.is_greater_than(_actor("가"))
			and line.is_greater_than(flash)
			and button.is_greater_than(flash)
			and flash.mouse_filter == Control.MOUSE_FILTER_IGNORE
		),
		"대사창과 버튼은 고정되고, 무대의 막은 UI 아래에 그려진다"
	)
	_check(_completed.is_empty(), "대기와 시각 연출은 중간에 완료되지 않는다")
	_step("background", 0.5)
	_step("shake", 1.0)
	_step("flash", 0.51)
	_check(_completed == ["전환", "흔들림", "번쩍임"], "서로 다른 대상의 연출은 대기 중에도 끝난다")
	_step("wait", 0.51)
	_check(_completed.back() == "대기" and _completed.size() == 4, "대기는 지정 시간이 지나 한 번만 완료된다")
	_check(
		(
			_stage.position.x == 0.0
			and _alpha("Transition", 0.0)
			and _alpha("Flash", 0.0)
			and _at(_actor("가"), 0.5)
		),
		"흔들림·막은 사라지고 배경 전환은 인물 배치를 유지한다"
	)


func _actors_and_replacement() -> void:
	_completed.clear()
	_play("등장", 1000, ENTER.merged({"인물": "나", "방향": "오른쪽"}, true))
	var actor := _actor("나")
	_check(
		actor.position.x >= _stage.size.x and _at(_actor("가"), 1.0 / 3.0), "새 인물은 지정한 가장자리에서 들어온다"
	)
	_step("actors", 0.5)
	_check(actor.position.x < _stage.size.x and not _at(actor, 2.0 / 3.0), "등장이 중간 위치를 그린다")
	var stale: Tween = _stage._effects["actors"].tween
	_play("등장", 1000, ENTER.merged({"인물": "나", "표정": "웃음"}, true))
	stale.finished.emit()
	_check(
		(
			_at(actor, 2.0 / 3.0)
			and _stage.snapshot()["expressions"]["나"] == "웃음"
			and _completed.is_empty()
		),
		"같은 배치의 이전 등장을 정리한 뒤 재등장은 제자리에서 표정만 바꾼다"
	)
	_step("actors", 1.01)
	var leaving := _actor("가")
	var start := leaving.position.x
	_play("퇴장", 1000, EXIT)
	_check(
		_stage.snapshot()["order"] == ["나"] and _at(actor, 0.5) and leaving.visible,
		"퇴장 시작 때 논리 끝 배치가 정해진다"
	)
	_step("actors", 0.5)
	_check(leaving.position.x > start and leaving.visible, "퇴장 중에는 지정한 가장자리로 이동한다")
	_stage.run_stage({"op": "등장", "값": ENTER, "name_key": "가"})
	_check(not leaving.visible and _at(_actor("가"), 2.0 / 3.0), "v0 등장도 퇴장을 끝 상태로 정리하고 시작한다")
	_play("퇴장", 1000, EXIT)
	_step("actors", 1.01)
	_check(_stage.snapshot()["order"] == ["나"] and _at(actor, 0.5), "퇴장이 끝나면 남은 인물이 중앙에 선다")
	_play("퇴장", 1000, EXIT)
	_check(_completed == ["등장", "퇴장", "퇴장"], "없는 인물의 퇴장은 즉시 완료된다")


func _music_and_cancellation() -> void:
	_completed.clear()
	_stage.run_stage({"op": "음악", "값": "기존"})
	var old_stream := _music.stream
	_play("음악 시작", 1000, {"음악": "새 곡"})
	_check(_music.playing and _music.stream != old_stream and _gain(0.0), "새 곡이 이전 곡을 끊고 무음에서 시작한다")
	_step("music", 0.5)
	_check(_gain(0.2), "선형 진폭으로 목표 음량까지 페이드한다")
	_play("음량", 1000, {"목표": 80})
	_check(_gain(0.4), "음량 명령은 이전 페이드인의 끝 값에서 시작한다")
	_step("music", 0.5)
	_check(_gain(0.6), "새 목표 음량으로 선형 조절한다")
	_play("음악 정지", 1000)
	_check(
		_stage.snapshot()["music"].is_empty() and _music.playing and _gain(0.8), "페이드아웃 중에는 곡을 유지한다"
	)
	_step("music", 1.01)
	_check(_gain(0.0) and not _music.playing and _music.stream == null, "정지 끝에서 무음으로 곡을 끊는다")
	_play("음악 시작", 1000, {"음악": "다음"})
	_play("전환", 1000, FADE)
	_play("대기", 1000)
	_stage.finish_effects()
	_check(
		_gain(0.8) and _music.playing and _alpha("Transition", 0.0), "끝 상태로 보내면 목표 음량을 유지하고 막을 걷는다"
	)
	_check(_completed == ["음악 정지", "음악 시작", "전환", "대기"], "건너뛰기는 현재 연출만 완료시킨다")
	_play("번쩍임", 1000, FLASH)
	var stale: Tween = _stage._effects["flash"].tween
	_step("flash", 0.4)
	_stage.restore({}, CAST)
	stale.finished.emit()
	_check(
		_alpha("Flash", 0.0) and _stage._effects.is_empty() and not _music.playing,
		"복원은 재생을 취소하고 막과 곡을 지운다"
	)
	_check(_completed.size() == 4, "취소된 재생의 늦은 완료를 무시한다")


func _skip_reentrancy(reset_stage: bool) -> void:
	_completed.clear()
	var restart := func() -> void:
		if reset_stage:
			_stage.start_game(CAST, {"music_volume": 40})
		_play("대기", 1000, {}, _completed.append.bind("새 대기"))
	_play("전환", 1000, FADE, restart)
	_play("대기", 1000, {}, _completed.append.bind("옛 대기"))
	_stage.finish_effects()
	var reason := "새 게임" if reset_stage else "같은 대상 교체"
	_check(_completed.is_empty(), "%s 이후 옛 대기의 완료를 전달하지 않는다" % reason)
	if not _check(_stage._effects.has("wait"), "%s 이후 새 대기는 계속 재생된다" % reason):
		return
	_step("wait", 0.5)
	_check(_completed.is_empty(), "콜백에서 시작한 대기도 지정 시간보다 일찍 끝나지 않는다")
	_step("wait", 0.51)
	_stage.finish_effects()
	_check(_completed == ["새 대기"], "새 대기는 자기 완료만 한 번 전달한다")


func _play(kind: String, duration := 0, extra := {}, on_completed := Callable()) -> void:
	var value := {"종류": kind, "시간": duration}.merged(extra)
	if kind != "대기":
		value["기다림"] = false
	var command := {"op": "무대 연출", "값": value}
	var program := {"scenes": {"시작": [command, {"op": "엔딩", "값": "끝"}]}}
	var result := Runner.step(program, {"scene": "시작", "index": 0}, {})
	if not _check(result["ok"] and result["event"] == command, "실행기가 연출 이벤트를 낸다: " + kind):
		return
	var complete := on_completed if on_completed.is_valid() else _completed.append.bind(kind)
	_stage.play_effect(result["event"]["값"], CAST, complete)


func _step(channel: String, seconds: float) -> void:
	_stage._effects[channel].tween.custom_step(seconds)


func _actor(id: String) -> Label:
	return _stage._actors[id]["label"]


func _at(actor: Label, fraction: float) -> bool:
	return is_equal_approx(actor.get_rect().get_center().x, _stage.size.x * fraction)


func _gain(expected: float) -> bool:
	return is_equal_approx(_music.volume_linear, expected)


func _alpha(node_name: String, expected: float) -> bool:
	return is_equal_approx(_stage.get_node(node_name).color.a, expected)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
