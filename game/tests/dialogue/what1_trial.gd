extends SceneTree

const Title = preload("res://scenes/title/title.tscn")
const View = preload("res://scenes/dialogue/view.gd")
const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const TEXT := "Dialogue/Line/Margin/Text/"
const START_CHOICES := [
	"길을 물어본다.",
	"혼자 찾아본다.",
	"시연용 견본 길로 들어간다.",
	"〈감정서 제402호〉 (0장 시험)",
]

var _view: View
var _name_revealed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var parent := (
		args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://../build/tmp")
	)
	var directory := parent.path_join(
		"what1-trial-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	if not _check(DirAccess.make_dir_recursive_absolute(directory) == OK, "시험 데이터 폴더"):
		quit(1)
		return
	var title := Title.instantiate()
	title.data_directory = directory
	root.add_child(title)
	_tap()
	_view = title.get_node_or_null("DialogueView") as View
	var passed := _check(_view != null, "타이틀에서 새 게임을 시작한다") and await _play()
	# 마지막 종 효과음이 끝난 뒤 씬을 정리한다.
	await create_timer(0.3).timeout
	title.free()
	passed = _remove_tree(directory) and passed
	if passed:
		print("WHAT 1: 타이틀부터 감정서 제402호 엔딩까지 통과")
	quit(0 if passed else 1)


func _play() -> bool:
	_view.playback_settings.instant_text = true
	_view.get_node("Dialogue").sync_playback_controls()
	if not await _line("시험_시작") or not await _pick("감정서_입구", START_CHOICES):
		return false
	if not await _lines("빈방", ["유압시작"]) or not await _close_paper("감정서머리말"):
		return false
	if (
		not await _lines("빈방", ["방머리", "의자", "규정하나", "규정둘", "규정셋", "규정넷", "규정다섯", "규정육", "낙인"])
		or not await _pick("감정서_빈방_회수도장")
	):
		return false
	if (
		not await _lines("빈방", ["침대틀", "회수보고", "손등독백"])
		or not await _lines("아홉펜스", ["정산전", "공동화차", "조사안내"])
		or not await _investigate()
	):
		return false
	if (
		not await _lines("아홉펜스", ["정산후", "장부", "잔액"])
		or not _check(_view._history.current["state"]["감정서.은확인"], "은 판별 결과를 본편에 반영한다")
	):
		return false
	return await _finish_story()


func _finish_story() -> bool:
	if (
		not await _lines("점검", ["격벽", "피아노"], [])
		or not await _lines("점검", ["셋", "둘", "작업계속"], ["지정점검등"])
	):
		return false
	if (
		not await _lines("폐기", ["소설", "여백", "내기첫줄", "다른필체", "내기답글", "양식"], [])
		or not await _pick("감정서_폐기_폐기도장")
	):
		return false
	if not await _lines("폐기", ["봉투"]) or not await _lines("개방", ["개방", "서명"], ["햇빛"]):
		return false
	if not await _lines("공제창구", ["시간선", "창구손"], ["암전"]) or not await _close_paper("감정서급여명세서"):
		return false
	if (
		not await _lines("공제창구", ["배차표"], ["암전"])
		or not await _lines("전당포", ["보관", "영수증", "램프", "손수건", "술", "소독", "낭비"], [])
	):
		return false
	return (
		await _lines("노점과방", ["빵", "꽁다리"], ["암전"])
		and await _lines("노점과방", ["홍차", "판돈", "손가락", "남은날", "소등", "유압끝"], [])
		and _check(_view.status.text == "엔딩 · 감정서제402호", "감정서 제402호 엔딩")
	)


func _investigate() -> bool:
	var site := _view.get_node_or_null("ModuleHost/Investigation") as Investigation
	if not _check(site != null and site.has_focus(), "현장조사의 입력을 연다"):
		return false
	_click(site.get_area_rect("침대틀").get_center())
	if not await _lines("아홉펜스", ["침대틀조각"]):
		return false
	var timer := create_timer(2)
	while is_instance_valid(site) and not site.can_save() and timer.time_left > 0:
		await process_frame
	if not _check(
		is_instance_valid(site) and site.can_save() and site.get_checked_ids() == ["침대틀"],
		"침대틀만 봐서는 조사가 끝나지 않는다"
	):
		return false
	await process_frame
	_click(site.get_area_rect("숟가락").get_center())
	return await _lines("아홉펜스", ["숟가락소리", "숟가락각인"])


func _close_paper(asset: String) -> bool:
	var popup := _view.get_node("PropPopup") as Control
	var image := popup.get_node("Image") as TextureRect
	if not _check(popup.visible and image.texture != null, "소품 팝업을 연다: " + asset):
		return false
	var expected: Dictionary = _view._program["assets"][asset]
	if not _check(image.texture.resource_path == expected["경로"], "지정한 종이를 표시한다: " + asset):
		return false
	await process_frame
	_tap()
	return _check(not popup.visible, "Enter로 종이를 닫는다: " + asset)


func _lines(beat: String, keys: Array[String], layers: Variant = null) -> bool:
	for key: String in keys:
		if not await _line("감정서_%s_%s" % [beat, key], layers):
			return false
	return true


func _line(key: String, layers: Variant = null) -> bool:
	var body := _view.get_node(TEXT + "Body") as Label
	var speaker := _view.get_node(TEXT + "Speaker") as Label
	var timer := create_timer(2)
	while not (body.is_visible_in_tree() and body.text == _view.tr(key)) and timer.time_left > 0:
		await process_frame
	if not _check(body.is_visible_in_tree() and body.text == _view.tr(key), "대사를 표시한다: " + key):
		return false
	if key == "감정서_개방_서명":
		if not _check(body.text == "서명: 주드", "서명에서 주드의 이름을 공개한다"):
			return false
		_name_revealed = true
	if not _check(
		_name_revealed or ("주드" not in body.text and (not speaker.visible or speaker.text != "주드")),
		"서명 앞에서는 이름을 표시하지 않는다: " + key
	):
		return false
	if layers != null:
		var stage := _view.get_node("Stage/Filters")
		var shown := stage.get_children().map(func(layer: ColorRect) -> String: return layer.name)
		if not _check(shown == layers, "무대의 필터 층: " + key):
			return false
		if (
			layers == ["암전"]
			and not _check(
				stage.get_node("암전").color == Color.BLACK, "이전 무대를 불투명한 암전으로 가린다: " + key
			)
		):
			return false
	await process_frame
	_tap()
	return true


func _pick(key: String, expected_labels: Array = []) -> bool:
	await process_frame
	var margin := _view.get_node("Dialogue/Options/Margin")
	if margin.get_child_count() > 0:
		var buttons := margin.get_child(0).get_children()
		if not expected_labels.is_empty():
			var labels := buttons.map(func(button: Button) -> String: return button.text)
			if not _check(labels == expected_labels, "본편 시작의 선택지 네 개를 순서대로 표시한다"):
				return false
			var entry: Button = buttons[3]
			for index in range(3):
				_tap(KEY_TAB)
				await process_frame
			if not _check(
				entry.has_focus() and entry.text == _view.tr(key), "Tab으로 WHAT 1 입구에 도달한다"
			):
				return false
			_tap()
			return true
		for button: Button in buttons:
			if button.text == _view.tr(key):
				_click(button.get_global_rect().get_center())
				return true
	return _check(false, "선택지를 표시한다: " + key)


func _tap(key: Key = KEY_ENTER) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)


func _remove_tree(directory: String) -> bool:
	var passed := true
	for folder: String in DirAccess.get_directories_at(directory):
		passed = _remove_tree(directory.path_join(folder)) and passed
	for file: String in DirAccess.get_files_at(directory):
		passed = (
			_check(DirAccess.remove_absolute(directory.path_join(file)) == OK, "시험 파일 정리")
			and passed
		)
	return _check(DirAccess.remove_absolute(directory) == OK, "시험 폴더 정리") and passed


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
