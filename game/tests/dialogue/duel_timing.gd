extends SceneTree

const TitleScene = preload("res://scenes/title/title.tscn")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const DuelScene = preload("res://scenes/dialogue/modules/duel/duel.tscn")
const Duel = preload("res://scenes/dialogue/modules/duel/duel.gd")
const Screen = preload("res://scenes/dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const KEY := "duel_timing"
const LEGACY := {
	"version": 1,
	"characters_per_second": 45,
	"instant_text": false,
	"auto_advance": false,
	"auto_delay": 2,
	"skip_mode": 0,
	"master_volume": 65,
	"reduce_shake_flash": true,
}

var _system: SystemSettings
var _path: String
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var folder := parent.path_join(
		"duel-timing-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	_path = folder.path_join("settings.json")
	_system = root.get_node("DialogueSystemSettings")
	if not _check(DirAccess.make_dir_recursive_absolute(folder) == OK, "시험 폴더를 만든다"):
		quit(1)
		return
	_check(_system.load_from(_path) and _system.value(KEY), "새 설정은 켜짐이다")
	_title()
	_check(_system.load_from("") and _system.value(KEY), "메모리의 설정을 초기화한다")
	_check(_system.load_from(_path) and not _system.value(KEY), "시작할 때 꺼짐을 다시 읽는다")
	_progress()
	_system.load_from("")
	_check(
		DirAccess.remove_absolute(_path) == OK and DirAccess.remove_absolute(folder) == OK,
		"시험 설정을 지운다"
	)
	if not _failed:
		print("합 쳐내기 설정 호환·재시작·타이틀·진행·비무 검사 통과")
	quit(1 if _failed else 0)


func _title() -> void:
	var original := JSON.stringify(LEGACY)
	_write(original)
	_check(_system.load_from(_path) and _system.value(KEY), "기존 파일에 키가 없어도 켜진다")
	var title := TitleScene.instantiate()
	title.data_directory = _path.get_base_dir()
	root.add_child(title)
	title.get_node("Menu/Buttons/OpenSettings").pressed.emit()
	var screen := title.get_node("Settings") as Screen
	_check(screen.visible and screen._duel_timing.button_pressed, "타이틀 설정에서 켜짐을 표시한다")
	_check(FileAccess.get_file_as_string(_path) == original, "기본값을 읽는 동안 원본을 바꾸지 않는다")
	screen._duel_timing.button_pressed = false
	screen._instant.button_pressed = true
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path))
	_check(
		(
			is_same(saved.get(KEY), false)
			and saved.instant_text
			and saved.master_volume == 65
			and saved.characters_per_second == 45
			and saved.reduce_shake_flash
		),
		"다른 설정과 함께 저장한다"
	)
	title.free()


func _progress() -> void:
	var view := ViewScene.instantiate()
	view.autostart = false
	view.settings_path = _path
	root.add_child(view)
	view.get_node("HistoryControls/OpenSettings").pressed.emit()
	var screen := view.get_node("Settings") as Screen
	_check(screen.visible and not screen._duel_timing.button_pressed, "진행 설정도 꺼짐으로 열린다")
	screen.hide()
	var duel := DuelScene.instantiate() as Duel
	view.get_node("ModuleHost").add_child(duel)
	duel.start({"상대": 1, "덱": 1, "간파": false})
	for i in 3:
		_tap(duel, KEY_ENTER)
	var point := duel.snapshot()
	_check(
		duel.can_save() and not duel.is_processing() and point["기록"][1]["보정"] == 1,
		"재시작 후 강공도 시간제한 없이 카드로 정산한다"
	)
	_tap(duel, KEY_T)
	_check(
		screen._duel_timing.button_pressed and duel.timing_enabled and duel.snapshot() == point,
		"T로 공통 설정만 바뀌고 지난 합과 저장 사본은 그대로다"
	)
	_check(
		is_same(JSON.parse_string(FileAccess.get_file_as_string(_path)).get(KEY), true),
		"T로 바꾼 값을 파일에 쓴다"
	)
	screen._duel_timing.button_pressed = false
	_check(
		not duel.timing_enabled and _system.load_from(_path) and not _system.value(KEY),
		"진행 설정에서 끈 값이 비무와 파일에 반영된다"
	)

	var invalid := JSON.stringify(LEGACY.merged({KEY: 1}))
	_write(invalid)
	_check(not _system.load_from(_path), "잘못된 타입을 기본값으로 덮지 않는다")
	_tap(duel, KEY_T)
	screen._duel_timing.button_pressed = true
	_check(
		(
			not duel.timing_enabled
			and not screen._duel_timing.button_pressed
			and not screen._error.text.is_empty()
			and FileAccess.get_file_as_string(_path) == invalid
		),
		"저장이 실패하면 원본과 기존 설정을 보존하고 오류를 표시한다"
	)
	view.free()


func _tap(duel: Duel, key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		duel.handle_play_input(event)


func _write(contents: String) -> void:
	var file := FileAccess.open(_path, FileAccess.WRITE)
	_check(file != null and file.store_string(contents), "시험 설정을 쓴다")


func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		_failed = true
	return ok
