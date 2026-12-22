extends SceneTree

const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Prompt = preload("res://scenes/dialogue/slot_prompt.gd")
const GROUPS := [
	["제0장_그믐밤_선택_장대", "제0장_그믐밤_선택_사슬", "제0장_그믐밤_선택_기록"],
	["제0장_마지막근무_선택_758", "제0장_마지막근무_선택_759", "제0장_마지막근무_선택_760"],
	["제0장_회색비둘기_선택_흰줄", "제0장_회색비둘기_선택_돌보", "제0장_회색비둘기_선택_손등불", "제0장_회색비둘기_선택_채비"],
]

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.gui_embed_subwindows = true
	TranslationServer.set_locale("ko")
	var view: Control = ViewScene.instantiate()
	view.autostart = false
	root.add_child(view)
	var panel: Control = view.get_node("Dialogue")
	var scroll: ScrollContainer = panel.get_node("Options")
	for large: bool in [false, true]:
		view._system_settings.large = large
		for group: Array in GROUPS:
			panel.run_options(group)
			await process_frame
			await process_frame
			_check(panel._choices.rows[0].text != group[0], "본편 번역")
			if large:
				_check(panel._choices.rows[0].em > 21, "확대 크기 유지")
			_check(root.get_visible_rect().encloses(scroll.get_global_rect()), "판 안에 목록 표시")
			_check(not scroll.get_v_scroll_bar().visible, "첫 화면에 모든 답 표시")
			for button: Button in panel._choices.get_children():
				_check(scroll.get_global_rect().encloses(button.get_global_rect()), button.text)
			panel.cancel_options()
	view._system_settings.large = false
	panel.run_options(GROUPS[0] + GROUPS[1] + GROUPS[2])
	await process_frame
	await process_frame
	_check(
		(
			panel._choice_range.is_visible_in_tree()
			and "/ 10" in panel._choice_range.text
			and "↓" in panel._choice_range.text
		),
		"선택 수"
	)
	panel.cancel_options()
	var window: Window = view.get_node("Confirm")
	var prompt := Prompt.new()
	var records: Array[Dictionary] = [
		{"label": "지워질 기록", "meta": "감정서", "line": tr("제0장_402_시작_17")},
		{"label": "새로 남길 기록", "meta": "채광소", "line": tr("제0장_채광소_서술_017").repeat(10)},
	]
	prompt.configure("빠른 저장에 덮어쓸까요?", "덮어쓰기", "", "", records)
	prompt._actions.hide()
	prompt._attach(window, "덮어쓰기", "다른 칸과 읽은 기록은 그대로 남습니다.")
	window.popup_centered()
	await process_frame
	await process_frame
	var layout := window.get_node("Layout")
	var scroll_area: ScrollContainer = layout.get_child(0)
	var footer: Control = layout.get_child(1)
	_check(scroll_area.get_v_scroll_bar().visible, "긴 미리보기만 스크롤")
	_check(scroll_area.get_rect().end.y <= footer.position.y, "미리보기와 안내 분리")
	var buttons: Control = layout.get_node("Buttons")
	_check(footer.get_rect().end.y <= buttons.position.y, "안내와 버튼 분리")
	_check(footer.get_child(0).text == "다른 칸과 읽은 기록은 그대로 남습니다." and footer.size.y > 0, "고정 안내")
	window.hide()
	view.free()
	quit(1 if _failed else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true
