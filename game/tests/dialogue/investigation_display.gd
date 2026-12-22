extends SceneTree

const T = preload("res://scenes/common/blossom_theme.gd")
const Investigation = preload("res://scenes/dialogue/modules/investigation/investigation.gd")
const ModuleScene = preload("res://scenes/dialogue/modules/investigation/investigation.tscn")
const Display = preload("res://scenes/dialogue/modules/investigation/investigation_display.gd")
const DisplayScene = preload(
	"res://scenes/dialogue/modules/investigation/investigation_display.tscn"
)
const DisplayStub = preload("res://tests/dialogue/fixtures/investigation/display_stub.tscn")
const PROGRAM := "res://tests/dialogue/fixtures/investigation/program.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(T.ACCENT != T.TEXT, "포커스와 기본 윤곽의 색은 달라야 한다")
	await _check_layout()
	for tall: bool in [false, true]:
		await _check_canvas_move(false, tall)
		await _check_canvas_move(true, tall)
	_check_scaled_edges()
	var default_route := _play_route(false)
	var stub_route := _play_route(true)
	_check(
		default_route == stub_route and not default_route.is_empty(),
		"동일한 입력에서 표시 대역도 같은 조각, 확인 집합과 반환을 낸다"
	)
	if _failures == 0:
		print("현장조사 기본 표시·두 화면 비율·표시 교체 검사 통과")
	quit(0 if _failures == 0 else 1)


func _check_layout() -> void:
	var host := _host(Vector2(24, 18))
	var scene := _module()
	host.add_child(scene)
	scene.start({"현장": 7})
	var display := scene.get_node_or_null("InvestigationDisplay") as Display
	_check(display != null, "트리에 붙인 뒤 시작해도 기본 표시가 붙는다")
	if display == null:
		host.free()
		return

	var requests: Array[String] = []
	scene.request_lines.connect(requests.append)
	# 640×360 화면: 정사각 배경을 가운데 두면 좌우에 140px씩 남는다.
	_check_geometry(display, Rect2(164, 18, 360, 360))
	_click(scene, Vector2(163, 180))
	_click(scene, Vector2(236, 18))
	_check(requests == ["선택조각"], "넓은 화면에서 여백은 무시하고 맞닿은 윤곽은 B를 연다")
	scene.pause_for_lines()
	scene.resume_after_lines()
	_check(
		(
			display.get_node("Progress").text.ends_with("확인 1 / 2")
			and "✓ B" in display._captions["B"].text
			and "확인함" in display._captions["B"].text
			and "미확인" in display._captions["A"].text
		),
		"확인한 대상과 남은 대상, 진행 수를 글과 기호로 읽을 수 있다"
	)
	_key(scene, KEY_LEFT, true)
	_check("살피기" in display._captions["A"].text, "키보드 초점에도 조사 동작을 표시한다")

	# 같은 씬이 320×560으로 줄어들면 위아래에 120px씩 남는다.
	host.size = Vector2(320, 560)
	await process_frame
	_check_geometry(display, Rect2(24, 138, 320, 320))
	# 크기는 그대로 두고 배치만 바꿔도 뷰포트 좌표가 따라간다.
	host.position += Vector2(40, 10)
	await process_frame
	_check_geometry(display, Rect2(64, 148, 320, 320))
	_click(scene, Vector2(90, 147))
	_click(scene, Vector2(90, 468))
	_click(scene, Vector2(64, 148))
	_check(requests == ["선택조각", "필수조각"], "세로 화면에서 여백은 무시하고 윤곽 내부는 A를 연다")
	host.free()


