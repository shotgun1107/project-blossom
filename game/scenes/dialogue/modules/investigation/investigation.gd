extends Control

signal finished(bundle: Dictionary)
signal request_lines(id: String)
signal save_allowed_changed(allowed: bool)
signal focus_changed(id: String)
signal area_checked(id: String)

enum Phase { CLOSED, SELECTING, REQUESTED, READING }

const Condition = preload("res://dialogue/condition.gd")
const ProgramSource = preload("res://scenes/dialogue/program_source.gd")
const AREA_UNITS := 1000.0
const SELECTING_SNAPSHOT := "selecting"
const SNAPSHOT_FIELDS := ["site", "phase", "checked", "focus"]
const SITE_NAMES := {1: "수문 앞", 2: "두 번 울리는 문 앞"}

@export_file("*.json") var program_path := "res://generated/dialogue/program.json"
# 표시 씬은 이 모듈의 자식으로 붙고, 상태를 읽은 뒤 배경의 뷰포트 사각형을 전달한다.
@export var display_scene: PackedScene

var restore_source: ProgramSource

var _phase := Phase.CLOSED
var _areas: Dictionary[String, Dictionary] = {}
var _site_number := 0
var _site: Dictionary
var _results: Array
var _focus_id := ""
var _checked_ids: Array[String] = []
var _pending_id := ""
var _pressed_id := ""
var _background_path := ""
var _background_rect := Rect2()
var _background_to_viewport: Callable
var _last_background_transform := Transform2D.IDENTITY


func _ready() -> void:
	grab_focus()
	_attach_display()


func start(args: Dictionary) -> void:
	var data := _read_site(args)
	if data.has("error"):
		push_error(data["error"])
		return
	_open_site(data, [], data["areas"].keys()[0])


func _attach_display() -> void:
	# 트리 밖에서 상태를 준비한 씬은 _ready에서 붙인다.
	if display_scene != null and not _background_path.is_empty():
		add_child(display_scene.instantiate())


func get_background_path() -> String:
	return _background_path


func get_site_name() -> String:
	return SITE_NAMES.get(_site_number, "현장조사")


func get_area_ids() -> Array[String]:
	return _areas.keys()


func get_focus_id() -> String:
	return _focus_id


func get_checked_ids() -> Array[String]:
	return _checked_ids.duplicate()


# 표시 층은 뷰포트 사각형이나, 실제 그린 로컬 사각형과 그 좌표계를 전달한다.
func set_background_rect(rect: Rect2, source: CanvasItem = null) -> void:
	var to_viewport := Callable()
	if source != null:
		to_viewport = source.get_global_transform_with_canvas
	if rect != _background_rect or to_viewport != _background_to_viewport:
		_pressed_id = ""
		_background_rect = rect
		_background_to_viewport = to_viewport


func get_area_rect(id: String, in_viewport := true) -> Rect2:
	var units: Array = _areas[id]["사각형"]
	var origin := _background_rect.position
	var extent := _background_rect.size
	var rect := Rect2(
		origin.x + extent.x * units[0] / AREA_UNITS,
		origin.y + extent.y * units[1] / AREA_UNITS,
		extent.x * units[2] / AREA_UNITS,
		extent.y * units[3] / AREA_UNITS
	)
	if in_viewport and not _background_to_viewport.is_null():
		if not _background_to_viewport.is_valid():
			return Rect2()
		var transform: Transform2D = _background_to_viewport.call()
		return transform * rect
	return rect


func handle_play_input(event: InputEvent) -> void:
	if _phase != Phase.SELECTING:
		return
	if event is InputEventMouseMotion:
		var hovered := _area_at(event.position)
		if not hovered.is_empty():
			_set_focus(hovered)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var target := _area_at(event.position)
		if event.pressed:
			_pressed_id = target
		else:
			var pressed := _pressed_id
			_pressed_id = ""
			if not target.is_empty() and target == pressed:
				_set_focus(target)
				_request(target)
	elif event is InputEventKey:
		if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
			_move_focus(-1)
		elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
			_move_focus(1)
		elif event.is_action_released(&"ui_accept"):
			_request(_focus_id)


func pause_for_lines() -> void:
	if _phase == Phase.REQUESTED:
		focus_mode = FOCUS_NONE
		_set_phase(Phase.READING)


func resume_after_lines() -> void:
	if _phase != Phase.READING or _pending_id.is_empty():
		return
	var id := _pending_id
	_pending_id = ""
	_checked_ids.append(id)
	area_checked.emit(id)
	if _phase != Phase.READING:
		return
	if _includes_all(_checked_ids, _site["완료"]["필수"]):
		_finish()
	else:
		focus_mode = FOCUS_ALL
		grab_focus()
		_set_phase(Phase.SELECTING)


func can_save() -> bool:
	return _phase == Phase.SELECTING


func snapshot() -> Variant:
	if not can_save():
		return null
	return {
		"site": _site_number,
		"phase": SELECTING_SNAPSHOT,
		"checked": _checked_ids.duplicate(),
		"focus": _focus_id,
	}


