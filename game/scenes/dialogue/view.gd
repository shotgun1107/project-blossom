extends Control

signal title_requested

const Format = preload("res://dialogue/format.gd")
const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const ClueStore = preload("res://dialogue/clues.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Runner = preload("res://dialogue/runner.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
const ModuleCall = preload("res://scenes/dialogue/module_call.gd")
const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const PropPopup = preload("res://scenes/dialogue/prop_popup.gd")
const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")
const PROGRAM_PATH := "res://generated/dialogue/program.json"
const READ_PATH := "user://read.json"
const CLUES_PATH := "user://clues.json"
const SETTINGS_PATH := "user://settings.json"
const SLOTS_PATH := "user://saves"
const EFFECT_SAVE_ERROR := "무대 연출을 기다리는 동안에는 저장할 수 없습니다."
const POPUP_SAVE_ERROR := PropPopup.SAVE_ERROR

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
var _module_call: ModuleCall
var _prepared_module: ModuleCheckpoint.Prepared
var _running := false
var _restoring := false
var _leaving := false
var _waiting_for_clue_retry := false

@onready var parts: Array[Part] = [$Stage, $Dialogue]
@onready var status: Label = $Status
@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings
@onready var _skip: Button = $Dialogue/PlaybackControls/Skip
@onready var _popup: PropPopup = $PropPopup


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


func _unhandled_input(event: InputEvent) -> void:
	# 최상위 PASS인 이 뷰는 빈 영역 클릭이 부모 GUI에서 소비되지 않게 한다.
	var call := _module_call
	if (
		call == null
		or not call.input_ready
		or _restoring
		or call.lines_playing
		or call.answered
		or $Slots.visible
		or $Settings.visible
		or $Backlog.visible
		or not _module_is_live(call)
		or not call.scene.has_method(&"handle_play_input")
	):
		return
	if call.accepts_input(event, get_viewport().gui_get_focus_owner() is BaseButton):
		call.scene.call(&"handle_play_input", event)


func play_file(path: String) -> Dictionary:
	var data := SlotRestore.read_program(path)
	if data.has("error"):
		return data
	return await play(data["program"], data["hash"])


func prepare_slot_start(saved: Dictionary) -> void:
	_program = saved["program"]
	_slot_store = saved["store"]
	_history = saved["history"]
	_prepared_module = saved.get("prepared")
	_clue_store = saved["clue_store"]
	_clues = saved["clues"]


static func read_slot_start(path: String, directory: String, slot: int) -> Dictionary:
	return SlotRestore.read_start(path, directory, slot)


func _show_read_error(message: String) -> void:
	$ReadError.text = message


func _open_settings() -> void:
	$Settings.open(playback_settings)


func _change_setting(key: String, value: Variant) -> void:
	if key == "auto_advance" and _module_call != null:
		# 조각의 자동 진행은 본편 설정을 바꾸지 않는다.
		playback_settings.auto_advance = value
	elif _settings_store.change(playback_settings, key, value):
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
	if _popup.point != null:
		_skip.set_pressed_no_signal(false)
		return
	if not enabled or _leaving or _restoring or _module_call != null:
		return
	if _skipping(Playback.SkipMode.ALL_LINES):
		$Stage.finish_effects()
	elif _effect_segment != null and _skip_read_segment(_effect_segment):
		$Stage.finish_effects(_effect_segment.effect_group)


func _return_to_title() -> void:
	if _leaving:
		return
	if autosave_enabled and not _save_auto_slot():
		if _module_call == null:
			$Dialogue.stop_playback()
		return
	_leaving = true
	var point: WaitPoint = _cancel_module()
	if point == null:
		point = _stage_wait()
	if point != null:
		point.invalidated = true
	$Stage.cancel_effects()
	if point != null:
		point.complete()
	title_requested.emit()


func _exit_tree() -> void:
	_leaving = true
	var point: WaitPoint = _cancel_module()
	if point == null and is_instance_valid(_popup):
		point = _popup.point
	if point != null:
		point.invalidated = true
		point.complete()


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
	if _clue_store == null or _restoring or _waiting_for_clue_retry:
		return false
	var use_current := (
		_module_call != null or _popup.point != null or _history.current.has("module")
	)
	if not use_current and _history.previous.is_empty():
		return false
	var target: Dictionary = _history.current if use_current else _history.previous.back()
	if target.is_empty():
		return false
	var error := SlotRestore.refresh_choice(_program, target, _clues)
	if not error.is_empty():
		$SaveMessage.text = "되감기 · " + error
		return false
	if target.has("module"):
		var checked := ModuleCheckpoint.prepare(_program, target, "entry")
		if not ModuleCheckpoint.is_prepared(checked.get("prepared")):
			status.text = checked.get("error", ModuleCheckpoint.PREPARE_ERROR)
			return false
		_prepared_module = checked["prepared"]
	if not use_current:
		_history.rewind()
	_restore_current()
	return true


func _save_block_reason() -> String:
	if _stage_wait() != null:
		return POPUP_SAVE_ERROR if _popup.point != null else EFFECT_SAVE_ERROR
	var call := _module_call
	if call != null:
		if call.lines_playing:
			return "대사 조각 재생 중에는 저장할 수 없습니다."
		if not call.entry.is_empty() and not call.answered and _module_is_live(call):
			if ModuleCheckpoint.can_save(call.scene):
				return ""
		return "플레이 모듈 진행 중에는 저장할 수 없습니다. 저장 가능한 단계가 아닙니다."
	if _history.current.has("module"):
		return "플레이 모듈의 결과 처리 중에는 저장할 수 없습니다."
	return ""


func _write_slot(slot: int) -> String:
	var reason := _save_block_reason()
	if not reason.is_empty():
		return reason
	if _module_call == null:
		var unavailable := not _slots_available() or _clue_store == null
		if slot == SlotStore.AUTO and (unavailable or _history.current.is_empty()):
			return ""
		return _slot_store.save_slot(slot, _history)
	if not _slots_available():
		return "플레이 모듈을 저장할 슬롯 경로와 실행 대본이 필요합니다."
	var call := _module_call
	return ModuleCheckpoint.save_active(
		_slot_store, slot, _history, call.entry, call.scene, call.backlog
	)


func _save_slot(slot: int) -> void:
	if not _can_use_slots():
		return
	var error := _write_slot(slot)
	$Slots.show_message("슬롯 %d에 저장했습니다." % slot if error.is_empty() else error)


func _load_slot(slot: int) -> void:
	if not _can_use_slots() or (_module_owns_input() and slot in [SlotStore.AUTO, SlotStore.QUICK]):
		return
	var error := _restore_slot(slot)
	if error.is_empty():
		$Slots.hide()
	else:
		$Slots.show_message(error)


func _restore_slot(slot: int) -> String:
	var result := SlotRestore.load_resume(_slot_store, _program, slot, _clues)
	if result.has("error"):
		return result["error"]
	_prepared_module = result.get("prepared")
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
	var error := _write_slot(SlotStore.QUICK)
	$SaveMessage.text = "빠른 저장을 마쳤습니다." if error.is_empty() else error


func _quick_load() -> void:
	if _popup.point == null and _can_quick_access():
		$SaveMessage.text = _restore_slot(SlotStore.QUICK)


func _save_auto_slot() -> bool:
	var error := _write_slot(SlotStore.AUTO)
	if not error.is_empty():
		$SaveMessage.text = error
	return error.is_empty()


func _on_slots_visibility_changed() -> void:
	$Dialogue.set_process(not $Slots.visible and $Dialogue/Line.visible)
	if _popup.point != null:
		return
	if $Slots.visible:
		if _module_call != null:
			_module_call.input_presses.clear()
	elif _module_owns_input():
		# 닫기 직후의 새 Enter는 슬롯 열기 버튼이 아니라 모듈에 전달한다.
		for viewport: Viewport in [get_viewport(), $Slots]:
			var focus := viewport.gui_get_focus_owner()
			if focus != null:
				focus.release_focus()
	elif not $Dialogue.focus_current():
		$HistoryControls/OpenSlots.grab_focus()


func _restore_current(in_run := false) -> void:
	$SaveMessage.text = ""
	_restoring = true
	var point: WaitPoint = _cancel_module()
	if point != null:
		status.text = ""
	else:
		point = _stage_wait()
		if point == null:
			point = _wait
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
	elif not in_run:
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
		if event["op"] == "플레이":
			# 저장용 current와 달리, 진행 중에는 직전 대본 대기점을 되감기 앵커로 둔다.
			_history.current = {} if _history.previous.is_empty() else _history.previous.pop_back()
			var progress := await _step_to_wait(current["cursor"], current["state"], null, current)
			error = progress.get("error", "")
			restored = progress.get("restored", false)
			continue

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
			var step := await _step_to_wait(current["next_cursor"], current["state"], choice_key)
			error = step.get("error", "")
			restored = step.get("restored", false)

	_running = false
	if _leaving:
		return {"cancelled": true}
	_skip.set_pressed_no_signal(false)
	_update_history_controls()
	status.text = error
	return {"error": error}


func _step_to_wait(
	cursor: Variant, state: Dictionary, choice_key: Variant = null, resume: Dictionary = {}
) -> Dictionary:
	var segment := Playback.Segment.new(_program, cursor, state, choice_key, _clues)
	var entering_scene: bool = (
		_history.current.is_empty()
		if resume.is_empty()
		else resume["module"]["scene_autosave_pending"]
	)
	var source := _history.current if resume.is_empty() else resume
	var backlog: Array = source.get("backlog", []).duplicate()
	var context := History.checkpoint_context(source)
	var regress := SlotRestore.regress.bind(_program, _slot_store, context)
	var initial_stage: Dictionary = $Stage.snapshot()
	var pending := _history
	var declaration := {}
	var error := ""
	while true:
		var result := segment.take_step(regress)
		if result.has("history"):
			_history = result["history"]
			_restore_current(true)
			return {"restored": true}
		if not result.get("ok", false):
			error = SlotRestore.wait_error(declaration, result["error"])
			break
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
						_prepare_line(event)
					var next := SlotRestore.with_next(pending, context.duplicate(true))
					next.current["backlog"] = backlog
					next.arrive(
						result["from"], result["cursor"], result["state"], $Stage.snapshot(), event
					)
					if not declaration.is_empty():
						error = SlotRestore.capture_checkpoint(_slot_store, next, declaration)
						if not error.is_empty():
							break
					_history = next
					if autosave_enabled and entering_scene and event["op"] != "엔딩":
						_save_auto_slot()
					return {}
				"복귀점":
					declaration = result
				"플레이":
					_history = pending
					var returned := await _play_module(result, backlog, resume, entering_scene)
					resume = {}
					if not returned.has("cursor"):
						return returned
					if returned.has("entry"):
						pending = SlotRestore.with_next(_history, returned["entry"])
					segment = Playback.Segment.new(
						_program, returned["cursor"], returned["state"], null, _clues
					)
				"등장", "퇴장", "배경", "음악", "효과음", "무대 연출":
					var interrupted := await _play_stage_change(event, segment)
					if not interrupted.is_empty():
						return interrupted
		# 이동·분기 뒤 연출이나 단서 재시도를 거쳐도 첫 입력 대기점에서만 저장한다.
		var next: Variant = result["cursor"]
		entering_scene = entering_scene or (next != null and next["index"] == 0)
	$Dialogue.stop_playback()
	$Stage.restore(_history.current.get("stage", initial_stage), _program["characters"])
	return {"error": error}


func _prepare_line(line: Dictionary) -> void:
	var characters: Dictionary = _program["characters"]
	var actor: Variant = line["인물"]
	line["name_key"] = "" if actor == null else characters[actor]["이름"]
	if not line.has("substitutions"):
		var values := Format.capture(tr(line["글"]), characters, tr)
		if not values.is_empty():
			line["substitutions"] = values


func _play_module(
	waiting_step: Dictionary, backlog: Array, resume: Dictionary, entering_scene: bool
) -> Dictionary:
	var request: Dictionary = waiting_step["event"]["값"]
	var id: String = request["모듈"]
	var module: Dictionary = _program["modules"][id]
	var scene: Node
	if resume.is_empty():
		var created := ModuleCheckpoint.instantiate(module, id)
		if created.has("error"):
			return created
		scene = created["scene"]
	else:
		if not ModuleCheckpoint.is_prepared(_prepared_module):
			return {"error": ModuleCheckpoint.PREPARE_ERROR}
		scene = _prepared_module.take_scene()
		_prepared_module = null

	var call := ModuleCall.new(scene, playback_settings.auto_advance, backlog)
	_module_call = call
	$Dialogue.stop_playback()
	$Settings.hide()
	_update_history_controls()
	scene.tree_exiting.connect(_on_module_exiting.bind(call))
	$ModuleHost.add_child(scene)
	if not call.invalidated:
		scene.connect(&"finished", _on_module_finished.bind(call, waiting_step))
		if scene.has_signal(&"request_lines"):
			scene.connect(
				&"request_lines", _on_module_lines_requested.bind(call, module.get("대사조각", []))
			)
		if resume.is_empty():
			var entry_backlog := backlog.duplicate(true)
			scene.call(&"start", request["인자"].duplicate(true))
			if module.has("저장판") and _module_is_live(call):
				var entry: Variant = ModuleCheckpoint.capture(scene)
				if entry == null:
					_cancel_module()
					return {"error": "플레이 모듈 %s의 진입 사본은 JSON 객체여야 합니다." % id}
				call.entry = ModuleCheckpoint.entry_point(
					waiting_step,
					$Stage.snapshot(),
					entry_backlog,
					module["저장판"],
					entry,
					entering_scene
				)
				call.entry.merge(History.checkpoint_context(_history.current))
		else:
			call.entry = ModuleCheckpoint.entry_only(resume)
		if _module_is_live(call):
			if not call.entry.is_empty():
				scene.connect(&"save_allowed_changed", _on_module_save_allowed.bind(call))
				call.save_allowed = ModuleCheckpoint.can_save(scene)
			# 입력은 진입 사본을 고정하거나 복원한 씬을 붙인 뒤에만 전달한다.
			call.input_ready = true
			_update_history_controls()
	if not call.done:
		await call.completed
	if call.invalidated:
		return call.result if call.result.has("error") else {"restored": not _leaving}

	_module_call = null
	scene.queue_free()
	if not call.entry.is_empty():
		call.result["entry"] = call.entry
	status.text = ""
	playback_settings.auto_advance = call.resume_auto
	$Dialogue.sync_playback_controls()
	_update_history_controls()
	return call.result


func _on_module_save_allowed(allowed: bool, call: ModuleCall) -> void:
	if _module_is_live(call):
		call.save_allowed = allowed
		_update_history_controls()


func _on_module_lines_requested(id: String, call: ModuleCall, allowed: Array) -> void:
	if not _module_is_live(call):
		return
	if id not in allowed:
		status.text = "이 플레이 모듈에 등록되지 않은 대사 조각입니다: %s" % id
		return
	if call.lines_playing or call.answered:
		status.text = "대사 조각 재생 또는 결과 반환 중에는 새 조각을 요청할 수 없습니다."
		return
	var scene := call.scene
	if not (scene.has_method(&"pause_for_lines") and scene.has_method(&"resume_after_lines")):
		status.text = "대사 조각을 요청하려면 pause_for_lines와 resume_after_lines가 필요합니다."
		return
	var lines: Array = _program["scenes"].get(id, [])
	if lines.is_empty():
		status.text = "대사 조각에 표시할 줄이 없습니다: %s" % id
		return
	status.text = ""
	call.lines_playing = true
	call.input_presses.clear()
	scene.call(&"pause_for_lines")
	if _module_is_live(call):
		_play_module_lines(lines, call)


func _play_module_lines(lines: Array, call: ModuleCall) -> void:
	for command: Dictionary in lines:
		var line := command.duplicate(true)
		_prepare_line(line)
		(
			call
			. backlog
			. append(
				{
					"name_key": line["name_key"],
					"text_key": line["글"],
					"substitutions": line.get("substitutions", {}).duplicate(true),
				}
			)
		)
		if call.backlog.size() > History.LIMIT:
			call.backlog.pop_front()
		var point := WaitPoint.new(parts.size())
		call.line_wait = point
		_update_history_controls()
		await _run_line(line, point)
		if not _module_is_live(call) or point.invalidated:
			return
	call.line_wait = null
	$Dialogue.stop_playback()
	_update_history_controls()
	# 마지막 입력 이벤트의 처리 중에는 모듈 입력을 열지 않는다.
	_resume_module_after_lines.call_deferred(call)


func _resume_module_after_lines(
	call: ModuleCall, released_frame := -1, released_tick := -1
) -> void:
	if not _module_is_live(call):
		return
	# 놓기 이벤트와 그 입력을 기억하는 프레임·물리 틱까지 조각의 입력이다.
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed(&"ui_accept"):
		released_frame = -1
	elif (
		released_frame == -1
		or Input.is_action_just_pressed(&"ui_accept")
		or Input.is_action_just_released(&"ui_accept")
	):
		released_frame = Engine.get_process_frames()
		# Godot은 입력 변화를 현재 일반 프레임과 다음 물리 틱에 기록한다.
		released_tick = Engine.get_physics_frames() + 1
	if (
		released_frame == -1
		or Engine.get_process_frames() <= released_frame
		or Engine.get_physics_frames() <= released_tick
	):
		get_tree().process_frame.connect(
			_resume_module_after_lines.bind(call, released_frame, released_tick),
			CONNECT_ONE_SHOT | CONNECT_DEFERRED
		)
		return
	_close_backlog()
	call.lines_playing = false
	call.scene.call(&"resume_after_lines")
	if _module_is_live(call):
		call.save_allowed = not call.entry.is_empty() and ModuleCheckpoint.can_save(call.scene)
		_update_history_controls()


func _on_module_finished(bundle: Variant, call: ModuleCall, waiting_step: Dictionary) -> void:
	if _module_call != call or call.invalidated or call.answered:
		return
	if call.lines_playing:
		status.text = "대사 조각 재생 중에는 플레이 모듈 결과를 반환할 수 없습니다."
		return
	call.answered = true
	_update_history_controls()
	# 자식은 부모의 _exit_tree보다 먼저 이탈한다. 이탈·취소 처리가 결과 적용보다 앞서게 한다.
	var snapshot: Variant = bundle.duplicate(true) if bundle is Dictionary else null
	_apply_module_result.call_deferred(snapshot, call, waiting_step)


func _module_is_live(call: ModuleCall) -> bool:
	if _module_call != call or call.invalidated or not is_instance_valid(call.scene):
		return false
	if not call.scene.is_inside_tree():
		return false
	var node := call.scene
	while node != null:
		if node.is_queued_for_deletion():
			return false
		node = node.get_parent()
	return true


func _apply_module_result(bundle: Variant, call: ModuleCall, waiting_step: Dictionary) -> void:
	if not _module_is_live(call):
		return
	if not bundle is Dictionary:
		status.text = "플레이 모듈은 결과 묶음을 반환해야 합니다."
		return
	var result := Runner.step(
		_program, waiting_step["cursor"], waiting_step["state"], bundle, _clues
	)
	if not result["ok"]:
		status.text = result["error"]
		return
	call.result = result
	call.complete()


func _on_module_exiting(call: ModuleCall) -> void:
	if _module_call != call or call.invalidated:
		return
	# 부모의 _exit_tree 시점에는 모듈이 이미 get_tree()를 사용할 수 없다.
	_invalidate_module(call)
	_finish_unexpected_module_exit.call_deferred(call)


func _finish_unexpected_module_exit(call: ModuleCall) -> void:
	# 뷰도 나갔다면 _exit_tree에서 대기를 끝낸다. 모듈만 나간 경우를 따로 알린다.
	if _module_call == call:
		_module_call = null
		call.result = {"error": "플레이 모듈 씬이 결과 없이 닫혔습니다."}
		call.complete()


func _cancel_module() -> ModuleCall:
	var call := _module_call
	_module_call = null
	if call != null and not call.invalidated:
		_invalidate_module(call)
	return call


func _invalidate_module(call: ModuleCall) -> void:
	call.invalidated = true
	if call.lines_playing:
		$Dialogue.stop_playback()
		var point := call.line_wait
		if point != null:
			point.invalidated = true
			$Dialogue.cancel_line()
			point.complete()
			call.line_wait = null
		_close_backlog(false)
	if is_instance_valid(call.scene):
		call.scene.call(&"cancel")
	if is_instance_valid(call.scene):
		call.scene.queue_free()


func _stage_wait() -> WaitPoint:
	return _popup.point if _popup.point != null else _effect_wait


func _play_popup(id: String) -> Dictionary:
	var error := _popup.open_prop(id, _program["assets"])
	if not error.is_empty():
		return {"error": error}
	var resume_auto := playback_settings.auto_advance
	$Dialogue.stop_playback()
	$Slots.hide()
	$Settings.hide()
	_close_backlog(false)
	_update_history_controls()
	if not await _popup.wait_for_close():
		return {"restored": not _leaving}
	$Dialogue.reset_line_input()
	playback_settings.auto_advance = resume_auto
	$Dialogue.sync_playback_controls()
	return {}


func _play_stage_change(event: Dictionary, segment: Playback.Segment) -> Dictionary:
	var characters: Dictionary = _program["characters"]
	if event["op"] != "무대 연출":
		if event["op"] == "등장":
			event["name_key"] = characters[event["값"]["인물"]]["이름"]
		for part in parts:
			part.run_stage(event)
		return {}

	var effect: Dictionary = event["값"]
	if Playback.Segment.is_popup(event):
		return await _play_popup(effect["소품"])
	var instant := _skipping(Playback.SkipMode.ALL_LINES) or _skip_read_segment(segment)
	if instant or not (effect["종류"] == "대기" or effect["기다림"]):
		$Stage.play_effect(effect, characters, Callable(), instant, segment.effect_group)
		return {}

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
	return {"restored": not _leaving} if point.invalidated else {}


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
	var blocked := _clue_store == null or _waiting_for_clue_retry or _popup.point != null
	var in_module := _module_call != null
	var use_current := in_module or _history.current.has("module")
	$HistoryControls/Rewind.disabled = (
		blocked or (_history.current.is_empty() if use_current else _history.previous.is_empty())
	)
	$HistoryControls/OpenBacklog.disabled = blocked or _visible_backlog().is_empty()
	$HistoryControls/OpenSettings.disabled = in_module or _popup.point != null
	var slots_enabled := not blocked and _slots_available()
	$HistoryControls/OpenSlots.disabled = not slots_enabled
	$Dialogue.enable_quick_controls(slots_enabled)
	var can_save := (
		slots_enabled and not (_history.current.is_empty() or _history.current.has("module"))
	)
	if in_module:
		can_save = (
			slots_enabled
			and _module_call.save_allowed
			and not (_module_call.lines_playing or _module_call.answered)
		)
	# 저장판이 없는 대역은 기존처럼 저장 요청을 받아 거절 이유를 표시한다.
	var legacy_request := in_module and _module_call.input_ready and _module_call.entry.is_empty()
	$Slots.set_save_enabled(can_save or (slots_enabled and legacy_request))
	$Dialogue/QuickControls/Save.disabled = not can_save
	# 모듈 입력 중에는 같은 클릭·확인 키를 받을 특수 슬롯 버튼을 포커스에서도 뺀다.
	var module_owns_input := _module_owns_input()
	$Slots.set_special_rows_visible(not module_owns_input)
	$Dialogue/QuickControls.visible = not module_owns_input
	$HistoryControls/ReturnToTitle.visible = (
		not module_owns_input and not title_requested.get_connections().is_empty()
	)


func _module_owns_input() -> bool:
	return _module_call != null and _module_call.line_wait == null


func _visible_backlog() -> Array:
	if _module_call != null:
		return _module_call.backlog if _module_call.line_wait != null else []
	return _history.current.get("backlog", [])


func _open_backlog() -> void:
	var entries := _visible_backlog()
	if entries.is_empty():
		return
	$Dialogue.hide()
	$HistoryControls.hide()
	$Backlog.open(entries)


func _close_backlog(restore_focus := true) -> void:
	if $Backlog.visible:
		$Backlog.hide()
		$HistoryControls.show()
		$Dialogue.show()
		if restore_focus and not $Dialogue.focus_current():
			$HistoryControls/OpenBacklog.grab_focus()


func _run_line(line: Dictionary, point: WaitPoint) -> void:
	for part in parts:
		point.show_line(part, line)
	if $Slots.visible:
		$Dialogue.set_process(false)
	if not point.done and point.pending > 0:
		await point.completed


func _run_options(options: Array, point: WaitPoint = null) -> int:
	if point == null:
		point = WaitPoint.new(parts.size())
	return await point.run_options(parts, options)
