extends Control

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Playback = preload("res://dialogue/playback.gd")
const Settings = preload("res://dialogue/settings.gd")
const SettingsWindow = preload("res://scenes/dialogue/settings.gd")
const ClueStore = preload("res://dialogue/clues.gd")
const SlotStore = preload("res://dialogue/slots.gd")
const SlotsWindow = preload("res://scenes/dialogue/slots.gd")
const Confirm = preload("res://scenes/common/confirm.gd")
const RESET_CLUES := &"confirm.reset_demo_clues"
const COMMUNITY_URL := "blossom/community_url"

var program_path := View.PROGRAM_PATH
var data_directory := "user://"
var _settings: Playback.Settings
var _settings_store: Settings
var _open_url: Callable = OS.shell_open

@onready var _menu: Control = $Menu
@onready var _community: Button = $Menu/Buttons/Community
@onready var _new_game: Button = $Menu/Buttons/NewGame
@onready var _continue: Button = $Menu/Buttons/Continue
@onready var _slots: SlotsWindow = $Slots
@onready var _confirm: Confirm = $Confirm
@onready var _settings_window: SettingsWindow = $Settings
@onready var _clue_reset: VBoxContainer = $Settings/ClueReset
@onready var _clue_reset_message: Label = $Settings/ClueReset/Message


func _ready() -> void:
	_new_game.pressed.connect(func() -> void: _show_dialogue(_new_view()))
	_continue.pressed.connect(_slots.open)
	$Menu/Buttons/OpenSettings.pressed.connect(_open_settings)
	var url: String = ProjectSettings.get_setting(COMMUNITY_URL, "").strip_edges()
	if RegEx.create_from_string(r"(?i)\Ahttps?://[^\s/?#]+([/?#]\S*)?\z").search(url):
		_community.show()
		_community.pressed.connect(_open_community.bind(url))
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_request_quit)
	$Menu/Buttons/Quit.pressed.connect(_request_quit)
	_add_menu_press_feedback()
	_slots.load_requested.connect(_load_game)
	for slot in range(1, SlotsWindow.COUNT + 1):
		_slots.get_node("Margin/Layout/Slot%d/Save" % slot).hide()

	_settings_store = Settings.new(data_directory.path_join("settings.json"))
	_settings_store.settings_error.connect(_settings_window.show_error)
	_settings_window.setting_changed.connect(_change_setting)
	_add_clue_reset_controls()
	_show_menu()


func _add_menu_press_feedback() -> void:
	var pressed := _new_game.get_theme_stylebox("pressed").duplicate() as StyleBox
	# 초점 테두리를 유지하고 버튼을 누르는 동안 글자 위치를 아래로 내린다.
	pressed.set_content_margin(SIDE_TOP, pressed.get_margin(SIDE_TOP) + 6.0)
	for child: Node in $Menu/Buttons.get_children():
		if child is Button:
			child.add_theme_stylebox_override("pressed", pressed)
			child.add_theme_stylebox_override("hover_pressed", pressed)


func _add_clue_reset_controls() -> void:
	var layout := _settings_window._error.get_parent()
	# 설정 항목만 스크롤하고 두 안내와 기존 닫기 버튼은 아래에 남긴다.
	var fields := _settings_window._fields
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	layout.add_child(scroll)
	layout.move_child(scroll, fields.get_index())
	fields.reparent(scroll, false)
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_clue_reset.reparent(layout, false)
	layout.move_child(_clue_reset, _settings_window._error.get_index())
	_clue_reset.get_node("Reset").pressed.connect(_ask_clue_reset)


func _show_menu() -> void:
	$Title.show()
	_menu.show()
	$Menu/Buttons/CommunityError.hide()
	_continue.disabled = true
	var directory := data_directory.path_join("saves")
	for slot: int in [SlotStore.AUTO, SlotStore.QUICK] + range(1, SlotsWindow.COUNT + 1):
		if SlotStore.has_slot(directory, slot):
			_continue.disabled = false
			break
	_continue.focus_mode = Control.FOCUS_NONE if _continue.disabled else Control.FOCUS_ALL
	_new_game.grab_focus()


func _open_community(url: String) -> void:
	$Menu/Buttons/CommunityError.visible = _open_url.call(url) != OK


func _request_quit() -> void:
	var view := get_node_or_null("DialogueView") as View
	if view != null:
		view.request_quit()
		return
	var host: Node = self
	if _slots.visible:
		host = _slots
	elif $Settings.visible:
		host = $Settings
	_confirm.ask(Confirm.TITLE_QUIT, get_tree().quit, host)


func _open_settings() -> void:
	_settings = Playback.Settings.new()
	_settings_window.show_error("")
	_clue_reset_message.hide()
	_settings_store.load_into(_settings)
	_settings_window.open(_settings)


func _ask_clue_reset() -> void:
	_confirm.ask(RESET_CLUES, _reset_clues, _settings_window)


func _reset_clues() -> void:
	# 타이틀에는 재생 중인 단서 집합이 없다. 다음 화면은 저장소를 다시 읽는다.
	var store := ClueStore.new(data_directory.path_join("clues.json"), {})
	var error := store.remove_clues()
	_clue_reset_message.text = "전역 단서를 초기화했습니다." if error.is_empty() else error
	_clue_reset_message.show()


func _change_setting(key: String, value: Variant) -> void:
	if _settings_store.change(_settings, key, value):
		_settings_window.show_error("")
	_settings_window.sync_controls()


func _new_view() -> View:
	var view := ViewScene.instantiate() as View
	view.program_path = program_path
	view.read_path = data_directory.path_join("read.json")
	view.settings_path = data_directory.path_join("settings.json")
	view.slots_path = data_directory.path_join("saves")
	view.clues_path = data_directory.path_join("clues.json")
	view.autosave_enabled = true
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
	view.title_requested.connect(_return_to_title.bind(view), CONNECT_DEFERRED)
	add_child(view)


func _return_to_title(view: View) -> void:
	if view.get_parent() != self:
		return
	remove_child(view)
	view.queue_free()
	_show_menu()