func restore(args: Dictionary, saved: Dictionary) -> bool:
	# 장착한 씬이 검증 때 읽은 다른 대본까지 보관하지 않도록 이 호출에서만 쓴다.
	var source := restore_source
	restore_source = null
	if (
		saved.size() != SNAPSHOT_FIELDS.size()
		or not saved.has_all(SNAPSHOT_FIELDS)
		or not saved["phase"] is String
		or saved["phase"] != SELECTING_SNAPSHOT
		or not Condition.is_script_integer(saved["site"])
		or not saved["checked"] is Array
	):
		return false
	var data := _read_site(args, source)
	if data.has("error") or saved["site"] != data["number"]:
		return false
	var areas: Dictionary = data["areas"]
	var focus: Variant = saved["focus"]
	if not focus is String or not areas.has(focus):
		return false
	var checked: Array[String] = []
	for id: Variant in saved["checked"]:
		if not id is String or not areas.has(id) or id in checked:
			return false
		checked.append(id)
	if _includes_all(checked, data["site"]["완료"]["필수"]):
		return false
	_open_site(data, checked, focus)
	return true


func cancel() -> void:
	_pending_id = ""
	_set_phase(Phase.CLOSED)


func _read_site(args: Dictionary, source: ProgramSource = null) -> Dictionary:
	var number: Variant = args.get("현장")
	if args.size() != 1 or not Condition.is_script_integer(number) or number <= 0:
		return {"error": "현장조사에는 양의 정수 현장 번호 하나가 필요합니다."}
	if source == null:
		source = ProgramSource.new()
	var data := source.read(program_path)
	if data.has("error"):
		return data
	var program: Dictionary = data["program"]
	var sites: Dictionary = program.get("investigations", {})
	var key := str(int(number))
	if not sites.has(key):
		return {"error": "현장조사 번호 %s가 실행 대본에 없습니다." % key}
	var site: Dictionary = sites[key]
	var areas: Dictionary[String, Dictionary] = {}
	for area: Dictionary in site["영역"]:
		areas[area["ID"]] = area
	return {
		"number": int(number),
		"site": site,
		"areas": areas,
		"results": program["modules"][site["모듈"]]["결과"],
		"background_path": program["assets"][site["배경"]]["경로"],
	}


func _open_site(data: Dictionary, checked: Array[String], focus: String) -> void:
	_site_number = data["number"]
	_site = data["site"]
	_areas = data["areas"]
	_results = data["results"]
	_background_path = data["background_path"]
	_checked_ids = checked
	_pending_id = ""
	_set_focus(focus)
	if is_node_ready():
		_attach_display()
	_set_phase(Phase.SELECTING)


func _area_at(point: Vector2) -> String:
	var bounds := _background_rect
	if not _background_to_viewport.is_null():
		if not _background_to_viewport.is_valid():
			return ""
		# 캔버스만 움직여도 입력 시점에 그리기와 같은 변환을 쓴다.
		var transform: Transform2D = _background_to_viewport.call()
		if transform != _last_background_transform:
			_pressed_id = ""
			_last_background_transform = transform
		if (
			transform.x.y == 0.0
			and transform.y.x == 0.0
			and transform.x.x > 0.0
			and transform.y.y > 0.0
		):
			# 축에 평행한 확대에서는 그려진 경계를 역행렬 오차 없이 뷰포트에서 비교한다.
			bounds = transform * bounds
		elif is_zero_approx(transform.determinant()):
			return ""
		else:
			point = transform.affine_inverse() * point
	if not bounds.has_point(point):
		return ""
	# 표시용 Rect2의 위치·크기를 따로 반올림하지 않고 같은 천분율 경계를 비교한다.
	var x := (point.x - bounds.position.x) * AREA_UNITS
	var y := (point.y - bounds.position.y) * AREA_UNITS
	var width := bounds.size.x
	var height := bounds.size.y
	for id: String in _areas:
		var units: Array = _areas[id]["사각형"]
		if (
			x >= units[0] * width
			and x < (units[0] + units[2]) * width
			and y >= units[1] * height
			and y < (units[1] + units[3]) * height
		):
			return id
	return ""


func _move_focus(direction: int) -> void:
	var ids := get_area_ids()
	_set_focus(ids[posmod(ids.find(_focus_id) + direction, ids.size())])


func _set_focus(id: String) -> void:
	if id != _focus_id:
		_focus_id = id
		focus_changed.emit(id)


func _set_phase(phase: Phase) -> void:
	var was_allowed := can_save()
	_phase = phase
	_pressed_id = ""
	if was_allowed != can_save():
		save_allowed_changed.emit(can_save())


func _request(id: String) -> void:
	if _phase != Phase.SELECTING or id in _checked_ids:
		return
	_pending_id = id
	_set_phase(Phase.REQUESTED)
	if _phase == Phase.REQUESTED:
		request_lines.emit(_areas[id]["조각"])


static func _includes_all(checked: Array[String], ids: Array) -> bool:
	return ids.all(func(id: String) -> bool: return id in checked)


func _finish() -> void:
	_set_phase(Phase.CLOSED)
	for row: Dictionary in _site["반환표"]:
		var ids: Array = row["확인"]
		if ids.size() == _checked_ids.size() and _includes_all(_checked_ids, ids):
			finished.emit(_results[int(row["행"])].duplicate(true))
			return
	push_error("현장조사의 확인 집합에 대응하는 반환 행이 없습니다.")
