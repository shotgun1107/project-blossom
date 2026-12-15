extends SceneTree

const Route = preload("res://tests/dialogue/main_route.gd")
const Title = preload("res://scenes/title/title.gd")
const TitleScene = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const FIRST := "같은 글 키의 첫 문구만 바꾸었다."


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var changed := await _changed_first_line()
	var blocked := await _blocked_advance()
	var wrong := await _wrong_ending()
	if not changed or not blocked or not wrong:
		quit(1)
		return
	print("첫 문구 변경과 진행 차단 구별 확인")
	quit()


func _new_title(name: String) -> Title:
	var title := TitleScene.instantiate() as Title
	title.data_directory = OS.get_cmdline_user_args()[0].path_join(name)
	root.add_child(title)
	return title


func _changed_first_line() -> bool:
	var translation := Translation.new()
	translation.locale = "es"
	translation.add_message("시험_시작", FIRST)
	TranslationServer.add_translation(translation)
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	var title := _new_title("changed")
	var seen: Array[String] = []
	title.get_node("Menu/Buttons/NewGame").pressed.connect(
		func() -> void:
			seen.append(title.get_node("DialogueView/Dialogue/Line/Margin/Text/Body").text)
	)
	var error := await Route.follow(title, ["시험_안내선택"], "함께도착")
	title.free()
	TranslationServer.set_locale(locale)
	TranslationServer.remove_translation(translation)
	if seen != [FIRST] or not error.is_empty():
		push_error("첫 문구를 바꿔도 같은 엔딩에 도착해야 합니다 · " + error)
		return false
	return true


func _blocked_advance() -> bool:
	var title := _new_title("blocked")
	title.get_node("Menu/Buttons/NewGame").pressed.connect(
		func() -> void:
			var panel := title.get_node("DialogueView/Dialogue")
			var advance: Button = panel.get_node("Line/Margin/Text/Advance")
			advance.pressed.disconnect(panel._on_advance)
	)
	var error := await Route.follow(title, ["시험_안내선택"], "함께도착")
	var view := title.get_node_or_null("DialogueView") as View
	var at_start: bool = (
		view != null
		and view._running
		and view._history.current.get("event", {}).get("글") == "시험_시작"
	)
	title.free()
	if not at_start or not error.begins_with("진행 중단"):
		push_error("진행 버튼의 연결이 끊기면 같은 대기점에서 실패해야 합니다 · " + error)
		return false
	return true


func _wrong_ending() -> bool:
	var title := _new_title("wrong-ending")
	var error := await Route.follow(title, ["시험_혼자선택"], "함께도착")
	title.free()
	if not error.begins_with("경로 불일치") or not error.contains("혼자도착"):
		push_error("지정한 엔딩과 다른 엔딩에 도착하면 실패해야 합니다 · " + error)
		return false
	return true
