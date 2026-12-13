extends Control

signal title_requested

const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const ClueStore = preload("res://dialogue/clues.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const Runner = preload("res://dialogue/runner.gd")
const ModuleCheckpoint = preload("res://scenes/dialogue/module_checkpoint.gd")
const ModuleCall = preload("res://scenes/dialogue/module_call.gd")
const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const WuxiaRoute = preload("res://scenes/dialogue/wuxia_route.gd")
const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const Restore = preload("res://scenes/dialogue/view.restore.gd")
const Progress = preload("res://scenes/dialogue/view.progress.gd")
const Confirm = preload("res://scenes/common/confirm.gd")
const PropPopup = preload("res://scenes/dialogue/prop_popup.gd")
const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")
const Ending = preload("res://scenes/dialogue/ending.gd")
const Backlog = preload("res://scenes/dialogue/backlog.gd")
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
@onready var _ending: Ending = $Dialogue/Ending
@onready var _confirm: Confirm = $Confirm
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
	$Slots.save_directory = slots_path
	$SaveMessageTimer.timeout.connect(_show_save_message.bind(""))
	_settings_store = Settings.new(settings_path)
	_settings_store.settings_error.connect(_show_settings_error)
	_system_settings.settings_error.connect(_sync_settings_error)
	_sync_settings_error(_system_settings.error_message)
	_settings_store.load_into(playback_settings)
	_read_history = Playback.new(read_path)
	_read_history.read_error.connect(_show_read_error)
	_read_history.load_history()
	$Dialogue.configure_playback(playback_settings, _read_history)
	$Dialogue.set_playback_available(false)
	_skip.toggled.connect(_on_skip_toggled)
	$Dialogue.setting_changed.connect(_change_setting)
	$Dialogue.regression_visibility_changed.connect(
		func(shown: bool) -> void: $Stage.set_actors_visible(not shown)
	)
	$Dialogue.quick_save_requested.connect(_quick_save)
	$Dialogue.quick_load_requested.connect(_quick_load)
	$Settings.setting_changed.connect(_change_setting)
	$HistoryControls/OpenSettings.pressed.connect(_open_settings)
	$HistoryControls/OpenSlots.pressed.connect($Slots.open)
	$Slots.save_requested.connect(_save_slot.bind(true))
	$Slots.load_requested.connect(_load_slot.bind(true))
	$Settings.visibility_changed.connect(_on_menu_visibility_changed.bind($Settings))
	$Slots.visibility_changed.connect(_on_menu_visibility_changed.bind($Slots))
	_confirm.visibility_changed.connect(_on_menu_visibility_changed.bind(_confirm))
	$HistoryControls/Rewind.pressed.connect(rewind)
	$HistoryControls/OpenBacklog.pressed.connect(_open_backlog)
	$Backlog/Layout/Close.pressed.connect(_close_backlog)
	$HistoryControls/ReturnToTitle.pressed.connect(
		_ask_confirmation.bind(Confirm.RETURN_TO_TITLE, _return_to_title)
	)
	if OS.is_debug_build():
		add_child(load("res://scenes/dev/jump.gd").new())
	_update_history_controls()
	if not _history.current.is_empty():
		$Dialogue.characters = _program["characters"]
		_restore_current()
	elif autostart:
		var result := await play_file(program_path)
		if result.has("error"):
			status.text = result["error"]


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if _confirm.visible or $Slots.visible or $Settings.visible or _popup.point != null:
			return
		if $Backlog.visible:
			_close_backlog()
		elif _module_call != null and _module_call.can_play() and _module_call.scene is Control:
			_module_call.scene.grab_focus()
		else:
			$Dialogue.focus_current()
	elif event.is_action_pressed(&"quick_save"):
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
		or _restoring
		or $Slots.visible
		or $Settings.visible
		or $Backlog.visible
		or _confirm.visible
		or event.is_action(&"quick_save")
		or event.is_action(&"quick_load")
	):
		return
	call.forward_input(event, get_viewport().gui_get_focus_owner() is BaseButton)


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
	if not enabled or _confirm.visible or _leaving or _restoring or _module_call != null:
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
	_stop_progress()
	title_requested.emit()


