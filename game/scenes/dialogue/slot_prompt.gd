extends "res://scenes/common/kit/prompt.gd"

const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const History = preload("res://dialogue/history.gd")
const Store = preload("res://dialogue/slots.gd")
const Restore = preload("res://scenes/dialogue/slot_restore.gd")
const Confirm = preload("res://scenes/common/confirm.gd")

var _old_size: Vector2i
var _error := ""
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


static func fingerprint_of(directory: String, slot: int) -> String:
	var file := Store._open_slot(Store._path(directory, slot))
	if file == null:
		return ""
	return FileAccess.get_sha256(file.get_path())


func _check_original(window: Confirm, slots: Window, slot: int, report: Callable) -> void:
	# 대기 중 다른 저장이 같은 칸을 바꾸면, 비교하지 않은 파일에는 쓰지 않는다.
	var directory: String = slots._directory()
	var fingerprint := fingerprint_of(directory, slot)
	var changed: bool = slot > 0 and slots.visible and slots.fingerprints.get(slot) != fingerprint
	if changed:
		_error = "목록을 연 뒤 기록이 바뀌었습니다. 목록을 다시 확인해 주세요."
	var write := window._accept
	window._accept = func() -> void:
		if changed or not fingerprint or fingerprint != fingerprint_of(directory, slot):
			report.call("%s 기록을 다시 확인해 주세요. 원래 파일은 바뀌지 않았습니다." % Store.slot_label(slot))
			return
		write.call()


func _previous_line(slots: Window, slot: int, row: Control) -> String:
	var view := slots.get_parent()
	var previous := Restore.load_resume(slots.preview_store(), view._program, slot, view._clues)
	if previous.has("error"):
		if slot > 0:
			_error = previous.error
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
	if _error:
		risk = "다른 칸과 현재 진행은 그대로 남습니다."
		configure("기록을 읽을 수 없습니다", "", _error, "")
	else:
		configure(name_text + ("에 덮어쓸까요?" if saving else "에서 이어갈까요?"), verb, "", "", records)
	_actions.hide()
	_attach(window, verb, risk)


func _attach(window: Confirm, verb: String, risk := "") -> void:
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
	# 미리보기만 스크롤하고 마지막 안내는 버튼 바로 위에 둔다.
	var footer := MarginContainer.new()
	footer.add_theme_constant_override("margin_left", 37)
	footer.add_theme_constant_override("margin_right", 37)
	layout.add_child(footer)
	layout.move_child(footer, 1)
	footer.visible = not risk.is_empty()
	if footer.visible:
		_paragraph(risk, 13, T.MUTED, footer)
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
	yes.disabled = not _error.is_empty()
	yes.visible = not yes.disabled
	var confirm_face := Face.new()
	var cancel_face := Face.new()
	cancel_face.attach(no, "닫기" if _error else "취소")
	confirm_face.attach(yes, verb)
	_old_size = window.min_size
	window.min_size = Vector2i(570, 440 if verb == "덮어쓰기" else 310)
	_cleanup = func() -> void:
		window.min_size = _old_size
		question.show()
		buttons.remove_theme_constant_override("separation")
		var pad := buttons.get_child(-1)
		buttons.remove_child(pad)
		pad.queue_free()
		confirm_face.detach()
		cancel_face.detach()
		yes.disabled = false
		yes.show()
		buttons.move_child(yes, 0)
		layout.offset_left = offsets.x
		layout.offset_top = offsets.y
		layout.offset_right = offsets.z
		layout.offset_bottom = offsets.w
		scrim.hide()
		scrim.queue_free()
		layout.remove_child(footer)
		footer.queue_free()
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
		var action := "No" if _error or event.keycode in [KEY_LEFT, KEY_HOME] else "Yes"
		get_window().get_node("Layout/Buttons/" + action).grab_focus()


# 원래 Button의 입력 경로와 초점을 유지하고 01의 글자와 펜촉만 그린다.
class Face:
	extends "res://scenes/common/kit/command.gd"

	var button: Button
	var previous: Vector2

	func attach(target: Button, word: String) -> void:
		button = target
		previous = button.custom_minimum_size
		kit = Surface.fixed
		em = 19
		text = word
		focus_mode = FOCUS_NONE
		mouse_filter = MOUSE_FILTER_IGNORE
		button.text = word
		button.self_modulate = Color.TRANSPARENT
		button.custom_minimum_size = get_combined_minimum_size()
		button.add_child(self)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.gui_input.connect(_pointed)
		button.button_down.connect(_write_stroke)
		button.button_up.connect(_released, CONNECT_DEFERRED)

	func _pointed(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not event.relative.is_zero_approx():
			button.grab_focus()

	func hot() -> bool:
		return button.has_focus()

	func _draw() -> void:
		if hot():
			super()
			return
		var x := .85 * em
		var y := _height() / 2
		write(text, x, y, em, T.TEXT)
		var base := y + .79 * em
		draw_line(Vector2(x, base), Vector2(x + width_of(text, em), base), T.MUTED, .6)

	func detach() -> void:
		button.self_modulate = Color.WHITE
		button.custom_minimum_size = previous
		button.remove_child(self)
		queue_free()
