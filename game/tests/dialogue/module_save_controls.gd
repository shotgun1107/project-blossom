extends RefCounted

const View = preload("res://scenes/dialogue/view.gd")


static func matches(view: View, shown: bool) -> bool:
	if view.get_node("Dialogue/QuickControls/Save").visible:
		return false
	for path in ["HistoryControls/QuickSave", "HistoryControls/QuickLoad"]:
		var button: Button = view.get_node(path)
		if button.visible != shown or (not shown and button.focus_mode != Control.FOCUS_NONE):
			return false
	return view.get_node("Dialogue/QuickControls/Menu").is_visible_in_tree()


static func rejects_save(view: View, reason: String) -> bool:
	view._show_save_message("")
	_tap(view.get_viewport(), KEY_F5)
	return reason in view.get_node("SaveMessage").text and not view._confirm.visible


static func checks_quick_keys(view: View) -> bool:
	var call := view._module_call
	if not view._write_slot(View.SlotStore.QUICK).is_empty():
		return false
	var path := view.slots_path.path_join("quick.json")
	var saved := FileAccess.get_file_as_bytes(path)
	var rejected := (
		not saved.is_empty()
		and rejects_save(view, "빠른 저장을 할 수 없습니다")
		and FileAccess.get_file_as_bytes(path) == saved
	)
	_tap(view.get_viewport(), KEY_F9)
	var asked := view._confirm.visible and view._module_call == call
	view._confirm._finish(false)
	var removed := DirAccess.remove_absolute(path)
	return rejected and asked and removed == OK and view._module_call == call and call.can_play()


static func _tap(window: Viewport, code: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		window.push_input(key, true)


static func special_rows(view: View, allow_special: bool, check: Callable) -> Array[Button]:
	var window: Window = view.get_node("Slots")
	var pages := window.get_node("Margin/Layout/Pages")
	check.call(pages.tabs[2].visible == allow_special, "자동·빠른 탭은 지도에서 숨긴다")
	if allow_special:
		pages.tabs[2].grab_focus()
		_tap(window, KEY_ENTER)
	else:
		pages.tabs[0].grab_focus()
		_tap(window, KEY_LEFT)
		check.call(pages.tabs[1].has_focus(), "왼쪽 방향키는 숨은 탭을 건너뛴다")
	var special: Array[Button] = []
	for row: String in ["Auto", "Quick"]:
		var button: Button = window.get_node("Margin/Layout/%s/Load" % row)
		var text: String = button.get_node("../Summary").text
		var filled := row == "Auto" or FileAccess.file_exists(view.slots_path + "/quick.json")
		check.call(
			button.is_visible_in_tree() == allow_special and (" KST" in text) == filled,
			"%s 행의 시각 표시" % row
		)
		check.call(button.disabled != allow_special, "지도에서는 %s 행을 잠근다" % row)
		check.call(
			("F9" in text) == (row == "Quick" and not allow_special and filled), "빠른 저장의 F9 안내"
		)
		special.append(button)
	return special
