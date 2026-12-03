extends Control

signal title_requested

const Format = preload("res://dialogue/format.gd")
const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const Runner = preload("res://dialogue/runner.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const PROGRAM_PATH := "res://generated/dialogue/program.json"
const READ_PATH := "user://read.json"
const SETTINGS_PATH := "user://settings.json"
const SLOTS_PATH := "user://saves"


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

var program_path := PROGRAM_PATH
var playback_settings := Playback.Settings.new()
var read_path := ""
var settings_path := ""
var slots_path := ""
# 실제 게임 세션을 여는 화면에서 장면 진입 자동 저장을 켠다.
var autosave_on_scene_entry := false
var _settings_store: Settings
var _playback_settings_error := ""
var _slot_store: SlotStore
var _history := History.new()
var _program: Dictionary
var _wait: WaitPoint
var _running := false
var _restoring := false

@onready var parts: Array[Part] = [$Stage, $Dialogue]
@onready var status: Label = $Status
@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings


func _ready() -> void:
	# 헤드리스 시험은 경로를 명시한 경우에만 사용자 파일을 사용한다.
	if DisplayServer.get_name() != "headless":
		if read_path.is_empty():
			read_path = READ_PATH
		if settings_path.is_empty():
			settings_path = SETTINGS_PATH
		if slots_path.is_empty():
			slots_path = SLOTS_PATH
	_settings_store = Settings.new(settings_path)
	_settings_store.settings_error.connect(_show_settings_error)
	_system_settings.settings_error.connect(_sync_settings_error)
	_sync_settings_error(_system_settings.error_message)
	_settings_store.load_into(playback_settings)
	var read_history := Playback.new(read_path)
	read_history.read_error.connect(_show_read_error)
	read_history.load_history()
	$Dialogue.configure_playback(playback_settings, read_history)
	$Dialogue.setting_changed.connect(_change_setting)
	$Dialogue.quick_save_requested.connect(_quick_save)
	$Dialogue.quick_load_requested.connect(_quick_load)
	$Settings.setting_changed.connect(_change_setting)
	$HistoryControls/OpenSettings.pressed.connect(_open_settings)
	$HistoryControls/OpenSlots.pressed.connect($Slots.open)
	$Slots.save_requested.connect(_save_slot)
	$Slots.load_requested.connect(_load_slot)
	$Slots.visibility_changed.connect(_on_slots_visibility_changed)
	$HistoryControls/Rewind.pressed.connect(rewind)
	$HistoryControls/OpenBacklog.pressed.connect(_open_backlog)
	$Backlog/Layout/Close.pressed.connect(_close_backlog)
	$HistoryControls/ReturnToTitle.pressed.connect(title_requested.emit)
	$HistoryControls/ReturnToTitle.visible = not title_requested.get_connections().is_empty()
	_update_history_controls()
	if not _history.current.is_empty():
		$Dialogue.characters = _program["characters"]
		_restore_current()
	elif autostart:
		var result := await play_file(program_path)
		if result.has("error"):
			status.text = result["error"]


func _unhandled_key_input(event: InputEvent) -> void:
	if not _can_quick_access():
		return
	if event.is_action_pressed(&"quick_save"):
		_quick_save()
	elif event.is_action_pressed(&"quick_load"):
		_quick_load()
	else:
		return
	get_viewport().set_input_as_handled()


func play_file(path: String) -> Dictionary:
	var data := _read_program(path)
	if data.has("error"):
		return data
	return await play(data["program"], data["hash"])


func prepare_slot_start(saved: Dictionary) -> void:
	_program = saved["program"]
	_slot_store = saved["store"]
	_history = saved["history"]


static func read_slot_start(path: String, directory: String, slot: int) -> Dictionary:
	var data := _read_program(path)
	if data.has("error"):
		return data
	var store := SlotStore.new(directory, data["program"], data["hash"])
	var result := store.load_slot(slot)
	if result.has("error"):
		return result
	return {"program": data["program"], "store": store, "history": result["history"]}


static func _read_program(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "시험 대본을 먼저 변환해 주세요."}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "시험 대본을 읽을 수 없습니다."}
	var hash_context := HashingContext.new()
	if hash_context.start(HashingContext.HASH_SHA256) != OK or hash_context.update(bytes) != OK:
		return {"error": "실행 대본의 해시를 계산할 수 없습니다."}
	return {"program": parser.data, "hash": hash_context.finish().hex_encode()}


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
	_playback_settings_error = message
	_sync_settings_error(_system_settings.error_message)
	$Settings.show_error(message)


