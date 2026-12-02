extends Control

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const SlotsWindow = preload("res://scenes/dialogue/slots.gd")

var program_path := View.PROGRAM_PATH
var data_directory := "user://"
var _settings: Playback.Settings
var _settings_store: Settings

@onready var _menu: Control = $Menu
@onready var _new_game: Button = $Menu/Buttons/NewGame
@onready var _continue: Button = $Menu/Buttons/Continue
@onready var _slots: SlotsWindow = $Slots


func _ready() -> void:
	_new_game.pressed.connect(func() -> void: _show_dialogue(_new_view()))
	_continue.pressed.connect(_slots.open)
	$Menu/Buttons/OpenSettings.pressed.connect(_open_settings)
	$Menu/Buttons/Quit.pressed.connect(get_tree().quit)
	_slots.load_requested.connect(_load_game)
	for slot in range(1, SlotsWindow.COUNT + 1):
		_slots.get_node("Margin/Layout/Slot%d/Save" % slot).hide()

	_settings_store = Settings.new(data_directory.path_join("settings.json"))
	_settings_store.settings_error.connect($Settings.show_error)
	$Settings.setting_changed.connect(_change_setting)
	_show_menu()


func _show_menu() -> void:
	$Title.show()
	_menu.show()
	_continue.disabled = true
	var directory := data_directory.path_join("saves")
	for slot: int in [SlotStore.AUTO, SlotStore.QUICK] + range(1, SlotsWindow.COUNT + 1):
		if SlotStore.has_slot(directory, slot):
			_continue.disabled = false
			break
	_new_game.grab_focus()


func _open_settings() -> void:
	_settings = Playback.Settings.new()
	$Settings.show_error("")
	_settings_store.load_into(_settings)
	$Settings.open(_settings)


func _change_setting(key: String, value: Variant) -> void:
	if _settings_store.change(_settings, key, value):
		$Settings.show_error("")
	$Settings.sync_controls()


func _new_view() -> View:
	var view := ViewScene.instantiate() as View
	view.program_path = program_path
	view.read_path = data_directory.path_join("read.json")
	view.settings_path = data_directory.path_join("settings.json")
	view.slots_path = data_directory.path_join("saves")
	view.autosave_on_scene_entry = true
	return view


func _load_game(slot: int) -> void:
	var saved := View.read_slot_start(program_path, data_directory.path_join("saves"), slot)
	if saved.has("error"):
		_slots.show_message(saved["error"])
		return
	var view := _new_view()
	view.prepare_slot_start(saved)
	_slots.hide()
	_show_dialogue(view)


func _show_dialogue(view: View) -> void:
	$Title.hide()
	_menu.hide()
	view.title_requested.connect(_return_to_title.bind(view), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	add_child(view)


func _return_to_title(view: View) -> void:
	var error := view.save_auto_slot()
	remove_child(view)
	view.queue_free()
	_show_menu()
	if not error.is_empty():
		_slots.open()
		_slots.show_message(error)
