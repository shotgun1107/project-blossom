extends SceneTree


func _initialize() -> void:
	root.add_child.call_deferred(Route.new())


## 새 게임에서 화면을 눌러 402호를 읽으며 카드 세 장을 얻고, 보드에서 해석을 바꾼다.
class Route:
	extends "res://tests/capture/capture.gd"

	const SPOON := "숟가락.분류"
	const PRICE := "감정가표.적용"
	const FORM := "감정서.기재"
	const AFTER := {
		"제0장_402_초벌_112_2": "감정서",
		"제0장_402_숟가락_136_3": "숟가락",
		"제0장_402_표준가표_145": "감정가표",
	}
	const STOP := "제0장_402_표준가표_147"
	const NEXT := "제0장_402_표준가표_149"
	const OBSERVATIONS := {
		"숟가락": "손잡이의 검은 막을 닦자 은빛이 드러났다. 제조자 각인과 순도 표식이 보였다.",
		"감정가표": "잡식기 매입가는 1펜스다. 각인을 확인한 은제 식기는 변색과 마모를 감안해 13펜스다.",
		"감정서": "감사관이 숟가락을 잡식기로 분류했다. 감정서에 처음 적힌 값은 1펜스였다.",
	}

	func _run() -> void:
		_root.gui_embed_subwindows = true
		# 핀의 누름 범위는 창 배율을 따른다. 헤드리스 기본 창(64×64)에서는 옆 버튼까지 덮는다.
		_root.size = SIZE
		TranslationServer.set_locale("ko")
		_title = TITLE.instantiate()
		_title.data_directory = OS.get_cmdline_user_args()[0].path_join("ch0-cards")
		DirAccess.make_dir_recursive_absolute(_title.data_directory)
		add_child(_title)
		await get_tree().process_frame
		for part: Callable in [_read, _open, _chain, _close]:
			var error: String = await part.call()
			if not error.is_empty():
				_fail("402호 카드 · " + error)
				return
		_title.queue_free()
		await get_tree().create_timer(0.15).timeout
		print("402호 카드 · 자리별 획득, 보드 표시, 연쇄 변경, 대사 복귀 통과")
		get_tree().quit()

	# 획득 자리마다 바로 다음 대사에서 한 장만 늘어야 한다.
	func _read() -> String:
		if not await _step("click", "Menu/Buttons/NewGame"):
			return "새 게임 실패"
		var expected := []
		var previous := {}
		while true:
			var moved := func() -> bool:
				var view := _view()
				return (
					view != null
					and not view._history.current.is_empty()
					and not is_same(view._history.current, previous)
				)
			if not await _wait(moved):
				return "진행 중단 · " + str(previous.get("cursor"))
			previous = _view()._history.current
			var event: Dictionary = previous.event
			if _view().board.acquired() != expected:
				return "획득 불일치 · %s · %s" % [event, _view().board.acquired()]
			if event.op == "선택":
				if not await _step("choose", event.options[0]):
					return "선택 실패 · " + event.options[0]
				continue
			if event.op != "대사" or not await _step("line", event["글"]):
				return "대사 표시 실패 · " + str(event)
			if event["글"] == STOP:
				break
			await _click_button(_view().get_node(LINE + "/Advance"))
			if AFTER.has(event["글"]):
				expected.append(AFTER[event["글"]])
				expected.sort()
		return "" if expected.size() == AFTER.size() else "정지 대사 전에 세 장을 얻지 못함"

	func _open() -> String:
		await _key(KEY_B)
		if not await _step("visible", "DialogueView/Board"):
			return "보드 열기 실패"
		await _settle()
		var canvas := _view().get_node("Board/Content")
		if canvas._panels.size() != OBSERVATIONS.size():
			return "보드의 자료 수 불일치"
		for id: String in OBSERVATIONS:
			if canvas._names.get(id) != id or not _observed(canvas._panels[id], id):
				return "이름 또는 관찰문 불일치 · " + id
		for address: String in [SPOON, PRICE, FORM]:
			if not _note(address, "미선택", ""):
				return "처음 해석이 미선택이 아님 · " + address
		return "" if await _capture("three-cards") else "세 장 화면 저장 실패"

	func _chain() -> String:
		if not await _press(SPOON, "고정 잡식기"):
			return "숟가락 분류 실패"
		for link: Array in [["숟가락", "감정가표"], ["감정가표", "감정서"]]:
			if not await _link(link[0], link[1]):
				return "실 잇기 실패 · " + str(link)
		if not await _press(PRICE, "참조 숟가락.분류") or not await _press(FORM, "참조 감정가표.적용"):
			return "참조 선택 실패"
		if not _notes("잡식기"):
			return "참조한 칸이 잡식기를 따르지 않음"
		if not await _press(SPOON, "고정 은제식기") or not _notes("은제식기", true):
			return "은제식기가 두 칸으로 이어지지 않음"
		return "" if await _capture("chain") else "연쇄 변경 화면 저장 실패"

	func _close() -> String:
		await _key(KEY_B)
		if not await _step("hidden", "DialogueView/Board") or not await _step("advance", STOP):
			return "읽던 대사로 복귀 실패"
		return "" if await _step("line", NEXT) else "복귀 뒤 다음 대사 실패"

	func _settle() -> void:
		for _frame in range(3):
			await get_tree().process_frame

	func _press(address: String, option: String) -> bool:
		var canvas := _view().get_node("Board/Content")
		await _click_button(canvas._buttons[address])
		return await _pick(option)

	func _link(from: String, to: String) -> bool:
		var canvas := _view().get_node("Board/Content")
		for button: Button in canvas._panels[from].find_children("*", "Button", true, false):
			if button.text == "···":
				await _click_button(button)
				return await _pick("잇기") and await _pick(to)
		return false

	func _pick(text: String) -> bool:
		await _settle()
		var actions: Control = _view().get_node("Board/Content")._actions
		for button: Button in actions.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and button.text.get_slice("     ", 0) == text:
				await _click_button(button)
				await _settle()
				return true
		return false

	func _observed(panel: Control, id: String) -> bool:
		for label: Label in panel.find_children("*", "Label", true, false):
			if (
				label.is_visible_in_tree()
				and label.atr(label.text).replace("\n", " ") == OBSERVATIONS[id]
			):
				return label.get_visible_line_count() == label.get_line_count()
		return false

	func _notes(value: String, changed := false) -> bool:
		return (
			_note(PRICE, value, "숟가락.분류 참조", changed) and _note(FORM, value, "감정가표.적용 참조", changed)
		)

	func _note(address: String, value: String, source: String, changed := false) -> bool:
		var note: Button = _view().get_node("Board/Content")._buttons[address]
		var texts := []
		for label: Label in note.find_children("*", "Label", true, false):
			texts.append(label.text.replace("\n", " "))
		return (
			value in texts
			and (source.is_empty() or source in texts)
			and (not changed or "〈변경됨〉" in note.text)
		)

	func _capture(name: String) -> bool:
		var args := OS.get_cmdline_user_args()
		if args.size() == 1:
			return true
		await get_tree().create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		var image := _root.get_texture().get_image()
		return image.save_png(args[1].path_join(name + ".png")) == OK