func _stop_progress() -> void:
	_leaving = true
	var point: WaitPoint = _cancel_module()
	if point == null:
		point = _stage_wait()
	if point != null:
		point.invalidated = true
	$Stage.cancel_effects()
	if point != null:
		point.complete()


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
	_ending.hide()
	status.text = ""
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
	return await _start_at({"scene": program["entry"], "index": 0}, state)


func _start_at(cursor: Dictionary, state: Dictionary) -> Dictionary:
	_running = true
	var progress := await Progress.step_to_wait(self, cursor, state)
	return await _run(progress.get("error", ""), progress.get("restored", false))


func rewind() -> bool:
	if _clue_store == null or _restoring or _waiting_for_clue_retry or _confirm.visible:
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
		_show_save_message("되감기 · " + error)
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


func request_quit() -> void:
	_ask_confirmation(Confirm.QUIT, _quit_game)


func _quit_game() -> void:
	_stop_progress()
	get_tree().quit()


func _ask_confirmation(question: StringName, accept: Callable, message := "") -> void:
	var host: Node = self
	if $Slots.visible:
		host = $Slots
	elif $Settings.visible:
		host = $Settings
	elif _module_owns_input():
		# 창이 닫혀도 이전 메뉴 버튼이 모듈의 첫 Enter를 받지 않게 한다.
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null:
			focus.release_focus()
	_confirm.ask(question, accept, host)
	if not message.is_empty():
		_confirm.get_node("Layout/Question").text = message


func _save_block_reason() -> String:
	if _stage_wait() != null:
		return POPUP_SAVE_ERROR if _popup.point != null else EFFECT_SAVE_ERROR
	var call := _module_call
	if call != null:
		if call.lines_playing:
			return "대사 조각 재생 중에는 저장할 수 없습니다."
		if not call.entry.is_empty() and call.can_play():
			if ModuleCheckpoint.can_save(call.scene):
				return ""
		return "플레이 모듈 진행 중 · 저장 가능한 단계가 아닙니다."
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
		_slot_store, slot, _history, call.entry, call.scene, call.backlog, call.backlog_marks
	)


func _save_slot(slot: int, ask := false) -> void:
	if _can_use_slots():
		_request_write(slot, $Slots.report_save, ask)


func _request_write(slot: int, report: Callable, ask: bool) -> void:
	if _confirm.visible:
		return
	if not ask or not SlotStore.has_slot(slots_path, slot):
		Restore.report_save(slot, _write_slot(slot), report)
		return
	var reason := _save_block_reason()
	var save := (
		Restore.freeze_save(_history, _module_call) if reason.is_empty() else {"error": reason}
	)
	if save.has("error"):
		report.call(save["error"])
	else:
		var write := Restore.write_frozen.bind(_slot_store, slot, save["history"], report)
		var target: String = $Slots.describe(slot)
		_ask_confirmation(Confirm.OVERWRITE, write, target + "\n이 저장을 덮어쓸까요?")


func _load_slot(slot: int, ask := false) -> void:
	if not _can_use_slots() or (_module_owns_input() and slot in [SlotStore.AUTO, SlotStore.QUICK]):
		return
	_read_slot(slot, $Slots.show_message, ask)


func _read_slot(slot: int, show_error: Callable, ask: bool) -> void:
	if _confirm.visible:
		return
	var error := _restore_slot(slot, ask, show_error)
	if not error.is_empty():
		show_error.call(error)


func _restore_slot(slot: int, ask := false, show_error := Callable()) -> String:
	var result := SlotRestore.load_resume(_slot_store, _program, slot, _clues)
	if result.has("error"):
		return result["error"]
	if ask:
		result.erase("prepared")
		var apply := Restore.commit_load.bind(
			result["history"], _program, _slot_store, slot, show_error, _apply_loaded_slot
		)
		var target := (
			"%s · %s" % [SlotStore.slot_label(slot), result["history"].current["cursor"]["scene"]]
		)
		_ask_confirmation(Confirm.LOAD, apply, target + "\n저장하지 않은 진행이 사라집니다. 불러올까요?")
	else:
		_apply_loaded_slot(result)
	return ""


func _apply_loaded_slot(result: Dictionary) -> void:
	_prepared_module = result.get("prepared")
	_history = result["history"]
	_restore_current()
	$Slots.hide()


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
		and not ($Slots.visible or $Settings.visible or $Backlog.visible or _confirm.visible)
	)


func _quick_save() -> void:
	if _can_quick_access():
		_request_write(SlotStore.QUICK, _show_save_message, true)


