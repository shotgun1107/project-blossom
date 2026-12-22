extends SceneTree

const Format = preload("res://dialogue/format.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const CHARACTERS := {
	"첫째": {"이름": "format_first"},
	"둘째": {"이름": "format_second"},
	"셋째": {"이름": "format_third"},
}

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(10).timeout.connect(
		func() -> void:
			push_error("대사 포맷 검사가 시간 안에 완료되지 않았습니다.")
			quit(1)
	)
	TranslationServer.set_locale("ko")
	var viewport_size := Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"),
	)
	root.size = viewport_size
	await _format_scene()
	await _check_demo_fit(0)
	await _check_demo_fit(1)
	if not _failed:
		print("인물 치환·한국어 조사·시험 대본 화면 검사 통과")
	quit(1 if _failed else 0)


func _format_scene() -> void:
	var translation := Translation.new()
	translation.locale = "ko"
	translation.add_message("format_first", "설화")
	translation.add_message("format_second", "채운")
	translation.add_message("format_third", "하늘")
	translation.add_message("format_line", "{둘째:이/가} {첫째:과/와} 만나 {셋째:으로/로} 간다. {첫째}도 간다.")
	translation.add_message("format_choice", "{둘째:으로/로} 검색한다.")
	TranslationServer.add_translation(translation)
	var pairs := {
		"이/가": ["채운이", "설화가"],
		"은/는": ["채운은", "설화는"],
		"을/를": ["채운을", "설화를"],
		"과/와": ["채운과", "설화와"],
		"으로/로": ["채운으로", "설화로"],
		"이나/나": ["채운이나", "설화나"],
		"이랑/랑": ["채운이랑", "설화랑"],
		"아/야": ["채운아", "설화야"],
	}
	for pair: String in pairs:
		var template := "{둘째:%s} {첫째:%s}" % [pair, pair]
		var values := Format.capture(template, CHARACTERS, translation.get_message)
		_check(Format.render(template, values) == " ".join(pairs[pair]), "조사 쌍 %s의 받침 유무" % pair)
	_check(
		Format.render("{이름}", {"이름": "{다른자리}", "다른자리": "다시 치환"}) == "{다른자리}",
		"끼워 넣은 이름은 다시 치환하지 않는다"
	)

	var view := _new_view()
	view.slots_path = (
		ProjectSettings
		. globalize_path("res://../build/tmp")
		. path_join(
			"format-slot-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()],
		)
	)
	var program := {
		"entry": "시작",
		"variables": {},
		"characters": CHARACTERS,
		"scenes":
		{
			"시작":
			[
				{"op": "대사", "인물": null, "글": "format_line"},
				{"op": "선택", "값": [{"글": "format_choice"}]},
				{"op": "엔딩", "값": "완료"},
			],
		}
	}
	view.play(program, "format-fixture")
	var expected := "채운이 설화와 만나 하늘로 간다. 설화도 간다."
	var body: Label = view.get_node("Dialogue/Line/Margin/Text/Body")
	_check(body.text == expected, "대사창이 번역된 이름과 ㄹ 받침 예외를 표시한다")
	view._save_slot(1)
	view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
	var button := _choice(view, 0)
	if _check(button != null, "포맷 시험의 선택지가 보인다"):
		_check(button.text == "채운으로 검색한다.", "선택지에 이름과 조사를 표시한다")
		button.pressed.emit()
		_check(
			view.status.text == "엔딩" and view._history.current["event"]["값"] == "완료",
			"치환된 선택지도 원래 글 키로 선택된다"
		)
	translation.add_message("format_second", "구름")
	view.get_node("HistoryControls/OpenBacklog").pressed.emit()
	var rows: VBoxContainer = view.get_node("Backlog/Layout/Scroll/Entries")
	var labels := rows.get_children().filter(func(node: Node) -> bool: return node is BaseButton)
	_check(
		(
			labels.map(func(row: BaseButton) -> String: return row.text)
			== ["구간 · 시작", expected, "고른 선택 · 채운으로 검색한다."]
		),
		"백로그의 구간과 선택, 표시 당시 이름과 조사를 보존한다"
	)
	_check(view.rewind() and view.rewind(), "대사까지 되감는다")
	_check(body.text == expected, "되감은 대사도 표시 당시의 치환값을 쓴다")
	_check_slot_restore(view, body, expected)
	view.queue_free()
	await process_frame
	TranslationServer.remove_translation(translation)