func _check_canvas_move(use_layer: bool, tall: bool) -> void:
	var host := _host(Vector2.ZERO)
	var layer: CanvasLayer
	if use_layer:
		layer = CanvasLayer.new()
		root.add_child(layer)
		host.reparent(layer, false)
	if tall:
		host.size = Vector2(320, 560)
	var scene := _module()
	host.add_child(scene)
	scene.start({"현장": 7})
	var display := scene.get_node("InvestigationDisplay") as Display
	var requests: Array[String] = []
	scene.request_lines.connect(requests.append)
	var bounds := Rect2(0, 120, 320, 320) if tall else Rect2(140, 0, 360, 360)
	await process_frame
	await process_frame
	_check_geometry(display, bounds)
	var held_point := bounds.end - Vector2(8, 50)
	_mouse_button(scene, held_point, true)
	var original := root.canvas_transform
	var shift := Vector2(125, 28)
	if layer != null:
		layer.offset = shift
	else:
		root.canvas_transform = Transform2D(0.0, shift) * original
	await process_frame

	# Control을 그대로 두고 캔버스만 옮긴 뒤, 옛 배경 안의 새 여백과 그 반대를 누른다.
	bounds.position += shift
	_check_geometry(display, bounds)
	var context := "%s · %s" % ["CanvasLayer" if use_layer else "Viewport", host.size]
	_mouse_button(scene, held_point, false)
	_check(requests.is_empty(), context + " 캔버스 이동 전 누름은 이동 뒤 해제와 짝짓지 않는다")
	_click(scene, bounds.position + Vector2(-1, 20))
	_check(requests.is_empty(), context + " 옮겨진 배경 바깥은 조각을 열지 않는다")
	requests.clear()
	_click(scene, bounds.end - Vector2(8, 20))
	_check(requests == ["선택조각"], context + " 옮겨진 B 안은 B 조각을 한 번 연다")
	host.free()
	if layer != null:
		layer.free()
	else:
		root.canvas_transform = original


func _check_scaled_edges() -> void:
	var layer := CanvasLayer.new()
	layer.offset = Vector2(7, 48)
	layer.scale = Vector2(1.25, 1.25)
	root.add_child(layer)
	var host := _host(Vector2.ZERO)
	host.reparent(layer, false)
	host.size = Vector2(256, 256)
	# 그려진 배경은 (7, 48)부터 320×320이고 A와 B의 경계는 x=71이다.
	var cases := {
		Vector2(70, 168): ["필수조각"],
		Vector2(71, 168): ["선택조각"],
		Vector2(72, 168): ["선택조각"],
		Vector2(326, 168): ["선택조각"],
		Vector2(327, 168): [],
		Vector2(328, 168): [],
		Vector2(7, 48): ["필수조각"],
		Vector2(6, 48): [],
		Vector2(7, 47): [],
		Vector2(167, 367): ["선택조각"],
		Vector2(167, 368): [],
		Vector2(167, 369): [],
	}
	for point: Vector2 in cases:
		var scene := _module()
		var requests: Array[String] = []
		scene.request_lines.connect(requests.append)
		host.add_child(scene)
		scene.start({"현장": 7})
		_click(scene, point)
		_check(
			requests == cases[point],
			"확대·이동 뒤 클릭 %s: 기대 %s, 실제 %s" % [point, cases[point], requests]
		)
		scene.free()
	layer.free()


func _check_backdrop(display: Control) -> void:
	var backdrop := display as ColorRect
	_check(
		(
			backdrop != null
			and backdrop.color.a == 1.0
			and backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and _viewport_rect(backdrop).is_equal_approx(_viewport_rect(display.get_parent()))
		),
		"조사 배경 바깥의 여백도 본편 무대를 가리고 입력은 받지 않는다"
	)


func _check_geometry(display: Display, bounds: Rect2) -> void:
	_check_backdrop(display)
	var transform := display.get_global_transform_with_canvas()
	var area_a := display.get_node("A") as Panel
	var area_b := display.get_node("B") as Panel
	_check(
		(
			area_a.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and area_b.mouse_filter == Control.MOUSE_FILTER_IGNORE
		),
		"영역 윤곽도 마우스 입력을 소비하지 않는다"
	)
	_check(
		(
			(transform * display._drawn_background).is_equal_approx(bounds)
			and _viewport_rect(area_a).is_equal_approx(
				Rect2(bounds.position, Vector2(bounds.size.x * 0.2, bounds.size.y))
			)
			and _viewport_rect(area_b).is_equal_approx(
				Rect2(
					bounds.position + Vector2(bounds.size.x * 0.2, 0),
					Vector2(bounds.size.x * 0.8, bounds.size.y)
				)
			)
		),
		"그리는 배경과 두 윤곽이 뷰포트 사각형 %s에 맞는다" % bounds
	)