func _quick_load() -> void:
	if _popup.point == null and _can_quick_access():
		_read_slot(SlotStore.QUICK, _show_save_message, true)


func _save_auto_slot() -> bool:
	var error := _write_slot(SlotStore.AUTO)
	if not error.is_empty():
		_show_save_message(error)
	return error.is_empty()


func _show_save_message(text: String) -> void:
	$SaveMessage.text = text
	$SaveMessage.tooltip_text = text
	if text.is_empty():
		$SaveMessageTimer.stop()
	else:
		$SaveMessageTimer.start()


func _on_menu_visibility_changed(window: Window) -> void:
	$Dialogue.playback_blocked = $Slots.visible or _confirm.visible
	# 무대에 묶인 Tween도 멈춰 확인 중 대본이 다음 명령으로 넘어가지 않게 한다.
	$Stage.process_mode = (
		Node.PROCESS_MODE_DISABLED if _confirm.visible else Node.PROCESS_MODE_INHERIT
	)
	if _popup.point != null:
		return
	if window.visible:
		_show_save_message("")
		if _module_call != null:
			_module_call.forget_presses()
	elif window == $Slots and _module_owns_input():
		# 닫기 직후의 새 Enter는 슬롯 열기 버튼이 아니라 모듈에 전달한다.
		for viewport: Viewport in [get_viewport(), $Slots]:
			var focus := viewport.gui_get_focus_owner()
			if focus != null:
				focus.release_focus()
	elif window in [$Slots, $Settings] and not _confirm.visible:
		if not $Dialogue.focus_current() and _running:
			var opener: Button = (
				$HistoryControls/OpenSlots if window == $Slots else $HistoryControls/OpenSettings
			)
			opener.grab_focus()


func _restore_current(in_run := false) -> void:
	_show_save_message("")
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
	$Dialogue.restore_progress_notice({} if in_run else _history.current, _program, _clues)
	$Stage.restore(_history.current["stage"], _program["characters"])
	if point != null:
		point.complete()
	elif not in_run:
		_run("", true)
	_restoring = false


func _run(error: String, restored := false) -> Dictionary:
	_running = true
	status.text = ""
	_ending.hide()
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
			_ending.present(event["값"], current["state"])
			return {"ending": event["값"]}
		if event["op"] == "플레이":
			# 저장용 current와 달리, 진행 중에는 직전 대본 대기점을 되감기 앵커로 둔다.
			_history.current = {} if _history.previous.is_empty() else _history.previous.pop_back()
			var progress := await Progress.step_to_wait(
				self, current["cursor"], current["state"], null, current
			)
			error = progress.get("error", "")
			restored = progress.get("restored", false)
			continue

		var point := WaitPoint.new(parts.size())
		_wait = point
		var choice_key: Variant = null
		if event["op"] == "대사":
			event["restored"] = restored
			await point.run_line(parts, event)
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
			_show_save_message("")
			var step := await Progress.step_to_wait(
				self, current["next_cursor"], current["state"], choice_key
			)
			error = step.get("error", "")
			restored = step.get("restored", false)

	_running = false
	if _leaving:
		return {"cancelled": true}
	_skip.set_pressed_no_signal(false)
	_update_history_controls()
	status.text = error
	return {"error": error}


