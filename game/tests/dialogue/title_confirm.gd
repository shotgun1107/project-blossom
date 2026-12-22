extends SceneTree

const TitleScene = preload("res://scenes/title/title.tscn")
const TITLE_QUESTION := "게임을 종료할까요?"
const PLAY_QUESTION := "게임을 종료할까요? 저장하지 않은 진행은 사라집니다."
const RETURN_QUESTION := "저장하지 않은 진행이 사라집니다.\n타이틀로 돌아갈까요?"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(10.0).timeout.connect(quit.bind(2))
	var title := TitleScene.instantiate()
	title.program_path = "res://tests/dialogue/fixtures/slots/program.json"
	title.data_directory = (
		"user://title-confirm-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	root.add_child(title)
	await process_frame

	var logo: Label = title.get_node("Title")
	var resume: Button = title.get_node("Menu/Buttons/Resume")
	var quit_button: Button = title.get_node("Menu/Buttons/Quit")
	_check(
		(
			logo.is_visible_in_tree()
			and logo.text == "Project Blossom"
			and logo.get_child_count() == 0
		),
		"첫 화면에 작품 로고만 표시한다"
	)
	_check(resume.disabled, "처음에는 이어하기가 비활성이다")
	quit_button.grab_focus()
	_check(quit_button.get_draw_mode() == BaseButton.DRAW_NORMAL, "초점을 눌림으로 표시하지 않는다")
	_key(root, KEY_ENTER, true)
	_check(quit_button.get_draw_mode() == BaseButton.DRAW_PRESSED, "Enter를 누르는 동안 눌림을 표시한다")
	_key(root, KEY_ENTER, false)
	_expect_question(title._confirm, TITLE_QUESTION)
	_check(quit_button.has_focus(), "종료를 취소하면 타이틀의 종료 버튼으로 돌아간다")

	title.get_node("Menu/Buttons/NewGame").pressed.emit()
	await process_frame
	var view := title.get_node_or_null("DialogueView")
	if _check(view != null, "대사 화면에서 새 게임을 시작한다"):
		_check(not logo.is_visible_in_tree(), "대사 화면에서는 작품 로고를 숨긴다")
		root.close_requested.emit()
		_expect_question(view._confirm, PLAY_QUESTION)
		view.get_node("HistoryControls/ReturnToTitle").pressed.emit()
		_expect_question(view._confirm, RETURN_QUESTION)
		view.get_node("HistoryControls/ReturnToTitle").pressed.emit()
		view._confirm.get_node("Layout/Buttons/Yes").pressed.emit()
		await process_frame
		await process_frame
		_check(logo.is_visible_in_tree() and not resume.disabled, "타이틀에서 작품 로고와 이어하기를 표시한다")
		root.close_requested.emit()
		_expect_question(title._confirm, TITLE_QUESTION)

	for relative: String in ["saves/auto.json", "saves", "read.json", ""]:
		var path: String = title.data_directory.path_join(relative)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			DirAccess.remove_absolute(path)
	title.free()
	# 오디오 서버가 재생 종료를 처리할 시간을 준다.
	await create_timer(0.3).timeout
	if _failures == 0:
		print("타이틀 확인창 검사 통과")
	quit(0 if _failures == 0 else 1)


func _expect_question(confirm: Window, expected: String) -> void:
	var question: Label = confirm.get_node("Layout/Question")
	var yes: Button = confirm.get_node("Layout/Buttons/Yes")
	var no: Button = confirm.get_node("Layout/Buttons/No")
	var verb := "돌아가기" if expected == RETURN_QUESTION else "끝내기"
	_check(no.text == "취소" and yes.text == verb, "취소와 실행 동사를 표시한다")
	_check(no.get_index() < yes.get_index(), "취소를 실행 동사 앞에 둔다")
	_check(confirm.visible and question.text == expected, "확인 문구: " + expected)
	_check(no.has_focus(), "기본 초점은 아니요에 둔다")
	_check(
		(
			yes.get_theme_stylebox("normal") == no.get_theme_stylebox("normal")
			and yes.get_theme_color("font_color") != no.get_theme_color("font_color")
		),
		"위험은 글자색으로 구분하고 기본 테는 두 버튼이 같다"
	)
	_key(confirm, KEY_LEFT, true)
	_key(confirm, KEY_LEFT, false)
	_check(
		(
			yes.has_focus()
			and yes.get_theme_color("font_focus_color") == yes.get_theme_color("font_color")
		),
		"예로 초점을 옮겨도 위험 글자색을 유지한다"
	)
	_key(confirm, KEY_RIGHT, true)
	_key(confirm, KEY_RIGHT, false)
	_check(no.has_focus(), "아니요로 초점을 되돌린다")
	_key(confirm, KEY_ENTER, true)
	_key(confirm, KEY_ENTER, false)
	_check(not confirm.visible, "기본 초점에서 Enter로 확인창을 닫는다")


func _key(window: Window, code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	window.push_input(event, true)


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failures += 1
		push_error(message)
	return condition
