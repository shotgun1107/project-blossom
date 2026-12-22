extends SceneTree

const Proof = preload("res://scenes/common/kit/proof.gd")

var _proof := Proof.new()
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		_failed = true


func _key(code: Key, target: Viewport = root) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		if is_instance_valid(target):
			target.push_input(event, true)
		await process_frame


func _click(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _run() -> void:
	root.add_child(_proof)
	await process_frame
	await process_frame
	var menu_font := _proof.kit.default_font as FontVariation
	const SANS = preload("res://fonts/NotoSansKR/NotoSansKR-500.ttf")
	const SERIF = preload("res://fonts/NotoSerifKR/NotoSerifKR-590.ttf")
	_check(menu_font != null and menu_font.base_font == SANS, "메뉴 본고딕 500")
	_check(_proof.kit.voice.base_font == SERIF, "대사 본명조 590")
	const PEN = preload("res://fonts/NanumPenScript/NanumPenScript-Regular.ttf")
	var hand: FontVariation = _proof.kit.hand
	_check(hand.base_font == PEN and hand.fallbacks == [_proof.kit.voice], "메모 나눔손글씨 펜")
	_check(not PEN.has_char(0x3008) and SERIF.has_char(0x3008), "펜에 없는 〈는 본명조로 표시")
	var line := _proof.line
	var answers := _proof.answers
	var slider := _proof.slider
	var tabs := _proof.tabs
	_check(line.copy.position.x > 0, "왼쪽 바늘 자리")
	await _key(KEY_X)
	_check(absf(line.copy.position.x) < .1, "오른쪽 바늘 자리")
	await _key(KEY_X)
	answers.rows[0].grab_focus()
	await _key(KEY_DOWN)
	_check(answers.rows[1].current and not answers.rows[0].current, "두 번째 답")
	tabs.tabs[0].grab_focus()
	await _key(KEY_RIGHT)
	_check(tabs.tabs[1].has_focus() and tabs.current == 0, "탭 이동만으로 열면 안 됨")
	await _key(KEY_ENTER)
	_check(tabs.current == 1, "탭 확정")
	slider.grab_focus()
	await _key(KEY_HOME)
	_check(slider.value == slider.min_value, "최솟값")
	await _key(KEY_END)
	_check(slider.value == slider.max_value, "최댓값")
	await _key(KEY_ESCAPE)
	_check(slider.value == slider.initial, "처음 값")
	_proof.toggle.grab_focus()
	await _key(KEY_RIGHT)
	_check(_proof.toggle.on and slider.focus_mode == Control.FOCUS_NONE, "즉시 출력 잠금")
	await _key(KEY_SPACE)
	_check(not _proof.toggle.on and slider.focus_mode == Control.FOCUS_ALL, "잠금 해제")
	await _click(_proof.entry)
	_check(not _proof.entry.current, "목록 클릭 한 번")
	await _click(_proof.toggle)
	_check(_proof.toggle.on, "스위치 클릭")
	var slot := _proof.slot
	slot.unreadable("01", "읽을 수 없음")
	_check(slot.disabled and not slot.action and not slot.excerpt, "손상 기록")
	var modal := Proof.Prompt.new()
	modal.configure("확인", "실행", "", "")
	_proof.command.grab_focus()
	modal.ask(_proof.command)
	await process_frame
	_check(modal.cancel.has_focus(), "기본 취소")
	await _key(KEY_TAB, modal.get_viewport())
	_check(modal.accept.has_focus(), "확인 창 내부 이동")
	await _key(KEY_ESCAPE, modal.get_viewport())
	_check(_proof.command.has_focus(), "취소 후 호출 위치 복귀")
	var replies: Array[bool] = []
	modal = Proof.Prompt.new()
	modal.configure("확인", "실행", "", "")
	modal.answered.connect(func(ok: bool) -> void: replies.append(ok))
	modal.ask(_proof.command)
	await process_frame
	await _click(_proof.entry)
	_check(replies == [false] and not _proof.entry.current, "바깥 클릭 취소 한 번")
	_check(_proof.command.has_focus(), "바깥 클릭 후 호출 위치 복귀")
	if not _failed:
		print("공용 부품 입력 검사 통과")
	quit(1 if _failed else 0)