func _viewport_rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _play_route(use_stub: bool) -> Dictionary:
	var host := _host(Vector2.ZERO)
	var scene := _module()
	if use_stub:
		scene.display_scene = DisplayStub
	# 트리에 붙기 전에 상태를 준비한 씬도 붙는 순간 현재 상태를 읽는다.
	scene.start({"현장": 7})
	host.add_child(scene)
	var requests: Array[String] = []
	var checks: Array[String] = []
	var results: Array[Dictionary] = []
	scene.request_lines.connect(requests.append)
	scene.area_checked.connect(checks.append)
	scene.finished.connect(results.append)
	var display := (
		scene.get_node_or_null("DisplayStub" if use_stub else "InvestigationDisplay") as Control
	)
	_check(
		display != null and display.mouse_filter == Control.MOUSE_FILTER_IGNORE, "표시는 입력을 받지 않는다"
	)
	if display == null:
		host.free()
		return {}
	if not use_stub:
		_check(
			(
				_style(display, "A").border_color == T.ACCENT
				and _style(display, "B").border_color == T.TEXT
				and _style(display, "A").bg_color.a == 0
				and _style(display, "B").bg_color.a == 0
			),
			"초기에 첫 포커스만 강조하고 두 영역 모두 미확인으로 그린다"
		)

	_click(scene, Vector2(400, 180))
	var normal_a: StyleBoxFlat
	if not use_stub:
		normal_a = _style(display, "A")
		_check(
			(
				normal_a.border_color == T.TEXT
				and _style(display, "B").border_color == T.ACCENT
				and _style(display, "B").bg_color.a == 0
			),
			"포커스 신호만으로 확인하지 않고 강조 위치만 옮긴다"
		)
	scene.pause_for_lines()
	scene.resume_after_lines()
	if not use_stub:
		_check(
			_style(display, "A") == normal_a and _style(display, "B").bg_color.a > 0,
			"확인 신호가 도착한 B만 갱신한다"
		)
		display.free()
		display = DisplayScene.instantiate()
		scene.add_child(display)
		_check(
			_style(display, "B").border_color == T.ACCENT and _style(display, "B").bg_color.a > 0,
			"나중에 붙인 표시도 현재 포커스와 이미 확인된 영역을 읽는다"
		)

	_key(scene, KEY_LEFT, true)
	if not use_stub:
		_check(
			(
				_style(display, "A").border_color == T.ACCENT
				and _style(display, "B").border_color == T.TEXT
				and _style(display, "B").bg_color.a > 0
			),
			"포커스가 떠나도 확인 표시는 남는다"
		)
	_key(scene, KEY_ENTER, false)
	scene.pause_for_lines()
	scene.resume_after_lines()
	var checked := scene.get_checked_ids()
	_check(
		(
			requests == ["선택조각", "필수조각"]
			and checks == ["B", "A"]
			and checked == checks
			and results == [{"둘다": true, "점수": 5.0}]
		),
		"선택·필수 영역을 순서대로 확인하고 선언된 행을 한 번 반환한다"
	)
	host.free()
	return {"requests": requests, "checked": checked, "results": results}


func _host(at: Vector2) -> Control:
	var host := Control.new()
	host.position = at
	host.size = Vector2(640, 360)
	root.add_child(host)
	return host


func _module() -> Investigation:
	var scene: Investigation = ModuleScene.instantiate()
	scene.program_path = PROGRAM
	return scene


func _style(display: Control, id: String) -> StyleBoxFlat:
	var marker := display.get_node(id) as Panel
	return marker.get_theme_stylebox("panel") as StyleBoxFlat


func _click(scene: Investigation, point: Vector2) -> void:
	_mouse_button(scene, point, true)
	_mouse_button(scene, point, false)


func _mouse_button(scene: Investigation, point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	scene.handle_play_input(event)


func _key(scene: Investigation, code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	scene.handle_play_input(event)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