func _check_slot_restore(view: View, body: Label, expected: String) -> void:
	var path := view.slots_path.path_join("1.json")
	var original := FileAccess.get_file_as_string(path)
	if not _check(not original.is_empty(), "치환값이 있는 대사를 슬롯에 저장한다"):
		return
	var result := view._slot_store.load_slot(1)
	if _check(result.has("history"), "치환값이 있는 슬롯을 읽는다"):
		var previous_history := view._history
		view._load_slot(1)
		_check(view._history != previous_history, "불러오기가 슬롯의 스냅샷으로 교체한다")
		_check(body.text == expected, "불러온 대사는 번역이 바뀌어도 저장 시점의 치환값을 표시한다")
		var values: Dictionary = view._history.current["backlog"][0]["substitutions"]
		_check(values["둘째:이/가"] == "채운이", "복원된 백로그도 저장 시점의 값을 보존한다")
	var before := view._history
	for corrupt_value: Variant in [42, "다른 이름"]:
		var data: Dictionary = JSON.parse_string(original)
		var current: Dictionary = data["current"]
		current["event"]["substitutions"]["둘째:이/가"] = corrupt_value
		if corrupt_value is int:
			# 두 곳이 같아도 문자열이 아닌 값은 거부해야 한다.
			current["backlog"][0]["substitutions"]["둘째:이/가"] = corrupt_value
		var damaged := JSON.stringify(data)
		var file := FileAccess.open(path, FileAccess.WRITE)
		if not _check(file != null, "시험 슬롯을 손상시킬 수 있다"):
			break
		file.store_string(damaged)
		file.close()
		var error: String = view._slot_store.load_slot(1).get("error", "")
		var reason := "치환값" if corrupt_value is int else "백로그 마지막 항목"
		_check(
			error.contains("슬롯 1 · current") and error.contains(reason), "손상된 치환값을 거부한다 · " + reason
		)
		view._load_slot(1)
		_check(view._history == before and body.text == expected, "손상 슬롯은 현재 게임을 보존한다")
		_check(FileAccess.get_file_as_string(path) == damaged, "손상 슬롯의 원본을 보존한다")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(view.slots_path)


func _check_demo_fit(index: int) -> void:
	var view := _new_view()
	view.play_file("res://generated/dialogue/program.json")
	await _settle_layout()
	if _check_line_fit(view):
		view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
		await _settle_layout()
		var box: Control = view.get_node("Dialogue/Options")
		for option in range(2):
			var button := _choice(view, option)
			if _check(button != null and button.is_visible_in_tree(), "시험 대본의 선택지가 보인다"):
				var minimum := button.get_minimum_size()
				_check(
					button.size.x >= minimum.x and button.size.y >= minimum.y,
					"선택지 글이 버튼에 들어간다 · " + button.text
				)
				_check(
					box.get_global_rect().encloses(button.get_global_rect()),
					"버튼이 선택창에 들어간다 · " + button.text
				)
		_check(view.get_global_rect().encloses(box.get_global_rect()), "선택창이 화면 안에 들어간다")
		var choice := _choice(view, index)
		if choice != null:
			choice.pressed.emit()
			await _settle_layout()
			if _check_line_fit(view):
				view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()
				var ending: String = ["함께도착", "혼자도착"][index]
				_check(
					view.status.text == "엔딩" and view._history.current["event"]["값"] == ending,
					"시험 대본의 두 갈래를 끝까지 검사한다"
				)
	view.queue_free()
	await process_frame


func _check_line_fit(view: View) -> bool:
	var box: Control = view.get_node("Dialogue/Line")
	var body: Label = box.get_node("Margin/Text/Body")
	if not _check(body.is_visible_in_tree(), "시험 대본의 한국어 대사가 보인다"):
		return false
	_check(
		body.get_line_count() > 0 and body.get_line_count() == body.get_visible_line_count(),
		"대사 줄이 모두 보인다 · " + body.text
	)
	_check(box.get_global_rect().encloses(body.get_global_rect()), "본문이 대사창에 들어간다 · " + body.text)
	_check(view.get_global_rect().encloses(box.get_global_rect()), "대사창이 화면 안에 들어간다")
	return true


func _settle_layout() -> void:
	for frame in range(3):
		await process_frame


func _choice(view: View, index: int) -> Button:
	var margin: MarginContainer = view.get_node("Dialogue/Options/Margin")
	if margin.get_child_count() == 0 or margin.get_child(0).get_child_count() <= index:
		return null
	return margin.get_child(0).get_child(index) as Button


func _new_view() -> View:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	root.add_child(view)
	view.get_node("Dialogue").instant_text = true
	return view


func _check(condition: bool, message: String) -> bool:
	if not condition:
		_failed = true
		push_error(message)
	return condition
