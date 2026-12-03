extends SceneTree

const Playback = preload("res://dialogue/playback.gd")
const Screen = preload("res://scenes/dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const Stage = preload("res://scenes/dialogue/stage.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const KEY := "reduce_shake_flash"
const SHAKE := {"종류": "흔들림", "시간": 1000, "폭": 20}
const FLASH := {"종류": "번쩍임", "시간": 1000, "밝기": 70, "색": "#FFFFFF"}
const FADE := {"종류": "전환", "시간": 1000, "배경": "밤", "색": "#000000"}
const CHOICE := {"op": "선택", "값": [{"글": "pick"}]}
const END := {"op": "엔딩", "값": "끝"}

var _directory := ProjectSettings.globalize_path("res://../build/tmp").simplify_path().path_join(
	"stage-effect-accessibility-%d" % OS.get_process_id()
)
var _system: SystemSettings
var _view: View
var _stage: Stage
var _panel: Control
var _line: Control
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not _check(DirAccess.make_dir_recursive_absolute(_directory) == OK, "시험 경로를 만든다"):
		quit(1)
		return
	_system = root.get_node("DialogueSystemSettings")
	_settings_round_trip()
	var reduced := await _playthrough(true, 1)
	_check(_system.change(KEY, false), "줄이기 설정을 끈다")
	var normal := await _playthrough(false, 2)
	_check(reduced == normal, "두 설정에서 대사 순서, 대기 완료 횟수와 슬롯 바이트가 같다")

	_check(_system.load_from(""), "스킵 시험은 설정 파일을 쓰지 않는다")
	for reduce: bool in [false, true]:
		_check(_system.change(KEY, reduce), "스킵 시험의 줄이기 설정을 적용한다")
		await _skip_during_wait(Playback.SkipMode.ALL_LINES)
		await _skip_during_wait(Playback.SkipMode.READ_ONLY)
	_system.load_from("")
	for filename: String in ["settings.json", "1.json", "2.json"]:
		_check(DirAccess.remove_absolute(_directory.path_join(filename)) == OK, "정리: " + filename)
	_check(DirAccess.remove_absolute(_directory) == OK, "시험 경로를 정리한다")
	if _failures == 0:
		print("무대 연출 접근성 검사 통과")
	quit(0 if _failures == 0 else 1)


func _settings_round_trip() -> void:
	var path := _directory.path_join("settings.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "이전 버전 설정 파일을 연다"):
		return
	var legacy := {
		"version": 1,
		"characters_per_second": 30,
		"instant_text": false,
		"auto_advance": false,
		"auto_delay": 2,
		"skip_mode": 0,
	}
	_check(file.store_string(JSON.stringify(legacy)), "줄이기 키가 없는 이전 설정을 쓴다")
	file.close()

	_check(_system.load_from(""), "설정 파일이 없는 초기 상태를 읽는다")
	_check(_system.value(KEY) == false, "새 설정의 줄이기는 기본 꺼짐이다")
	_check(_system.load_from(path), "줄이기 키가 없는 이전 파일을 읽는다")
	_new_view()
	var screen := _open_settings()
	_check(not screen._reduce_shake_flash.button_pressed, "이전 설정은 줄이기를 꺼서 표시한다")
	screen._reduce_shake_flash.button_pressed = true
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(saved is Dictionary and saved.get(KEY) == true, "설정 화면에서 켜면 논릿값을 저장한다")
	screen.hide()
	_view.free()

	# 시작할 때와 같은 로드 경로를 다시 실행하고 새 진행 화면을 만든다.
	_check(_system.load_from("") and _system.value(KEY) == false, "메모리의 설정을 초기화한다")
	_check(_system.load_from(path) and _system.value(KEY) == true, "저장 파일에서 다시 켠다")
	_new_view()
	screen = _open_settings()
	_check(screen._reduce_shake_flash.button_pressed, "다시 시작한 화면에서 켜짐을 표시한다")
	screen.hide()
	_view.free()


func _playthrough(reduce: bool, slot: int) -> Dictionary:
	_new_view()
	await process_frame
	_view.playback_settings.instant_text = true
	_view.playback_settings.auto_advance = true
	(
		_view
		. play(
			_program(
				[
					_effect(SHAKE),
					_effect(FLASH, true),
					_effect(FADE),
					_effect(FLASH),
					_effect(SHAKE, true),
					_say("first"),
					_say("second"),
					END,
				]
			),
			"accessibility-test"
		)
	)

	var completions: Array[String] = []
	_finish_wait("flash", "shake", reduce, completions)
	var fade := _active("background")
	if fade != null:
		fade.tween.custom_step(0.25)
		_check(is_equal_approx(_stage._transition.color.a, 0.5), "전환막은 두 설정에서 그대로 표시한다")
	_finish_wait("shake", "flash", reduce, completions)
	_check(completions == ["flash", "shake"], "번쩍임·흔들림 대기가 하나씩만 완료된다")
	_check(_stage._effects.has("flash"), "대사를 시작한 뒤에도 병행 번쩍임은 이어진다")

	_panel.set_process(false)
	var lines := [_visible_line()]
	_check(lines == ["first"], "두 대기 뒤 첫 대사를 표시한다")
	_view._save_slot(slot)
	var bytes := FileAccess.get_file_as_bytes(_directory.path_join("%d.json" % slot))
	_check(not bytes.is_empty(), "병행 연출 중 실제 슬롯을 저장한다")
	_tick(10.0)
	_check(_visible_line() == "first", "연출을 마친 프레임에는 대사를 넘기지 않는다")
	await process_frame
	_tick(1.9)
	_check(_visible_line() == "first", "대사 표시 뒤 자동 진행 대기 시간을 채운다")
	_tick(0.2)
	lines.append(_visible_line())
	_check(lines == ["first", "second"], "자동 진행은 다음 대사를 한 번 표시한다")
	await process_frame
	_tick(2.1)
	_check(_view._history.current.get("event", {}).get("op") == "엔딩", "자동 진행으로 엔딩에 도착한다")
	_check(completions == ["flash", "shake"], "진행을 마쳐도 대기 완료가 중복되지 않는다")
	_view.free()
	return {"lines": lines, "completions": completions, "slot": bytes}


func _finish_wait(
	channel: String, parallel: String, reduce: bool, completions: Array[String]
) -> void:
	var waiting := _active(channel)
	var running := _active(parallel)
	if waiting == null or running == null:
		return
	waiting.completed.connect(completions.append.bind(channel))
	var before := completions.size()
	var point := _view._effect_wait

	waiting.tween.custom_step(0.25)
	running.tween.custom_step(0.25)
	_check_visuals(reduce)
	if not reduce and channel == "flash":
		_check(_system.change(KEY, true), "연출 도중 줄이기를 켠다")
		_check_visuals(true)
		_check(_view._effect_wait == point, "설정 변경은 현재 대기를 끝내지 않는다")
		_check(_system.change(KEY, false), "대기 중 줄이기를 다시 끈다")
	waiting.tween.custom_step(0.74)
	_check(
		not _line.visible and _view._effect_wait == point and completions.size() == before,
		"1초 대기가 0.99초에는 완료되지 않는다: " + channel
	)
	waiting.tween.custom_step(0.02)
	_check(
		completions.size() == before + 1 and _view._effect_wait != point,
		"1초를 채우면 현재 대기를 한 번 끝낸다: " + channel
	)


func _check_visuals(reduce: bool) -> void:
	if reduce:
		_check(_stage.position.x == 0.0, "줄이기가 켜지면 흔들림 변위가 0이다")
		_check(_stage._flash.color.a == 0.0, "줄이기가 켜지면 번쩍임 막 불투명도가 0이다")
	else:
		_check(not is_zero_approx(_stage.position.x), "줄이기가 꺼지면 흔들림을 표시한다")
		_check(is_equal_approx(_stage._flash.color.a, 0.35), "줄이기가 꺼지면 번쩍임을 표시한다")


func _skip_during_wait(mode: Playback.SkipMode) -> void:
	_new_view()
	_view.playback_settings.instant_text = true
	_view.playback_settings.skip_mode = mode
	_view._read_history.confirm("read")
	(
		_view
		. play(
			_program(
				[
					_effect(FADE),
					_say("intro"),
					_effect(SHAKE, true),
					_effect(FLASH, true),
					_say("read"),
					_say("unread"),
					CHOICE,
					END,
				]
			)
		)
	)
	_panel.set_process(false)
	await process_frame
	_line.get_node("Margin/Text/Advance").pressed.emit()
	var shake := _active("shake")
	var fade := _active("background")
	if shake != null and fade != null:
		var pending := shake.tween
		var parallel := fade.tween
		var skip: Button = _panel.get_node("PlaybackControls/Skip")
		skip.button_pressed = true
		_check(not pending.is_valid() and _visible_line() == "read", "스킵으로 대기와 후속 연출을 건너뛴다")
		if mode == Playback.SkipMode.READ_ONLY:
			_check(parallel.is_valid(), "읽은 대사 스킵은 앞서 시작한 연출을 유지한다")
		else:
			_check(not parallel.is_valid(), "전체 스킵은 앞서 시작한 연출도 끝낸다")
		_panel.set_process(false)
		await process_frame
		_tick(0.01)
		_check(_visible_line() == "unread", "스킵 중에도 대사 순서를 유지한다")
		await process_frame
		_tick(0.01)
		if mode == Playback.SkipMode.READ_ONLY:
			_check(_visible_line() == "unread" and not skip.button_pressed, "읽지 않은 대사에 멈춘다")
		else:
			var event: Dictionary = _view._history.current.get("event", {})
			_check(event.get("op") == "선택" and not skip.button_pressed, "전체 스킵은 선택에서 멈춘다")
	_view.free()


func _new_view() -> void:
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.settings_path = _directory.path_join("settings.json")
	_view.slots_path = _directory
	root.add_child(_view)
	_stage = _view.get_node("Stage")
	_panel = _view.get_node("Dialogue")
	_line = _panel.get_node("Line")


func _open_settings() -> Screen:
	_view.get_node("HistoryControls/OpenSettings").pressed.emit()
	return _view.get_node("Settings")


func _visible_line() -> String:
	return _line.get_node("Margin/Text/Body").text if _line.visible else ""


func _tick(delta: float) -> void:
	_panel._process(delta)
	_panel.set_process(false)


func _active(channel: String) -> Stage.EffectPlayback:
	var effect: Stage.EffectPlayback = _stage._effects.get(channel)
	if not _check(effect != null and effect.tween != null, "재생 중인 연출: " + channel):
		return null
	return effect


func _program(commands: Array) -> Dictionary:
	return {"entry": "시작", "variables": {}, "characters": {}, "scenes": {"시작": commands}}


func _effect(value: Dictionary, waits := false) -> Dictionary:
	return {"op": "무대 연출", "값": value.merged({"기다림": waits})}


func _say(key: String) -> Dictionary:
	return {"op": "대사", "인물": null, "글": key}


func _check(condition: bool, label: String) -> bool:
	if not condition:
		push_error(label)
		_failures += 1
	return condition
