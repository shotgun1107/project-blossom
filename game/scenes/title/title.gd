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
const Tokens = preload("res://scenes/common/blossom_theme.gd")
const Pen = preload("res://scenes/title/pen.gd")
const ProgramSource = preload("res://scenes/dialogue/program_source.gd")
const BACKGROUND_ID := "제0장_402_공동사무실"
const RESET_CLUES := &"confirm.reset_demo_clues"
const COMMUNITY_URL := "blossom/community_url"

var program_path := View.PROGRAM_PATH
var data_directory := "user://"
var _kit: Tokens = preload("res://scenes/common/blossom_theme.tres").duplicate()
var _cancel_down := false
var _aspect: Window.ContentScaleAspect
var _settings: Playback.Settings
var _settings_store: Settings
var _open_url: Callable = OS.shell_open

@onready var _menu: Control = $Menu
@onready var _community: Button = $Settings/ClueReset/Community
@onready var _community_error: Label = $Settings/ClueReset/CommunityError
@onready var _new_game: Button = $Menu/Buttons/NewGame
@onready var _continue: Button = $Menu/Buttons/Continue
@onready var _resume: Button = $Menu/Buttons/Resume
@onready var _slots: SlotsWindow = $Slots
@onready var _confirm: Confirm = $Confirm
@onready var _settings_window: SettingsWindow = $Settings
@onready var _clue_reset: VBoxContainer = $Settings/ClueReset
@onready var _clue_reset_message: Label = $Settings/ClueReset/Message


func _ready() -> void:
	_new_game.pressed.connect(func() -> void: _show_dialogue(_new_view()))
	_continue.pressed.connect(_slots.open)
	_resume.pressed.connect(_slots.resume_latest)
	$Menu/Buttons/OpenSettings.pressed.connect(_open_settings)
	var url: String = ProjectSettings.get_setting(COMMUNITY_URL, "").strip_edges()
	if RegEx.create_from_string(r"(?i)\Ahttps?://[^\s/?#]+([/?#]\S*)?\z").search(url):
		_community.show()
		_community.pressed.connect(_open_community.bind(url))
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_request_quit)
	$Menu/Buttons/Quit.pressed.connect(_request_quit)
	_style_menu()
	_slots.load_requested.connect(_load_game)
	for slot in range(1, SlotsWindow.COUNT + 1):
		_slots.get_node("Margin/Layout/Slot%d/Save" % slot).hide()

	_settings_store = Settings.new(data_directory.path_join("settings.json"))
	_settings_store.settings_error.connect(_settings_window.show_error)
	_settings_window.setting_changed.connect(_change_setting)
	_settings_window.add_section("데이터", _clue_reset)
	_clue_reset.get_node("Reset").pressed.connect(_ask_clue_reset)
	_show_menu()


func _set_backdrop(assets: Dictionary) -> void:
	var path: String = assets.get(BACKGROUND_ID, {}).get("경로", "")
	var picture: TextureRect = $Backdrop/Picture
	picture.texture = (
		load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	)


func _style_menu() -> void:
	$Backdrop.color = Tokens.BACKGROUND
	var source := ProgramSource.new().read(program_path)
	_set_backdrop(source.get("program", {}).get("assets", {}))
	_kit.right = true
	$Menu/Buttons.custom_minimum_size.x = 8 * Tokens.ENTRY
	$Menu/Buttons.add_theme_constant_override("separation", 0)
	for button: Button in $Menu/Buttons.get_children():
		Pen.attach(button, _kit)
	_kit.changed.connect(_layout_menu)
	_aspect = get_window().content_scale_aspect
	get_window().size_changed.connect(_fit_window)
	resized.connect(_layout_menu)
	_layout_menu()


func _fit_window() -> void:
	var window := get_window()
	var view := get_node_or_null("DialogueView") as View
	var reading := view != null and view._module_call == null
	var tall := (_menu.visible or reading) and window.size.x <= 1.2 * window.size.y
	var aspect := Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH if tall else _aspect
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect


func _layout_menu() -> void:
	var tall := size.x <= 1.2 * size.y
	var width := minf(.68 * size.x, .42 * size.y) if tall else .398 * size.x
	var x := size.x * (.082 if tall else .096)
	$Title.scale = Vector2.ONE * width / 382
	$Title.position = Vector2(
		size.x - x - width if _kit.right else x, size.y * (.43 if tall else .168)
	)
	var em := minf(.0565 * size.x, .0322 * size.y) if tall else float(Tokens.ENTRY)
	_menu.scale = Vector2.ONE * em / Tokens.ENTRY
	var edge := x + .0043 * size.x
	_menu.position = Vector2(
		size.x - edge - 6.66 * em if _kit.right else edge - .85 * em,
		size.y * (.62 if tall else .42)
	)


func _input(event: InputEvent) -> void:
	if not _menu.visible or _confirm.visible or _settings_window.visible or _slots.visible:
		return
	var back: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT
	if event.is_action_pressed("ui_cancel"):
		_cancel_down = true
		get_viewport().set_input_as_handled()
	elif (_cancel_down and event.is_action_released("ui_cancel")) or (back and event.pressed):
		_cancel_down = false
		get_viewport().set_input_as_handled()
		_request_quit()


func _show_menu() -> void:
	$Backdrop.show()
	$Title.show()
	_menu.show()
	_fit_window()
	_continue.disabled = true
	var directory := data_directory.path_join("saves")
	for slot: int in [SlotStore.AUTO, SlotStore.QUICK] + range(1, SlotsWindow.COUNT + 1):
		if SlotStore.has_slot(directory, slot):
			_continue.disabled = false
			break
	_continue.focus_mode = Control.FOCUS_NONE if _continue.disabled else Control.FOCUS_ALL
	_resume.disabled = not _slots.has_resumable_slot()
	_resume.focus_mode = Control.FOCUS_NONE if _resume.disabled else Control.FOCUS_ALL
	_continue.visible = not _continue.disabled
	_resume.visible = not _resume.disabled
	(_new_game if _resume.disabled else _resume).grab_focus()


func _open_community(url: String) -> void:
	_community_error.visible = _open_url.call(url) != OK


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
	_community_error.hide()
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
	$Backdrop.hide()
	$Title.hide()
	_cancel_down = false
	_menu.hide()
	_fit_window()
	view.title_requested.connect(_return_to_title.bind(view), CONNECT_DEFERRED)
	add_child(view)
	view.get_node("Dialogue/Shade").visibility_changed.connect(_fit_window)
	_fit_window()


func _return_to_title(view: View) -> void:
	if view.get_parent() != self:
		return
	remove_child(view)
	view.queue_free()
	_show_menu()
