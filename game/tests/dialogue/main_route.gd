extends SceneTree

const Title = preload("res://scenes/title/title.gd")
const Surface = preload("res://scenes/dialogue/archive_surface.gd")
const View = preload("res://scenes/dialogue/view.gd")
const Format = preload("res://dialogue/format.gd")

# 본편 승인 전에는 현재 팩의 안내 갈래로 조작 검사를 돌린다.
const CHOICES := ["시험_안내선택"]
const ENDING := "함께도착"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: String = ProjectSettings.get_setting("application/run/main_scene")
	var title := (load(scene) as PackedScene).instantiate() as Title
	title.data_directory = OS.get_cmdline_user_args()[0]
	root.add_child(title)
	if not _archive_labels(title._slots) or not await _board_area():
		quit(1)
		return
	var error := await follow(title, CHOICES, ENDING, true)
	if not error.is_empty():
		push_error("본편 경로 실패 · " + error)
		quit(1)
		return
	print("본편 경로 완주 · " + ENDING)
	quit()


# 내보내기는 편집기 배치 속성이 없는 하위 씬의 앵커를 왼쪽 위로 되돌린다. 팩에서만 판이 사라진다.
func _board_area() -> bool:
	var view := Title.ViewScene.instantiate() as View
	view.autostart = false
	root.add_child(view)
	await process_frame
	var plane: Control = view.get_node("Board/Content/Plane")
	var area := plane.size
	view.free()
	if area.x < 900 or area.y < 400:
		push_error("팩에서 추리 보드의 판 넓이가 사라졌습니다 · %s" % area)
		return false
	return true


func _archive_labels(slots: Title.SlotsWindow) -> bool:
	var labels := {
		"제0장_402_감정서": "〈감정서 제402호〉",
		"제0장_채광소_점심": "〈채광소〉",
		"제0장_맑은소리_광장": "〈맑은 소리〉",
		"제0장_그믐밤_감정": "〈15도의 그믐밤〉",
		"제0장_마지막근무_감정범위": "〈반복되는 마지막 근무〉",
		"제0장_회색비둘기_가리기": "〈회색비둘기 다리 4호〉",
		"제0장_일상목록": "제0장",
		"이름없는장면": "",
	}
	var ok := true
	for scene: String in labels:
		var summary := slots._summary_text({"scene": scene, "modified": 1})
		var place := summary.get_slice("\n", 0)
		if Surface.section_title(scene) != labels[scene] or place != labels[scene]:
			push_error("기록과 저장의 구간 이름 불일치 · " + scene)
			ok = false
	var row := preload("res://scenes/dialogue/archive_line.gd").new()
	row.speaker = "주드 뒤랑"
	var who := row._speaker_paragraph()
	if who.get_line_count() != 1 or row.SPEAKER_X + who.get_size().x >= row._body_x():
		push_error("기록 화자 이름이 줄을 넘거나 본문과 겹칩니다.")
		ok = false
	row.free()
	return ok


# 이전 버전처럼 원본 팩의 시작 커서에서 저장해 새 게임 위에 불러온다.
static func restore_start(view: View) -> String:
	var data := View.SlotRestore.read_program(view.program_path)
	if data.has("error"):
		return data["error"]
	var old := Title.ViewScene.instantiate() as View
	old.autostart = false
	old.slots_path = view.slots_path
	old.clues_path = view.clues_path
	view.add_child(old)
	old.play(data.program, data.hash)
	var error := old._write_slot(View.SlotStore.AUTO)
	old.free()
	return error if not error.is_empty() else view._restore_slot(View.SlotStore.AUTO)


static func follow(title: Title, choices: Array, ending: String, main_pack := false) -> String:
	var tree := title.get_tree()
	await tree.process_frame
	if not _click(title.get_node("Menu/Buttons/NewGame")):
		return "새 게임 버튼을 누를 수 없습니다."
	await tree.process_frame
	var view := title.get_node_or_null("DialogueView") as View
	if view == null:
		return "새 게임으로 대사 화면을 열지 못했습니다."

	if main_pack:
		var first := "제0장_402_시작_17"
		var point := view._history.current
		var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
		if (
			point.get("cursor", {}).get("scene") != "제0장_402_시작"
			or point.get("event", {}).get("글") != first
			or not view._history.previous.is_empty()
			or not body.is_visible_in_tree()
			or body.text != view.tr(first)
		):
			return "새 게임 첫 화면이 0장 첫 줄과 다릅니다."
		var error := restore_start(view)
		if not error.is_empty() or view._history.current.event.get("글") != "시험_시작":
			return "이전 시작 슬롯 복원 실패 · " + error

	var index := 0
	var previous := {}
	while true:
		var deadline := Time.get_ticks_msec() + 3000
		while view._history.current.is_empty() or is_same(previous, view._history.current):
			if not view._running or Time.get_ticks_msec() >= deadline:
				return "진행 중단 · %s · %s" % [previous.get("cursor", {}), view.status.text]
			await tree.process_frame
		previous = view._history.current
		var event: Dictionary = previous["event"]
		# 새로 생긴 버튼의 배치가 끝난 뒤 실제 화면 좌표로 누른다.
		await tree.process_frame
		match event["op"]:
			"대사":
				var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
				var text := Format.render(view.tr(event["글"]), event.get("substitutions", {}))
				if not body.is_visible_in_tree() or text.is_empty() or body.text != text:
					return "대사 표시 불일치 · " + event["글"]
				var advance: Button = view.get_node("Dialogue/Line/Margin/Text/Advance")
				if body.visible_characters != -1:
					if not _click(advance):
						return "대사를 펼칠 수 없습니다 · " + event["글"]
					await tree.process_frame
				if not _click(advance):
					return "대사를 넘길 수 없습니다 · " + event["글"]
			"선택":
				if index >= choices.size():
					return "경로에 지정하지 않은 선택입니다 · " + str(event["options"])
				var key: String = choices[index]
				var position: int = event["options"].find(key)
				if position < 0:
					return "선택지를 찾을 수 없습니다 · " + key
				var options := view.get_node("Dialogue/Options/Margin").get_child(0)
				var button := options.get_child(position) as Button
				var text := view.tr(key)
				var values := Format.capture(text, view._program["characters"], view.tr)
				if button.text != Format.render(text, values) or not _click(button):
					return "선택지를 누를 수 없습니다 · " + key
				index += 1
			"엔딩":
				if index != choices.size() or event["값"] != ending:
					return "경로 불일치 · 선택 %d개 뒤 엔딩 %s (기대 %s)" % [index, event["값"], ending]
				if (
					view._running
					or not view.status.is_visible_in_tree()
					or view.status.text != "엔딩"
				):
					return "엔딩 표시 실패 · " + ending
				return ""
			_:
				return "지원하지 않는 대기점 · " + str(event)
	return "엔딩에 도착하지 못했습니다."


static func _click(button: Button) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	var point := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		button.get_viewport().push_input(event, true)
	return true
