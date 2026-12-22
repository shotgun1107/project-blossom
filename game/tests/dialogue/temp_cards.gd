# 임시 테스트 데이터: 0장 정식 카드 확정 시 교체·삭제
extends SceneTree


func _initialize() -> void:
	root.add_child.call_deferred(Route.new())


class Route:
	extends "res://tests/capture/capture.gd"

	const SPOON := "임시_숟가락.분류"
	const PRICE := "임시_감정가표.적용"
	const FORM := "임시_감정서.기재"
	const STEPS := [
		["click", "Menu/Buttons/NewGame"],
		["restore_start", "시험_시작"],
		["advance", "시험_시작"],
		["choose", "시연_선택"],
		["advance", "시연_무대인사"],
		["advance", "시연_지도열기"],
		["module", "시연지도"],
		["key", "ENTER"],
		["advance", "시연_지도안내"],
		["module", "시연지도"],
		["key", "ENTER"],
		["advance", "시연_표식획득"],
		["choose", "시연_표식선택"],
		["advance", "시연_표식길도착"],
		["choose", "임시_감정선택"],
		["advance", "임시_식기더미"],
		["advance", "임시_금속음"],
		["advance", "임시_책자"],
		["advance", "임시_대조"],
		["line", "임시_정정"],
		["key", "B"],
		["visible", "DialogueView/Board"],
	]

	func _run() -> void:
		_root.gui_embed_subwindows = true
		TranslationServer.set_locale("ko")
		_title = TITLE.instantiate()
		_title.data_directory = OS.get_cmdline_user_args()[0].path_join("temp-cards")
		DirAccess.make_dir_recursive_absolute(_title.data_directory)
		add_child(_title)
		await get_tree().process_frame
		for step: Array in STEPS:
			if not await _step(step[0], step[1]):
				_fail("시연 진입 실패 · " + str(step))
				return
		var error := await _exercise()
		if not error.is_empty():
			_fail(error)
			return
		_title.queue_free()
		await get_tree().create_timer(0.15).timeout
		print("임시 카드 시연 · 획득, 연쇄, 순환 거절, 슬롯 복원 통과")
		get_tree().quit()

	func _exercise() -> String:
		var view := _view()
		var board := view.board
		if board.acquired().size() != 3:
			return "획득 수 불일치"
		for title: String in ["숟가락", "감정가표", "감정서"]:
			if not _shown(title):
				return "카드 이름 미표시 · " + title
		await _key(KEY_F)
		if not _press("적용") or not _shown("고정 잡식기") or _shown("참조 숟가락.분류"):
			return "잇기 전 선지 오류"
		if not await _capture("before-link"):
			return "잇기 전 선지 저장 실패"
		return await _chain()

	func _chain() -> String:
		var board := _view().board
		for pair: Array in [["임시_숟가락", "임시_감정가표"], ["임시_감정가표", "임시_감정서"]]:
			if not board.set_thread(pair[0], pair[1], true).is_empty():
				return "실 연결 실패"
		if (
			not board.choose(SPOON, {"고정": "잡식기"}).is_empty()
			or not board.choose(PRICE, {"참조": SPOON}).is_empty()
			or not board.choose(FORM, {"참조": PRICE}).is_empty()
			or not board.choose(SPOON, {"고정": "은제식기"}).is_empty()
		):
			return "해석 선택 실패"
		var canvas := _view().get_node("Board/Content")
		var sources := {PRICE: "숟가락.분류", FORM: "감정가표.적용"}
		for address: String in sources:
			var source: String = sources[address]
			var note: Button = canvas._buttons[address]
			if (
				not "〈변경됨〉" in note.text
				or not _shown("은제식기", note)
				or not _shown(source + " 참조", note)
			):
				return "연쇄 변경 미표시 · " + source
		var price: Control = canvas._panels["임시_감정가표"]
		if not _press("···", price) or not _press("끊기") or not _shown("숟가락\n직접 참조 1개가 풀립니다"):
			return "끊기 예고 미표시"
		if not await _capture("before-cut"):
			return "끊기 예고 저장 실패"
		return await _cycle_and_save()

	func _cycle_and_save() -> String:
		var view := _view()
		var board := view.board
		if not board.set_thread("임시_숟가락", "임시_감정서", true).is_empty():
			return "순환 시험용 실 연결 실패"
		var expected := board.view()
		var cycle := board.choose(SPOON, {"참조": FORM})
		if (
			not cycle.has("error")
			or cycle.get("path") != [SPOON, FORM, PRICE, SPOON]
			or board.view() != expected
		):
			return "순환 거절 또는 기존 선택 보존 실패"
		await _key(KEY_B)
		if not view._write_slot(1).is_empty():
			return "번호 슬롯 저장 실패"
		if (
			not board.set_thread("임시_숟가락", "임시_감정서", false).is_empty()
			or not board.choose(SPOON, null).is_empty()
		):
			return "저장 후 편집 실패"
		if not view._restore_slot(1).is_empty() or view.board.view() != expected:
			return "카드·실·선택과 표시값 복원 실패"
		return ""

	func _press(prefix: String, area: Node = _view().get_node("Board")) -> bool:
		for button: Button in area.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and button.text.begins_with(prefix):
				button.pressed.emit()
				return true
		return false

	func _shown(fragment: String, area: Node = _view().get_node("Board")) -> bool:
		for part: Control in area.find_children("*", "Control", true, false):
			if (
				(part is Button or part is Label)
				and part.is_visible_in_tree()
				and part.text == fragment
			):
				return true
		return false

	func _capture(name: String) -> bool:
		var args := OS.get_cmdline_user_args()
		if args.size() == 1:
			return true
		await get_tree().create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		var image := _root.get_texture().get_image()
		return image.save_png(args[1].path_join(name + ".png")) == OK
