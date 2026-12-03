extends Control

signal title_requested

const Format = preload("res://dialogue/format.gd")
const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const ClueStore = preload("res://dialogue/clues.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const PROGRAM_PATH := "res://generated/dialogue/program.json"
const READ_PATH := "user://read.json"
const CLUES_PATH := "user://clues.json"
const SETTINGS_PATH := "user://settings.json"
const SLOTS_PATH := "user://saves"
const EFFECT_SAVE_ERROR := "무대 연출을 기다리는 동안에는 저장할 수 없습니다."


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
var clues_path := ""
# 실제 게임 세션에서만 장면 진입과 타이틀 복귀를 자동 저장한다.
var autosave_enabled := false
var _settings_store: Settings
var _playback_settings_error := ""
var _slot_store: SlotStore
var _clue_store: ClueStore
var _clues: Dictionary = {}
var _history := History.new()
var _read_history: Playback
var _program: Dictionary
var _wait: WaitPoint
var _effect_wait: WaitPoint
var _effect_segment: Playback.Segment
var _running := false
var _restoring := false
var _leaving := false
var _waiting_for_clue_retry := false

@onready var parts: Array[Part] = [$Stage, $Dialogue]
@onready var status: Label = $Status
@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings
@onready var _skip: Button = $Dialogue/PlaybackControls/Skip


func _ready() -> void:
	# 헤드리스 시험은 경로를 명시한 경우에만 사용자 파일을 사용한다.
	if DisplayServer.get_name() != "headless":
		if read_path.is_empty():
			read_path = READ_PATH
		if settings_path.is_empty():
			settings_path = SETTINGS_PATH
		if slots_path.is_empty():
			slots_path = SLOTS_PATH
		if clues_path.is_empty():
			clues_path = CLUES_PATH
	_settings_store = Settings.new(settings_path)
	_settings_store.settings_error.connect(_show_settings_error)
	_system_settings.settings_error.connect(_sync_settings_error)
	_sync_settings_error(_system_settings.error_message)
	_settings_store.load_into(playback_settings)
	_read_history = Playback.new(read_path)
	_read_history.read_error.connect(_show_read_error)
	_read_history.load_history()
	$Dialogue.configure_playback(playback_settings, _read_history)
	_skip.toggled.connect(_on_skip_toggled)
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
	$HistoryControls/ReturnToTitle.pressed.connect(_return_to_title)
	$HistoryControls/ReturnToTitle.visible = not title_requested.get_connections().is_empty()
	_update_history_controls()
	if not _history.current.is_empty():
		status.text = _load_clues(_program)
		if status.text.is_empty():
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
	if key == "skip_mode":
		_on_skip_toggled(_skip.button_pressed)


func _skipping(mode: Playback.SkipMode) -> bool:
	return _skip.button_pressed and playback_settings.skip_mode == mode


func _skip_read_segment(segment: Playback.Segment) -> bool:
	if not _skipping(Playback.SkipMode.READ_ONLY):
		return false
	var key := segment.next_line_key()
	return not key.is_empty() and _read_history.has_read(key)


func _on_skip_toggled(enabled: bool) -> void:
	if not enabled or _leaving or _restoring:
		return
	if _skipping(Playback.SkipMode.ALL_LINES):
		$Stage.finish_effects()
	elif _effect_segment != null and _skip_read_segment(_effect_segment):
		$Stage.finish_effects(_effect_segment.effect_group)


func _return_to_title() -> void:
	if _leaving:
		return
	# 다음 연출이나 단서 전이가 끝나기 전에는 마지막으로 확정한 대기점만 저장한다.
	if autosave_enabled and not _save_auto_slot():
		$Dialogue.stop_playback()
		return
	_leaving = true
	var point := _effect_wait
	if point != null:
		point.invalidated = true
	$Stage.cancel_effects()
	if point != null:
		point.complete()
	title_requested.emit()


func _show_settings_error(message: String) -> void:
	_playback_settings_error = message
	_sync_settings_error(_system_settings.error_message)
	$Settings.show_error(message)


func _sync_settings_error(system_error: String) -> void:
	$SettingsError.text = (
		system_error if _playback_settings_error.is_empty() else _playback_settings_error
	)


func _load_clues(program: Dictionary) -> String:
	var store := ClueStore.new(clues_path, program.get("clues", {}))
	var loaded := store.load_clues()
	if loaded.has("error"):
		return loaded["error"]
	_clue_store = store
	_clues = loaded["clues"]
	return ""


func play(program: Dictionary, script_hash := "") -> Dictionary:
	if _running:
		return {"error": "이미 대본이 진행 중입니다."}
	var error := _load_clues(program)
	if not error.is_empty():
		status.text = error
		return {"error": error}
	_history = History.new()
	_program = program
	$Dialogue.characters = program["characters"]
	_slot_store = (
		null if script_hash.is_empty() else SlotStore.new(slots_path, program, script_hash)
	)
	_close_backlog()
	$Stage.start_game(program["characters"], program.get("stage_defaults", {}))
	var state: Dictionary = {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var cursor := {"scene": program["entry"], "index": 0}
	_running = true
	var progress := await _step_to_wait(cursor, state)
	return await _run(progress.get("error", ""), progress.get("restored", false))


func rewind() -> bool:
	if _clue_store == null or _restoring or _waiting_for_clue_retry or not _history.rewind():
		return false
	_restore_current()
	return true


func _save_slot(slot: int) -> void:
	if _effect_wait != null:
		$Slots.show_message(EFFECT_SAVE_ERROR)
		return
	if not _can_use_slots():
		return
	var error := _slot_store.save_slot(slot, _history)
	$Slots.show_message("슬롯 %d에 저장했습니다." % slot if error.is_empty() else error)


func _load_slot(slot: int) -> void:
	if not _can_use_slots():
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


func _can_use_slots() -> bool:
	return (
		_slots_available()
		and _clue_store != null
		and not _waiting_for_clue_retry
		and not _restoring
		and not _leaving
	)


func _can_quick_access() -> bool:
	return (
		_can_use_slots()
		and is_visible_in_tree()
		and not ($Slots.visible or $Settings.visible or $Backlog.visible)
	)


func _quick_save() -> void:
	if not _can_quick_access():
		return
	if _effect_wait != null:
		$SaveMessage.text = EFFECT_SAVE_ERROR
		return
	var error := _slot_store.save_slot(SlotStore.QUICK, _history)
	$SaveMessage.text = "빠른 저장을 마쳤습니다." if error.is_empty() else error


func _quick_load() -> void:
	if _can_quick_access():
		$SaveMessage.text = _restore_slot(SlotStore.QUICK)


func _save_auto_slot() -> bool:
	if not _slots_available() or _clue_store == null or _history.current.is_empty():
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
	var point := _effect_wait if _effect_wait != null else _wait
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
	while error.is_empty() and not _leaving:
		if restored:
			$Dialogue.stop_playback()
		_update_history_controls()
		var current := _history.current
		var event: Dictionary = current["event"].duplicate(true)
		if event["op"] == "엔딩":
			_skip.set_pressed_no_signal(false)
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
		if not _leaving:
			$SaveMessage.text = ""
			var progress := await _step_to_wait(
				current["next_cursor"], current["state"], choice_key
			)
			error = progress.get("error", "")
			restored = progress.get("restored", false)

	_running = false
	if _leaving:
		return {"cancelled": true}
	_skip.set_pressed_no_signal(false)
	_update_history_controls()
	status.text = error
	return {"error": error}


func _step_to_wait(cursor: Variant, state: Dictionary, choice_key: Variant = null) -> Dictionary:
	var segment := Playback.Segment.new(_program, cursor, state, choice_key, _clues)
	var characters: Dictionary = _program["characters"]
	var entering_scene := _history.current.is_empty()
	while true:
		var result := segment.take_step()
		if not result["ok"]:
			return {"error": result["error"]}
		var next_clues: Dictionary = result["clues"]
		if next_clues != _clues:
			# 쓰기를 재시도하는 동안 이 전이의 커서와 상태를 그대로 둔다.
			await _save_clues_with_retry(next_clues)
			_clues = next_clues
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
					if not _history.current.is_empty():
						_history.remember_current()
					_history.arrive(
						result["from"], result["cursor"], result["state"], $Stage.snapshot(), event
					)
					if autosave_enabled and entering_scene and event["op"] != "엔딩":
						_save_auto_slot()
					return {}
				"등장", "퇴장", "배경", "음악", "효과음", "무대 연출":
					if not await _play_stage_change(event, segment):
						return {"restored": not _leaving}
		# 이동·분기 뒤 연출이나 단서 재시도를 거쳐도 첫 입력 대기점에서만 저장한다.
		var next: Variant = result["cursor"]
		entering_scene = entering_scene or (next != null and next["index"] == 0)
	return {"error": "대본이 엔딩 없이 끝났습니다."}


func _play_stage_change(event: Dictionary, segment: Playback.Segment) -> bool:
	var characters: Dictionary = _program["characters"]
	if event["op"] != "무대 연출":
		if event["op"] == "등장":
			event["name_key"] = characters[event["값"]["인물"]]["이름"]
		for part in parts:
			part.run_stage(event)
		return true

	var effect: Dictionary = event["값"]
	var instant := _skipping(Playback.SkipMode.ALL_LINES) or _skip_read_segment(segment)
	if instant or not (effect["종류"] == "대기" or effect["기다림"]):
		$Stage.play_effect(effect, characters, Callable(), instant, segment.effect_group)
		return true

	var point := WaitPoint.new(1)
	_effect_wait = point
	_effect_segment = segment
	$Stage.play_effect(
		effect, characters, _on_effect_completed.bind(point), false, segment.effect_group
	)
	if not point.done:
		$Dialogue.sync_playback_controls()
		$Dialogue/PlaybackControls.show()
		_update_history_controls()
		await point.completed
		# 완료 프레임의 입력을 다음 대사에 넘기지 않는다.
		$Dialogue.cancel_line()
		$Dialogue/PlaybackControls.hide()
	_effect_wait = null
	_effect_segment = null
	return not point.invalidated


func _on_effect_completed(point: WaitPoint) -> void:
	if _effect_wait == point and not point.invalidated:
		point.complete()


func _save_clues_with_retry(next: Dictionary) -> void:
	var error := _clue_store.save_clues(_clues, next)
	if error.is_empty():
		return
	var has_wait := not _history.current.is_empty()
	var stage_at_failure: Dictionary = $Stage.snapshot()
	if has_wait:
		$Stage.redraw(_history.current["stage"], _program["characters"])
	$Dialogue.stop_playback()
	_waiting_for_clue_retry = true
	_update_history_controls()
	$RetryClue.show()
	while not error.is_empty():
		status.text = error
		$RetryClue.grab_focus()
		await $RetryClue.pressed
		error = _clue_store.save_clues(_clues, next)
	$RetryClue.hide()
	status.text = ""
	if has_wait:
		$Stage.redraw(stage_at_failure, _program["characters"])
	_waiting_for_clue_retry = false


func _update_history_controls() -> void:
	var blocked := _clue_store == null or _waiting_for_clue_retry
	$HistoryControls/Rewind.disabled = blocked or _history.previous.is_empty()
	$HistoryControls/OpenBacklog.disabled = (
		blocked or _history.current.get("backlog", []).is_empty()
	)
	var slots_enabled := not blocked and _slots_available()
	$HistoryControls/OpenSlots.disabled = not slots_enabled
	$Dialogue.enable_quick_controls(slots_enabled)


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
	if $Slots.visible:
		$Dialogue.set_process(false)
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