func _play_module(
	waiting_step: Dictionary, backlog: Array, marks: Array, resume: Dictionary, entering_scene: bool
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

	var call := ModuleCall.new(self, scene, playback_settings.auto_advance, backlog)
	call.backlog_marks = marks
	_module_call = call
	_show_save_message("")
	$Dialogue.stop_playback()
	$Settings.hide()
	_update_history_controls()
	scene.tree_exiting.connect(_on_module_exiting.bind(call))
	$ModuleHost.add_child(scene)
	if call.is_live():
		scene.connect(&"finished", _on_module_finished.bind(call, waiting_step))
		if scene.has_signal(&"request_lines"):
			scene.connect(
				&"request_lines", _on_module_lines_requested.bind(call, module.get("대사조각", []))
			)
		if resume.is_empty():
			var entry_backlog := backlog.duplicate(true)
			var entry_marks := marks.duplicate()
			scene.call(&"start", request["인자"].duplicate(true))
			if module.has("저장판") and call.is_live():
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
				call.entry["backlog_marks"] = entry_marks
				call.entry.merge(History.checkpoint_context(_history.current))
		else:
			call.entry = ModuleCheckpoint.entry_only(resume)
		if call.is_live():
			if scene is WuxiaRoute.MapScene and scene.can_save():
				WuxiaRoute.attach(scene, int(request["인자"]["층"]), waiting_step["state"])
			if not call.entry.is_empty():
				scene.connect(&"save_allowed_changed", _on_module_save_allowed.bind(call))
				call.save_allowed = ModuleCheckpoint.can_save(scene)
			# 입력은 진입 사본을 고정하거나 복원한 씬을 붙인 뒤에만 전달한다.
			call.open_input()
			_update_history_controls()
	if not call.done:
		await call.completed
	if call.invalidated:
		return call.result if call.result.has("error") else {"restored": not _leaving}

	_module_call = null
	_show_save_message("")
	if scene is Investigation:
		$Dialogue.show_investigation_summary(scene.get_site_name(), scene.get_checked_ids())
	scene.queue_free()
	if not call.entry.is_empty():
		call.result["entry"] = call.entry
	status.text = ""
	playback_settings.auto_advance = call.resume_auto
	$Dialogue.sync_playback_controls()
	_update_history_controls()
	return call.result


func _on_module_save_allowed(allowed: bool, call: ModuleCall) -> void:
	if call.can_play():
		call.save_allowed = allowed
		_show_save_message("")
		$Slots.show_message("")
		_update_history_controls()


# 승인이 진행을 바꿀 수 있다. 대기가 끝난 시점의 호출을 다시 대조한다.
func _after_module_confirmation(call: ModuleCall) -> bool:
	while call.is_live() and _confirm.visible:
		await _confirm.dismissed
	return call.is_live()


func _on_module_lines_requested(id: String, call: ModuleCall, allowed: Array) -> void:
	if not call.is_live():
		return
	var lines: Array = _program["scenes"].get(id, [])
	var error := call.begin_lines(id, allowed, lines)
	if not error.is_empty():
		status.text = error
		return
	if await _after_module_confirmation(call):
		status.text = ""
		_show_save_message("")
		_play_module_lines(lines, call)


func _play_module_lines(lines: Array, call: ModuleCall) -> void:
	for command: Dictionary in lines:
		var line := command.duplicate(true)
		Progress.prepare_line(line, _program["characters"], tr)
		Backlog.before_line(call.backlog_marks, call.backlog)
		History.append_line(call.backlog, line)
		var point := WaitPoint.new(parts.size())
		call.line_wait = point
		_update_history_controls()
		await point.run_line(parts, line)
		if point.invalidated or not await _after_module_confirmation(call):
			return
	call.line_wait = null
	_show_save_message("")
	$Dialogue.stop_playback()
	_update_history_controls()
	_resume_module_after_lines.call_deferred(call)


func _resume_module_after_lines(
	call: ModuleCall, released_frame := -1, released_tick := -1
) -> void:
	if not await _after_module_confirmation(call):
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
	call.resume_lines()
	if call.can_play():
		call.save_allowed = not call.entry.is_empty() and ModuleCheckpoint.can_save(call.scene)
		_update_history_controls()


func _on_module_finished(bundle: Variant, call: ModuleCall, waiting_step: Dictionary) -> void:
	if not call.claim_result():
		if call.lines_playing and call.is_live() and not _confirm.visible:
			status.text = "대사 조각 재생 중에는 플레이 모듈 결과를 반환할 수 없습니다."
		return
	_update_history_controls()
	# 자식은 부모의 _exit_tree보다 먼저 이탈한다. 이탈·취소 처리가 결과 적용보다 앞서게 한다.
	var snapshot: Variant = bundle.duplicate(true) if bundle is Dictionary else null
	_apply_module_result.call_deferred(snapshot, call, waiting_step)


func _apply_module_result(bundle: Variant, call: ModuleCall, waiting_step: Dictionary) -> void:
	if not await _after_module_confirmation(call):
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
	# 부모의 _exit_tree 시점에는 모듈이 이미 get_tree()를 사용할 수 없다.
	if call.is_current() and _invalidate_module(call):
		_finish_unexpected_module_exit.call_deferred(call)


func _finish_unexpected_module_exit(call: ModuleCall) -> void:
	# 뷰도 나갔다면 _exit_tree에서 대기를 끝낸다. 모듈만 나간 경우를 따로 알린다.
	if call.is_current():
		_module_call = null
		call.result = {"error": "플레이 모듈 씬이 결과 없이 닫혔습니다."}
		call.complete()


func _cancel_module() -> ModuleCall:
	var call := _module_call
	_module_call = null
	if call != null:
		_invalidate_module(call)
	return call


func _invalidate_module(call: ModuleCall) -> bool:
	if not call.invalidate():
		return false
	if call.lines_playing:
		$Dialogue.stop_playback()
		var point := call.line_wait
		if point != null:
			$Dialogue.cancel_line()
			point.complete()
			call.line_wait = null
		_close_backlog(false)
	if is_instance_valid(call.scene):
		call.scene.call(&"cancel")
	if is_instance_valid(call.scene):
		call.scene.queue_free()
	return true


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
		$Dialogue.set_playback_available(true)
		_update_history_controls()
		await point.completed
		# 완료 프레임의 입력을 다음 대사에 넘기지 않는다.
		$Dialogue.cancel_line()
		$Dialogue.set_playback_available(false)
	_effect_wait = null
	_effect_segment = null
	return {"restored": not _leaving} if point.invalidated else {}


func _on_effect_completed(point: WaitPoint) -> void:
	if _confirm.visible:
		await _confirm.dismissed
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
	var backlog := Backlog.visible_point(_history.current, _module_call)
	var entries: Array = backlog.get("backlog", [])
	var has_history := not entries.is_empty() or not Backlog.marks_from(backlog).is_empty()
	$HistoryControls/OpenBacklog.disabled = blocked or not has_history
	var module_owns_input := _module_owns_input()
	$HistoryControls/OpenSettings.disabled = in_module or _popup.point != null
	$HistoryControls/ReturnToTitle.disabled = module_owns_input
	$HistoryControls/ReturnToTitle.visible = not title_requested.get_connections().is_empty()
	$MenuHint.tooltip_text = "플레이가 끝나면 지난 대사·설정·타이틀 복귀를 사용할 수 있습니다." if module_owns_input else ""
	$SaveMessage.offset_left = 160.0 if not $Title.text.is_empty() else 24.0
	var slots_enabled := not blocked and _slots_available()
	$HistoryControls/OpenSlots.disabled = not slots_enabled
	$Dialogue.enable_quick_controls(slots_enabled)
	var can_save := (
		slots_enabled and not (_history.current.is_empty() or _history.current.has("module"))
	)
	var playing := in_module and _module_call.can_play()
	if in_module:
		can_save = slots_enabled and playing and _module_call.save_allowed
	# 저장판이 없는 대역은 기존처럼 저장 요청을 받아 거절 이유를 표시한다.
	var legacy_request := playing and _module_call.entry.is_empty()
	$Slots.set_save_enabled(can_save or (slots_enabled and legacy_request))
	$Dialogue/QuickControls/Save.disabled = not can_save
	$Dialogue/QuickControls/Save.tooltip_text = "" if can_save else _save_block_reason()
	for group: Control in [$HistoryControls, $Dialogue/QuickControls]:
		var focus_allowed := not module_owns_input or group == $HistoryControls
		for button: Button in group.get_children():
			button.focus_mode = (
				Control.FOCUS_ALL if focus_allowed and not button.disabled else Control.FOCUS_NONE
			)
	$Slots.set_special_load_allowed(not module_owns_input)


func _module_owns_input() -> bool:
	return _module_call != null and _module_call.line_wait == null


func _open_backlog() -> void:
	var point := Backlog.visible_point(_history.current, _module_call)
	var entries: Array = point.get("backlog", [])
	var marks := Backlog.marks_from(point)
	if entries.is_empty() and marks.is_empty():
		return
	for control: Control in [$Dialogue, $HistoryControls, $MenuHint]:
		control.hide()
	$Backlog.open(entries, marks)


func _close_backlog(restore_focus := true) -> void:
	if $Backlog.visible:
		$Backlog.hide()
		for control: Control in [$Dialogue, $HistoryControls, $MenuHint]:
			control.show()
		if restore_focus and not $Dialogue.focus_current():
			$HistoryControls/OpenBacklog.grab_focus()


func _run_options(options: Array, point: WaitPoint = null) -> int:
	if point == null:
		point = WaitPoint.new(parts.size())
	return await point.run_options(parts, options)
