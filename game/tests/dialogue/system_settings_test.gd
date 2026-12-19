extends GdUnitTestSuite

const Screen = preload("res://scenes/dialogue/settings.gd")
const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const OLD_SETTINGS := {
	"version": 1,
	"characters_per_second": 45,
	"instant_text": false,
	"auto_advance": false,
	"auto_delay": 2,
	"skip_mode": 0,
}

var _system: SystemSettings
var _path: String


func before_test() -> void:
	var directory := ProjectSettings.globalize_path("res://../build/tmp").simplify_path()
	assert_int(DirAccess.make_dir_recursive_absolute(directory)).is_equal(OK)
	_path = directory.path_join(
		"system-settings-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	_system = get_tree().root.get_node("DialogueSystemSettings") as SystemSettings


func after_test() -> void:
	_system.load_from("")
	if FileAccess.file_exists(_path):
		assert_int(DirAccess.remove_absolute(_path)).is_equal(OK)


func test_legacy_file_and_shared_settings_round_trip() -> void:
	_write(JSON.stringify(OLD_SETTINGS))
	assert_bool(_system.load_from(_path)).is_true()
	var view := auto_free(ViewScene.instantiate()) as View
	view.autostart = false
	view.settings_path = _path
	get_tree().root.add_child(view)
	view.get_node("HistoryControls/OpenSettings").pressed.emit()
	var screen := view.get_node("Settings") as Screen

	assert_int(screen._fullscreen.selected).is_equal(0)
	assert_float(screen._speed.text.to_float()).is_equal(45.0)
	for key: String in ["master_volume", "music_volume", "sfx_volume"]:
		assert_float(screen._volumes[key].value).is_equal(80.0)
	_assert_bus(&"Master", 0.8)
	_assert_bus(&"Music", 0.8)
	_assert_bus(&"SFX", 0.8)

	screen._volumes["master_volume"].value = 50
	screen._volumes["music_volume"].value = 0
	screen._volumes["sfx_volume"].value = 100
	screen._fullscreen.item_selected.emit(1)
	screen._auto.button_pressed = true
	_system.load_from("")
	assert_bool(_system.load_from(_path)).is_true()
	assert_int(screen._fullscreen.selected).is_equal(1)
	assert_float(screen._volumes["master_volume"].value).is_equal(50.0)
	assert_float(screen._volumes["music_volume"].value).is_equal(0.0)
	assert_float(screen._volumes["sfx_volume"].value).is_equal(100.0)
	_assert_bus(&"Master", 0.5)
	_assert_bus(&"Music", 0.0)
	_assert_bus(&"SFX", 1.0)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path))
	assert_bool(saved["auto_advance"]).is_true()
	assert_float(saved["characters_per_second"]).is_equal(45.0)

	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	enter.alt_pressed = true
	screen.push_input(enter, true)
	assert_int(screen._fullscreen.selected).is_equal(0)
	enter.echo = true
	screen.push_input(enter, true)
	assert_int(screen._fullscreen.selected).is_equal(0)
	screen.hide()
	await get_tree().process_frame
	enter.echo = false
	get_tree().root.push_input(enter, true)
	assert_bool(_system.value("fullscreen")).is_true()
	var shortcut_saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path))
	assert_bool(shortcut_saved["fullscreen"]).is_true()

	var stage := view.get_node("Stage")
	assert_str(stage.get_node("Music").bus).is_equal("Music")
	stage.run_stage({"op": "효과음", "값": "test-tone"})
	var sounds := stage.get_node("Sound")
	assert_int(sounds.get_child_count()).is_equal(1)
	if sounds.get_child_count() == 1:
		assert_str(sounds.get_child(0).bus).is_equal("SFX")
	await get_tree().create_timer(0.3).timeout


func test_invalid_values_and_damaged_files_are_preserved() -> void:
	var invalid_volume := OLD_SETTINGS.merged({"music_volume": 101})
	var invalid_mode := OLD_SETTINGS.merged({"fullscreen": null})
	_write(JSON.stringify(OLD_SETTINGS))
	assert_bool(_system.load_from(_path)).is_true()
	var stored := FileAccess.get_file_as_bytes(_path)
	assert_bool(_system.change("sfx_volume", -1)).is_false()
	assert_bool(FileAccess.get_file_as_bytes(_path) == stored).is_true()

	for contents: String in [
		'{"version":', JSON.stringify(invalid_volume), JSON.stringify(invalid_mode)
	]:
		_write(contents)
		assert_bool(_system.load_from(_path)).is_false()
		assert_str(_system.error_message).is_not_empty()
		assert_bool(_system.change("fullscreen", true)).is_false()
		assert_bool(_system.value("fullscreen")).is_false()
		assert_str(FileAccess.get_file_as_string(_path)).is_equal(contents)
		_assert_bus(&"Music", 0.8)


func _assert_bus(bus: StringName, gain: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	assert_int(index).is_greater_equal(0)
	if index >= 0:
		assert_bool(AudioServer.is_bus_mute(index)).is_equal(gain == 0.0)
		if gain > 0.0:
			var actual := db_to_linear(AudioServer.get_bus_volume_db(index))
			assert_bool(is_equal_approx(actual, gain)).is_true()
		if bus != &"Master":
			assert_str(AudioServer.get_bus_send(index)).is_equal("Master")


func _write(contents: String) -> void:
	var file := FileAccess.open(_path, FileAccess.WRITE)
	assert_object(file).is_not_null()
	if file != null:
		assert_bool(file.store_string(contents)).is_true()
		file.close()