func _sync_settings_error(system_error: String) -> void:
	$SettingsError.text = (
		system_error if _playback_settings_error.is_empty() else _playback_settings_error
	)


func play(program: Dictionary, script_hash := "") -> Dictionary:
	if _running:
		return {"error": "이미 대본이 진행 중입니다."}
	_history = History.new()
	_program = program
	$Dialogue.characters = program["characters"]
	_slot_store = (
		null if script_hash.is_empty() else SlotStore.new(slots_path, program, script_hash)
	)
	_close_backlog()
	$Stage.restore({}, program["characters"])
	var state: Dictionary = {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var cursor := {"scene": program["entry"], "index": 0}
	return await _run(_step_to_wait(cursor, state))


func rewind() -> bool:
	if _restoring or not _history.rewind():
		return false
	_restore_current()
	return true


func _save_slot(slot: int) -> void:
	var error := _slot_store.save_slot(slot, _history)
	$Slots.show_message("슬롯 %d에 저장했습니다." % slot if error.is_empty() else error)


func _load_slot(slot: int) -> void:
	if _restoring:
		return
	var error := _restore_slot(slot)
	if error.is_empty():
		$Slots.hide()
	else:
		$Slots.show_message(error)


func _restore_slot(slot: int) -> String:
	var result := _slot_store.load_slot(slot)
	if result.has("error"):
		return result["error"]
	_history = result["history"]
	_restore_current()
	return ""


func _slots_available() -> bool:
	return _slot_store != null and not slots_path.is_empty()


func _can_quick_access() -> bool:
	return (
		_slots_available()
		and is_visible_in_tree()
		and not _restoring
		and not ($Slots.visible or $Settings.visible or $Backlog.visible)
	)


func _quick_save() -> void:
	if _can_quick_access():
		var error := _slot_store.save_slot(SlotStore.QUICK, _history)
		$SaveMessage.text = "빠른 저장을 마쳤습니다." if error.is_empty() else error


func _quick_load() -> void:
	if _can_quick_access():
		$SaveMessage.text = _restore_slot(SlotStore.QUICK)


func save_before_title() -> bool:
	if _save_auto_slot():
		return true
	$Dialogue.stop_playback()
	return false


func _save_auto_slot() -> bool:
	if not _slots_available() or _history.current.is_empty():
		return true
	var error := _slot_store.save_slot(SlotStore.AUTO, _history)
	if not error.is_empty():
		$SaveMessage.text = error
	return error.is_empty()


func _on_slots_visibility_changed() -> void:
	$Dialogue.set_process(not $Slots.visible and $Dialogue/Line.visible)
	if not $Slots.visible and not $Dialogue.focus_current():
		$HistoryControls/OpenSlots.grab_focus()


func _restore_current() -> void:
	$SaveMessage.text = ""
	_restoring = true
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
	_restoring = false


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
		$SaveMessage.text = ""
		_history.remember_current()
		error = _step_to_wait(current["next_cursor"], current["state"], choice_key)

	_running = false
	_update_history_controls()
	status.text = error
	return {"error": error}


func _step_to_wait(cursor: Variant, state: Dictionary, choice_key: Variant = null) -> String:
	var characters: Dictionary = _program["characters"]
	var entering_scene := _history.current.is_empty()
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
						if not event.has("substitutions"):
							var values := Format.capture(tr(event["글"]), characters, tr)
							if not values.is_empty():
								event["substitutions"] = values
					_history.arrive(cursor, next_cursor, state, $Stage.snapshot(), event)
					if autosave_on_scene_entry and entering_scene and event["op"] != "엔딩":
						_save_auto_slot()
					return ""
				"등장", "퇴장", "배경", "음악", "효과음":
					if event["op"] == "등장":
						event["name_key"] = characters[event["값"]["인물"]]["이름"]
					for part in parts:
						part.run_stage(event)
		# 실행기가 이동·분기 목적지의 첫 명령으로 커서를 옮긴다.
		entering_scene = entering_scene or (next_cursor != null and next_cursor["index"] == 0)
		cursor = next_cursor
	return "대본이 엔딩 없이 끝났습니다."


func _update_history_controls() -> void:
	$HistoryControls/Rewind.disabled = _history.previous.is_empty()
	$HistoryControls/OpenBacklog.disabled = _history.current.get("backlog", []).is_empty()
	$HistoryControls/OpenSlots.disabled = not _slots_available()
	$Dialogue.enable_quick_controls(_slots_available())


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
