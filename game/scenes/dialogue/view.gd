extends Control

const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const Runner = preload("res://dialogue/runner.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const PROGRAM_PATH := "res://generated/dialogue/program.json"
const READ_PATH := "user://read.json"
const SETTINGS_PATH := "user://settings.json"

class WaitPoint:
	signal completed

	var pending: int
	var winner: Part
	var choice := -1
	var dispatching := true
	var done := false
	var invalidated := false
	var is_options := false

	func _init(count: int) -> void:
		pending = count

	func complete() -> void:
		if done:
			return
		done = true
		completed.emit()


@export var autostart := true

var playback_settings := Playback.Settings.new()
var read_path := ""
var settings_path := ""
var _settings_store: Settings
var _history := History.new()
var _program: Dictionary
var _wait: WaitPoint
var _running := false
var _rewinding := false

@onready var parts: Array[Part] = [$Stage, $Dialogue]
@onready var status: Label = $Status


func _ready() -> void:
	# 헤드리스 시험은 경로를 명시한 경우에만 사용자 파일을 사용한다.
	if DisplayServer.get_name() != "headless":
		if read_path.is_empty():
			read_path = READ_PATH
		if settings_path.is_empty():
			settings_path = SETTINGS_PATH
	_settings_store = Settings.new(settings_path)
	_settings_store.settings_error.connect(_show_settings_error)
	_settings_store.load_into(playback_settings)
	var read_history := Playback.new(read_path)
	read_history.read_error.connect(_show_read_error)
	read_history.load_history()
	$Dialogue.configure_playback(playback_settings, read_history)
	$Dialogue.setting_changed.connect(_change_setting)
	$Settings.setting_changed.connect(_change_setting)
	$HistoryControls/OpenSettings.pressed.connect(_open_settings)
	$HistoryControls/Rewind.pressed.connect(rewind)
	$HistoryControls/OpenBacklog.pressed.connect(_open_backlog)
	$Backlog/Layout/Close.pressed.connect(_close_backlog)
	_update_history_controls()
	if autostart:
		var file := FileAccess.open(PROGRAM_PATH, FileAccess.READ)
		if file == null:
			status.text = "시험 대본을 먼저 변환해 주세요."
			return
		var parser := JSON.new()
		if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
			status.text = "시험 대본을 읽을 수 없습니다."
			return
		play(parser.data)


func _show_read_error(message: String) -> void:
	$ReadError.text = message


func _open_settings() -> void:
	$Settings.open(playback_settings)


func _change_setting(key: String, value: Variant) -> void:
	if _settings_store.change(playback_settings, key, value):
		_show_settings_error("")
	$Dialogue.sync_playback_controls()
	$Settings.sync_controls()


func _show_settings_error(message: String) -> void:
	$SettingsError.text = message
	$Settings.show_error(message)


func play(program: Dictionary) -> Dictionary:
	if _running:
		return {"error": "이미 대본이 진행 중입니다."}
	_history = History.new()
	_program = program
	_close_backlog()
	$Stage.restore({}, program["characters"])
	var state: Dictionary = {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var cursor := {"scene": program["entry"], "index": 0}
	return await _run(_step_to_wait(cursor, state))


func rewind() -> bool:
	if _rewinding or not _history.rewind():
		return false
	_rewinding = true
	var point := _wait
	if point != null:
		point.invalidated = true
	_close_backlog()
	$Dialogue.cancel_line()
	if point != null and point.is_options:
		for part in parts:
			part.cancel_options()
	$Stage.restore(_history.current["stage"], _program["characters"])
	if point != null:
		point.complete()
	else:
		_run("", true)
	_rewinding = false
	return true


func _run(error: String, restored := false) -> Dictionary:
	_running = true
	status.text = ""
	while error.is_empty():
		if restored:
			$Dialogue.stop_playback()
		_update_history_controls()
		var current := _history.current
		var event: Dictionary = current["event"].duplicate(true)
		if event["op"] == "엔딩":
			_running = false
			status.text = "엔딩 · %s" % event["값"]
			return {"ending": event["값"]}

		var point := WaitPoint.new(parts.size())
		_wait = point
		var choice_key: Variant = null
		if event["op"] == "대사":
			event["restored"] = restored
			await _run_line(event, point)
		else:
			var options: Array = event["options"]
			var choice := await _run_options(options, point)
			if choice != -1:
				choice_key = options[choice]
		_wait = null
		restored = point.invalidated
		if restored:
			continue
		if event["op"] == "선택" and choice_key == null:
			error = "선택지를 처리할 화면 응답이 없습니다."
			break
		_history.remember_current()
		error = _step_to_wait(current["next_cursor"], current["state"], choice_key)

	_running = false
	_update_history_controls()
	status.text = error
	return {"error": error}


func _step_to_wait(cursor: Variant, state: Dictionary, choice_key: Variant = null) -> String:
	var characters: Dictionary = _program["characters"]
	while cursor != null:
		var result := Runner.step(_program, cursor, state, choice_key)
		if not result["ok"]:
			return result["error"]
		var next_cursor: Variant = result["cursor"]
		state = result["state"]
		choice_key = null
		var event: Variant = result["event"]
		if event != null:
			match event["op"]:
				"대사", "선택", "엔딩":
					if event["op"] == "대사":
						var actor: Variant = event["인물"]
						event["name_key"] = "" if actor == null else characters[actor]["이름"]
					_history.arrive(cursor, next_cursor, state, $Stage.snapshot(), event)
					return ""
				"등장", "퇴장", "배경", "음악", "효과음":
					if event["op"] == "등장":
						event["name_key"] = characters[event["값"]["인물"]]["이름"]
					for part in parts:
						part.run_stage(event)
		cursor = next_cursor
	return "대본이 엔딩 없이 끝났습니다."


func _update_history_controls() -> void:
	$HistoryControls/Rewind.disabled = _history.previous.is_empty()
	$HistoryControls/OpenBacklog.disabled = _history.current.get("backlog", []).is_empty()


func _open_backlog() -> void:
	var entries: Array = _history.current.get("backlog", [])
	if entries.is_empty():
		return
	$Dialogue.hide()
	$HistoryControls.hide()
	$Backlog.open(entries)


func _close_backlog() -> void:
	if $Backlog.visible:
		$Backlog.hide()
		$HistoryControls.show()
		$Dialogue.show()
		if not $Dialogue.focus_current():
			$HistoryControls/OpenBacklog.grab_focus()


func _run_line(line: Dictionary, point: WaitPoint) -> void:
	for part in parts:
		_show_line(part, line, point)
	if not point.done and point.pending > 0:
		await point.completed


func _show_line(part: Part, line: Dictionary, point: WaitPoint) -> void:
	await part.run_line(line)
	if point.invalidated:
		return
	point.pending -= 1
	if point.pending == 0:
		point.complete()


func _run_options(options: Array, point: WaitPoint = null) -> int:
	if point == null:
		point = WaitPoint.new(parts.size())
	point.is_options = true
	for part in parts:
		_ask_part(part, options, point)
	point.dispatching = false
	_finish_options(point)
	if not point.done:
		await point.completed
	return point.choice


func _ask_part(part: Part, options: Array, point: WaitPoint) -> void:
	# 부품 구현에 따라 즉시 반환하거나 입력을 기다린다.
	var choice: int = await part.call(&"run_options", options)
	if point.invalidated or point.done or point.winner != null:
		return
	point.pending -= 1
	if choice >= 0 and choice < options.size():
		point.choice = choice
		point.winner = part
	_finish_options(point)


func _finish_options(point: WaitPoint) -> void:
	if point.invalidated or point.dispatching or point.done:
		return
	if point.winner == null and point.pending > 0:
		return
	if point.winner != null:
		# 취소가 동기 응답을 내도 먼저 확정한 응답만 사용한다.
		for part in parts:
			if part != point.winner:
				part.cancel_options()
	point.complete()
