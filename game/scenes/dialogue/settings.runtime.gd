extends Node

signal settings_changed
signal settings_error(message: String)

const Store = preload("res://dialogue/settings.gd")
const SETTINGS_PATH := "user://settings.json"


class WindowShortcut:
	extends Node

	var handle: Callable

	func _input(event: InputEvent) -> void:
		handle.call(event, get_viewport())


var large := false
var error_message := ""
var _kit: Theme = preload("res://scenes/common/blossom_theme.tres")
var _layout_path := ""
var _values := Store.SYSTEM_DEFAULTS.duplicate()
var _store: Store


func _ready() -> void:
	var path := "" if DisplayServer.get_name() == "headless" else SETTINGS_PATH
	load_from(path)
	if not path.is_empty():
		load_appearance("user://appearance.cfg")
	get_tree().node_added.connect(_add_window_shortcut)


func load_from(path: String) -> bool:
	_store = Store.new(path)
	_store.settings_error.connect(_report_error)
	var saved := _store.load_system()
	if not saved.is_empty():
		_values = saved
		_report_error("")
	for key: String in _values:
		_apply(key)
	settings_changed.emit()
	return not saved.is_empty()


func value(key: String) -> Variant:
	if key == "reduce_shake_flash" and reduced_by_device():
		return true
	return _values[key]


func change(key: String, new_value: Variant) -> bool:
	if not _store.change_system(key, new_value):
		return false
	_values[key] = new_value
	_apply(key)
	_report_error("")
	settings_changed.emit()
	return true


func _apply(key: String) -> void:
	if key == "fullscreen":
		if DisplayServer.get_name() != "headless":
			var window := get_tree().root
			var mode := Window.MODE_FULLSCREEN if _values[key] else Window.MODE_WINDOWED
			if window.mode != mode:
				window.mode = mode
		return
	if key in ["reduce_shake_flash", "duel_timing"]:
		# 무대와 비무 씬이 settings_changed를 받아 적용한다.
		return
	var index := AudioServer.get_bus_index(Store.VOLUME_BUSES[key])
	if index < 0:
		push_error("오디오 버스가 없습니다. (%s)" % Store.VOLUME_BUSES[key])
		return
	var gain: float = _values[key] / 100.0
	if gain > 0.0:
		AudioServer.set_bus_volume_db(index, linear_to_db(gain))
	AudioServer.set_bus_mute(index, gain == 0.0)


func _report_error(message: String) -> void:
	error_message = message
	settings_error.emit(message)
	if not message.is_empty():
		push_warning(message)


func _input(event: InputEvent) -> void:
	_handle_shortcut(event, get_viewport())


func _handle_shortcut(event: InputEvent, viewport: Viewport) -> void:
	if not event.is_action("blossom_fullscreen", true):
		return
	viewport.set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		change("fullscreen", not _values["fullscreen"])


func _add_window_shortcut(node: Node) -> void:
	# 하위 창에 포커스가 있으면 입력이 루트의 _input까지 전달되지 않는다.
	if node is Window and not node.has_node("_FullscreenShortcut"):
		var shortcut := WindowShortcut.new()
		shortcut.name = "_FullscreenShortcut"
		shortcut.handle = _handle_shortcut
		node.add_child(shortcut, false, Node.INTERNAL_MODE_FRONT)


# 저장 형식과 분리한 표시 전용 두 항목. 대사와 타이틀이 같은 테마를 구독한다.
func load_appearance(path: String) -> void:
	_layout_path = path
	if path.is_empty():
		return
	var cfg := ConfigFile.new()
	var error := cfg.load(path)
	if error == ERR_FILE_NOT_FOUND:
		error = cfg.load(path + ".bak")
	if error == ERR_FILE_NOT_FOUND:
		return
	var right: Variant = cfg.get_value("display", "right", ERR_DOES_NOT_EXIST)
	var big: Variant = cfg.get_value("display", "large", ERR_DOES_NOT_EXIST)
	if error != OK or not right is bool or not big is bool:
		_layout_path = ""
		_report_error("화면 설정 파일을 읽을 수 없어 이번 실행에만 변경을 적용합니다.")
		return
	large = big
	_kit.right = right


func appearance(right: bool, big: bool) -> bool:
	if not _layout_path.is_empty():
		var cfg := ConfigFile.new()
		cfg.set_value("display", "right", right)
		cfg.set_value("display", "large", big)
		var temp := _layout_path + ".tmp"
		if cfg.save(temp) != OK or not Store.SaveFile.replace(temp, _layout_path):
			_report_error("화면 설정을 저장하지 못했습니다.")
			return false
	large = big
	_kit.right = right
	return true


func reduced_by_device() -> bool:
	return (
		DisplayServer.get_name() != "headless"
		and DisplayServer.accessibility_should_reduce_animation()
	)
