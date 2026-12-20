extends "res://scenes/common/kit/prompt.gd"

const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const History = preload("res://dialogue/history.gd")
const Store = preload("res://dialogue/slots.gd")
const Restore = preload("res://scenes/dialogue/slot_restore.gd")
const Confirm = preload("res://scenes/common/confirm.gd")

var _old_size: Vector2i
var _cleanup: Callable


static func present(window: Confirm, slots: Window) -> void:
	# 실제 승인에 쓰는 사본에서 읽어 대기 중인 모듈의 snapshot을 두 번 부르지 않는다.
	var args := window._accept.get_bound_arguments()
	var saving := window._accept.get_method() == &"write_frozen"
	if not saving and window._accept.get_method() != &"commit_load":
		return
	# view의 write_frozen(store, slot, history, report)와 commit_load(history, program, store, slot, …).
	if args.size() != (4 if saving else 6):
		return
	var slot: int = args[1] if saving else args[3]
	var frozen: History = args[2] if saving else args[0]
	var panel := new()
	if saving:
		panel._check_original(window, slots, slot, args[3])
	panel._show_records(window, slots, slot, frozen.current, saving)


static func _fingerprint(directory: String, slot: int) -> String:
	var file := Store._open_slot(Store._path(directory, slot))
	if file == null:
		return ""
	return FileAccess.get_sha256(file.get_path())


func _check_original(window: Confirm, slots: Window, slot: int, report: Callable) -> void:
	# 대기 중 다른 저장이 같은 칸을 바꾸면, 비교하지 않은 파일에는 쓰지 않는다.
	var directory: String = slots._directory()
	var fingerprint := _fingerprint(directory, slot)
	var write := window._accept
	window._accept = func() -> void:
		if not fingerprint or fingerprint != _fingerprint(directory, slot):
			report.call("%s 기록을 다시 확인해 주세요. 원래 파일은 바뀌지 않았습니다." % Store.slot_label(slot))
			return
		write.call()


func _previous_line(slots: Window, slot: int, row: Control) -> String:
	var view := slots.get_parent()
	var previous := Restore.load_resume(slots.preview_store(), view._program, slot, view._clues)
	if previous.has("error"):
		return "읽기 실패 · " + previous.error
	return row.excerpt_of(previous.history.current)


func _show_records(
	window: Confirm, slots: Window, slot: int, point: Dictionary, saving: bool
) -> void:
	var row: Control = slots._rows[slot]
	var name_text := "%02d번 칸" % slot if slot > 0 else Store.slot_label(slot) + " 저장"
	var summary := Store.summarize_slot(slots._directory(), slot)
	var meta: String = slots._summary_text(summary).replace("\n", "　")
	var records: Array[Dictionary] = []
	if saving:
		records.append({"label": "지워질 기록", "meta": meta, "line": _previous_line(slots, slot, row)})
		var now := int(Time.get_unix_time_from_system())
		meta = slots._summary_text({"scene": point.cursor.scene, "modified": now}).replace(
			"\n", "　"
		)
	records.append(
		{"label": "새로 남길 기록" if saving else "불러올 기록", "meta": meta, "line": row.excerpt_of(point)}
	)
	kit = Surface.fixed
	cancel.kit = kit
	accept.kit = kit
	var verb := "덮어쓰기" if saving else "불러오기"
	var risk := "다른 칸과 읽은 기록은 그대로 남습니다." if saving else "저장하지 않은 진행은 사라집니다. 읽은 기록은 남습니다."
	configure(name_text + ("에 덮어쓸까요?" if saving else "에서 이어갈까요?"), verb, "", risk, records)
	_actions.hide()
	_attach(window, verb)


func _attach(window: Confirm, verb: String) -> void:
	var layout := window.get_node("Layout") as VBoxContainer
	var buttons := layout.get_node("Buttons") as HBoxContainer
	var yes := buttons.get_node("Yes") as Button
	var no := buttons.get_node("No") as Button
	var question := layout.get_node("Question") as Label
	var scrim := ColorRect.new()
	scrim.color = T.SCRIM
	scrim.mouse_filter = MOUSE_FILTER_IGNORE
	window.get_parent().add_child(scrim)
	scrim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	question.hide()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	layout.move_child(scroll, 0)
	scroll.add_child(self)
	size_flags_horizontal = SIZE_EXPAND_FILL
	var card := get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	card.border_width_bottom = 0
	card.content_margin_bottom = 0
	add_theme_stylebox_override("panel", card)
	var offsets := Vector4(
		layout.offset_left, layout.offset_top, layout.offset_right, layout.offset_bottom
	)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	layout.offset_bottom = -19
	buttons.move_child(no, 0)
	buttons.add_theme_constant_override("separation", 23)
	buttons.add_spacer(false).custom_minimum_size.x = 15
	buttons.get_child(-1).size_flags_horizontal = SIZE_SHRINK_END
	var style := Theme.new()
	style.set_font("font", "Button", kit.voice)
	style.set_font_size("font_size", "Button", 19)
	for state in ["normal", "hover", "focus", "pressed"]:
		style.set_stylebox(state, "Button", StyleBoxEmpty.new())
	var underline := StyleBoxFlat.new()
	underline.draw_center = false
	underline.border_width_bottom = 2
	underline.border_color = T.ACCENT
	style.set_stylebox("focus", "Button", underline)
	style.set_color("font_focus_color", "Button", T.ACCENT)
	style.set_color("font_hover_color", "Button", T.ACCENT)
	style.set_color("font_color", "Button", T.COPY)
	buttons.theme = style
	yes.text = verb
	no.text = "취소"
	_old_size = window.min_size
	window.min_size = Vector2i(570, 395 if verb == "덮어쓰기" else 310)
	_cleanup = func() -> void:
		window.min_size = _old_size
		question.show()
		buttons.remove_theme_constant_override("separation")
		var pad := buttons.get_child(-1)
		buttons.remove_child(pad)
		pad.queue_free()
		buttons.theme = null
		buttons.move_child(yes, 0)
		layout.offset_left = offsets.x
		layout.offset_top = offsets.y
		layout.offset_right = offsets.z
		layout.offset_bottom = offsets.w
		scrim.hide()
		scrim.queue_free()
		layout.remove_child(scroll)
		scroll.queue_free()
	window.visibility_changed.connect(_on_visibility.bind(window))


func _on_visibility(window: Window) -> void:
	if not window.visible:
		window.visibility_changed.disconnect(_on_visibility)
		_cleanup.call()


func _input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		get_window().close_requested.emit()
	elif event is InputEventKey and event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END]:
		accept_event()
		var action := "No" if event.keycode in [KEY_LEFT, KEY_HOME] else "Yes"
		get_window().get_node("Layout/Buttons/" + action).grab_focus()
