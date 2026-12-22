extends SceneTree

const Scene = preload("res://scenes/dialogue/view.tscn")
const Source = preload("res://scenes/dialogue/program_source.gd")
const PREFIX := "제0장_회색비둘기_"
const MAX_SORTS := 32
# 순서 B의 종막. 신호와 매듭을 겪은 뒤 쇠고리로 재사망해야 가설 세 개가 모두 열린다.
const ROUTE := (
	"인사 대장 되묻기 손등불 돌보 흰줄 채비 맨손 고정 벌레 장력 "
	+ "답신 신호 부탁 건너뛰기 재시험 부표 여분줄 매듭 숨고르기 가설 관찰매듭 "
	+ "재선택 마른자리 붙잡기 쇠고리 숨고르기 가설 관찰쇠고리"
)

var _sorts := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	TranslationServer.set_locale("ko")
	root.size = Vector2i(960, 540)
	var view: Control = Scene.instantiate()
	view.autostart = false
	view.slots_path = OS.get_cmdline_user_args()[0].path_join("regression-crash")
	root.add_child(view)
	var data := Source.new().read(view.program_path)
	var error: String = data.get("error", "")
	if error.is_empty():
		data.program.entry = PREFIX + "시작"
		error = await _play(view, data)
	view.free()
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	print("쇠고리 재사망 뒤 건너뛰기 선택 확인")
	quit()


func _play(view: Control, data: Dictionary) -> String:
	var route := ROUTE.split(" ")
	var panel: Control = view.get_node("Dialogue")
	var scroll: ScrollContainer = panel.get_node("Options")
	scroll.sort_children.connect(_guard.bind(scroll))
	panel.instant_text = true
	view.play(data.program, data.hash)
	var index := 0
	var last := ""
	for step in 1200:
		_sorts = 0
		await process_frame
		if _sorts > MAX_SORTS:
			return "선택지 재배치가 한 프레임 안에 끝나지 않음 · " + last
		if not view._running or view._history.current.is_empty():
			return "종막 진행 실패 · " + view.status.text
		var event: Dictionary = view._history.current.event
		if event.op == "대사":
			last = event["글"]
			panel._advance.pressed.emit()
			continue
		if event.op != "선택" or not scroll.visible:
			return "선택이 열리지 않음 · " + last
		if index == route.size():
			return await _check_skip(panel, last)
		var option: int = event.options.find(PREFIX + "선택_" + route[index])
		if option < 0:
			return "선택 누락 · " + route[index]
		panel._choices.get_child(option).pressed.emit()
		index += 1
	return "종막 진행 한도 초과 · " + last


# 같은 프레임의 정렬이 계속되면 다음 process_frame도 오지 않는다.
# 목록을 숨겨 재배치를 끊고 메시지 큐가 가득 차기 전에 실패를 보고한다.
func _guard(scroll: ScrollContainer) -> void:
	_sorts += 1
	if _sorts > MAX_SORTS:
		scroll.hide()


func _check_skip(panel: Control, last: String) -> String:
	var keys := ["재시험", "재선택", "바로가기"]
	var buttons: Array = panel._choices.get_children()
	if last != PREFIX + "건너뛰기_907_2" or buttons.size() != keys.size():
		return "건너뛰기 선택 위치 또는 개수 불일치 · " + last
	for i in keys.size():
		var button: Button = buttons[i]
		_sorts = 0
		button.grab_focus()
		await process_frame
		var key: String = PREFIX + "선택_" + keys[i]
		if button.text == key or button.text != panel.tr(key) or not button.has_focus():
			return "건너뛰기 선택 불일치 · " + keys[i]
		if not panel._options.get_global_rect().encloses(button.get_global_rect()):
			return "건너뛰기 선택 가림 · " + keys[i]
	return ""
