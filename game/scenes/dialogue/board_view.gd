extends Control

const T = preload("res://scenes/common/blossom_theme.gd")
const DEMO := ["임시_숟가락", "임시_감정가표", "임시_감정서"]
const Ports = preload("res://scenes/dialogue/board_ports.gd")
const Card = preload("res://scenes/dialogue/board_card.gd")
const Board = preload("res://dialogue/board.gd")

var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _board: Board
var _changed: Array = []
var _threads: Array = []
var _backs: Dictionary[String, bool] = {}
var _names: Dictionary[String, String] = {}
# [값을 주는 카드, 받는 카드]별 직접 참조 수. 미선택도 방향이 있다.
var _flows: Dictionary = {}
var _buttons: Dictionary[String, Button] = {}
var _source := ""

var _panels: Dictionary[String, Control] = {}
var _pins: Dictionary[Array, Vector2] = {}
var _side: Vector2
var _picked := Vector2.ZERO
var _touch := -1
var _link := ""
var _selected: Array = []
var _moving: Control
var _start: Vector2
var _origin: Vector2
var _dragged := false

@onready var _cards: Control = $Plane/Cards
@onready var _preview: Line2D = $Plane/Preview
@onready var _editor: Control = $Editor
@onready var _actions: VBoxContainer = $Editor/Scroll/Actions


func _ready() -> void:
	get_viewport().size_changed.connect(_resize_cards)
	$Flip.pressed.connect(_flip)
	$Find.pressed.connect(_find_card)
	for button: Button in [$Flip, $Find]:
		button.focus_entered.connect(_focus_card_action)
	_editor.add_theme_stylebox_override("panel", T.box(T.PANEL, T.LINE, 14, 12))
	$"../Title".add_theme_font_override("font", _kit.voice)
	$"../Title".add_theme_font_size_override("font_size", 30)
	$"../Background".add_theme_stylebox_override("panel", T.box(T.BACKGROUND))
	get_parent().add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for button: Button in [$Flip, $Find, $"../Close"]:
		button.add_theme_font_size_override("font_size", 14)
		for state: String in ["normal", "hover", "focus", "pressed"]:
			button.add_theme_stylebox_override(state, T.box(Color.TRANSPARENT))
		button.add_theme_color_override("font_pressed_color", T.ACCENT)
		button.add_theme_color_override("font_hover_color", T.ACCENT)
	_cards.draw.connect(_draw_threads)
	_actions.minimum_size_changed.connect(_fit_editor)


func _resize_cards() -> void:
	if is_visible_in_tree() and _board != null:
		_header()
		_render()


func _draw() -> void:
	for y: float in [5.0, size.y - 18]:
		draw_line(Vector2(40, y), Vector2(size.x - 40, y), T.LINE)


func _header() -> void:
	$"../Title".size = Vector2(184, 64)
	$"../Title".position.x = 56 if not _kit.right else size.x + 32 - 56 - 184
	$"../Title".horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT if _kit.right else HORIZONTAL_ALIGNMENT_LEFT
	)
	$Status.horizontal_alignment = $"../Title".horizontal_alignment
	var x: float = 48.0 if _kit.right else get_parent().size.x - 48 - (99 * 2 + 82)
	for button: Button in [$Flip, $Find, $"../Close"]:
		var width := 82 if button == $"../Close" else 99
		button.size = Vector2(width, 44)
		button.global_position = Vector2(x, 10)
		x += width


func _focus_card_action() -> void:
	# 부모의 Tab 순회는 숨은 버튼에도 초점을 요청한다.
	if _panels.is_empty():
		$"../Close".grab_focus()


func _find_card() -> void:
	cancel()
	_editor.position = Vector2(clampf($Find.position.x, 0, size.x - _editor.size.x), 0)
	_editor.show()
	_button(_actions, "시점 복귀", _center.bind("")).grab_focus()
	for id: String in _panels:
		_button(_actions, _names[id], _center.bind(id))
	_button(_actions, "취소", cancel)


func _center(id: String) -> void:
	cancel()
	if id.is_empty():
		_cards.position = Vector2.ZERO
		$Find.grab_focus()
	else:
		_cards.move_child(_panels[id], -1)
		_cards.position = $Plane.size / 2 - _panels[id].get_rect().get_center()
		_buttons[id].grab_focus()


func _fit_editor() -> void:
	_editor.size.y = minf(320, _actions.get_combined_minimum_size().y + 24)
	_editor.position.y = minf(_editor.position.y, size.y - _editor.size.y)


func display(board: Board) -> void:
	_header()
	if board != _board:
		if _board != null:
			_board.changed.disconnect(_update)
		_backs.clear()
		_pins.clear()
		_board = board
		_board.changed.connect(_update)
		_changed = []
	_source = ""
	_touch = -1
	_moving = null
	_dragged = false
	_cards.position = Vector2.ZERO
	_render()


func _update(edit: Dictionary) -> void:
	if edit.has("positions"):
		return
	if edit.has("restored"):
		_pins.clear()
	if edit.has("changed") or edit.has("restored"):
		_changed = edit.get("changed", [])
	if is_visible_in_tree():
		_render()


func _render() -> void:
	_moving = null
	var data := _board.view()
	_threads = data.threads
	for pair: Array in _pins.keys():
		if not _threads.has(pair) and not _threads.has([pair[1], pair[0]]):
			_pins.erase(pair)
	_clear(_cards)
	_buttons.clear()
	_panels.clear()
	_names.clear()
	_flows.clear()
	for id: String in data.cards:
		_names[id] = tr(data.cards[id].name)
	var saved: Dictionary = _board.snapshot().get("positions", {})
	for id: String in data.cards:
		var card: Dictionary = data.cards[id]
		var panel := Card.new()
		_cards.add_child(panel)
		_panels[id] = panel
		var back := _backs.has(id)
		panel.setup(id, _board._cards[id].get("그림", ""), back, card.cells.size())
		panel.position = (
			_mirror(Vector2(saved[id][0], saved[id][1]), panel)
			if saved.has(id)
			else Vector2(-512, 0)
		)
		_buttons[id] = _button(panel, "", _flip.bind(id))
		var recent := _changed.any(func(key: String) -> bool: return key.begins_with(id + "."))
		panel.face(_buttons[id], _names[id], card.observation, recent)
		if back:
			panel.manage(_button(panel, "···", _select_card.bind(id)))
		for key: String in card.cells:
			var address := id + "." + key
			var cell: Dictionary = card.cells[key]
			if cell.choice != null and cell.choice.has("참조"):
				var flow := [cell.choice["참조"].get_slice(".", 0), id]
				_flows[flow] = _flows.get(flow, 0) + 1
			if not back:
				continue
			var value: String = "미선택" if cell.value == null else cell.value
			var source := ""
			if cell.choice != null:
				source = "직접 지정"
				if cell.choice.has("참조"):
					source = _address_text(cell.choice["참조"]) + " 참조"
			_buttons[address] = _button(panel, key, _select_cell.bind(address, cell.options))
			panel.note(_buttons[address], value, source, address in _changed)
	$Flip.text = "모두 앞면  F" if _backs.size() == _panels.size() else "모두 뒷면  F"
	var empty := _panels.is_empty()
	for button: Button in [$Flip, $Find]:
		button.visible = not empty
		button.disabled = empty
	$Status.visible = not empty
	$Empty.visible = empty
	if not get_tree().process_frame.is_connected(_arrange):
		get_tree().process_frame.connect(_arrange, CONNECT_ONE_SHOT)
	cancel()


func _flip(id := "") -> void:
	if _moving != null or not _link.is_empty():
		return
	if id.is_empty():
		var show_back := _backs.size() < _panels.size()
		_backs.clear()
		if show_back:
			for key: String in _panels:
				_backs[key] = true
		_source = ""
		var focus := get_viewport().gui_get_focus_owner()
		if focus != null and _cards.is_ancestor_of(focus):
			_source = _panels.find_key(focus.get_parent())
		else:
			$Flip.grab_focus()
	else:
		if not _backs.erase(id):
			_backs[id] = true
		_source = id
	_render()


# 슬롯은 항상 왼쪽 배치의 판 좌표다. 읽고 쓸 때 같은 변환을 한 번씩 적용한다.
func _mirror(point: Vector2, panel: Control) -> Vector2:
	if _kit.right:
		point.x = $Plane.size.x - panel.size.x - point.x
	return point


func _demo_position(id: String, card: Vector2) -> Vector2:
	var column := DEMO.find(id)
	# 시제품 머리와 꼬리 여백을 제외한 영역에서 가용 거리의 비율을 판 좌표로 옮긴다.
	var window: Vector2 = get_parent().size
	var top := .1285 * window.y
	var height := window.y - top - .086 * window.y
	var space := Vector2(window.x, height) - card
	var margin := Vector2(.095 * window.x, minf(.064 * height, space.y * .5))
	var fraction := Vector2(column * .5, .84 if column == 1 else .16)
	return (Vector2(0, top) - position + margin + (space - margin * 2) * fraction).round()


func _arrange() -> void:
	if not is_visible_in_tree():
		return
	var saved: Dictionary = _board.snapshot().get("positions", {})
	var taken: Array[Rect2] = []
	for id: String in saved:
		var occupied := _panels[id].get_rect()
		occupied.size.y = maxf(184, occupied.size.y)
		taken.append(occupied)
	var index := 0
	for id: String in _panels:
		if saved.has(id):
			continue
		var rect := _panels[id].get_rect()
		rect.size.y = maxf(184, rect.size.y)
		var demo := id in DEMO
		while true:
			var slot := index % 3
			rect.position = Vector2([24, 360, 696][slot], 10 + floori(index / 3.0) * 452)
			if slot == 1:
				rect.position.y += 64
			if demo:
				rect.position = _demo_position(id, rect.size)
				demo = false
			else:
				index += 1
			rect.position = _mirror(rect.position, _panels[id])
			if not taken.any(func(other: Rect2) -> bool: return rect.grow(12).intersects(other)):
				break
		taken.append(rect)
		_panels[id].position = rect.position
		_board.place(id, _mirror(rect.position, _panels[id]))
	_cards.queue_redraw()
	var focus := get_viewport().gui_get_focus_owner()
	if focus is Button:
		_reveal(focus, true)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _panels.is_empty():
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch_input(event)
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and _moving == null:
		_dragged = false
		if (
			KEY_F in [event.keycode, event.physical_keycode]
			and not event.echo
			and not _editor.visible
		):
			_flip()
		_key_move(event)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			var id := _card_at(event.position)
			if _editor.visible or _moving != null or not _link.is_empty():
				cancel()
			elif not id.is_empty():
				_select_card(id)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin(event.position)
		elif not _link.is_empty():
			get_viewport().set_input_as_handled()
			_drop(event.position)
		elif _moving != null:
			if _dragged and _moving != _cards:
				_board.place(_panels.find_key(_moving), _mirror(_moving.position, _moving))
			_moving = null
			set_deferred("_dragged", false)
	elif event is InputEventMouseMotion and not _link.is_empty():
		var spot := _port_at(event.position, true)
		var point: Vector2 = spot.get("point", event.position)
		_light(spot)
		_preview.set_point_position(1, point - _preview.global_position)
		_dragged = _dragged or _distance(event.position) >= 5
	elif event is InputEventMouseMotion and _moving != null:
		var delta: Vector2 = event.position - _start
		if _dragged or _distance(event.position) >= 5:
			_dragged = true
			_moving.position = _origin + delta
			if _moving == _cards:
				_limit_pan()
			else:
				_limit_card(_moving)
			_cards.queue_redraw()
	elif event is InputEventMouseMotion and not _editor.visible:
		_light(_port_at(event.position))


func _light(spot: Dictionary) -> void:
	for id: String in _panels:
		var card: Card = _panels[id]
		var side := _side if _link == id else Vector2.ZERO
		card.hot = spot.side if spot.get("id") == id else side


# 첫 손가락만 마우스와 같은 GUI 경로를 거치게 한다.
func _touch_input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch and event.pressed and _touch < 0:
		_touch = event.index
	if event.index != _touch:
		return
	var mouse: InputEventMouse
	if event is InputEventScreenTouch:
		mouse = InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = event.pressed
		if event.canceled:
			cancel()
			mouse.canceled = true
	else:
		mouse = InputEventMouseMotion.new()
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT
	mouse.position = event.position
	mouse.global_position = event.position
	get_viewport().push_input(mouse, true)
	if event is InputEventScreenTouch and not event.pressed:
		_touch = -1


func _distance(point: Vector2) -> float:
	return ((point - _start) * get_viewport().get_screen_transform().get_scale()).length()


func _port_at(point: Vector2, drop := false) -> Dictionary:
	var plane: Rect2 = $Plane.get_global_rect()
	if not get_parent().get_global_rect().has_point(point):
		return {}
	var face := _card_at(point)
	var nearest := {}
	var best := INF
	for id: String in _panels:
		if not face.is_empty() and id != face:
			continue
		var rect := _panels[id].get_global_rect()
		for side: Vector2 in Ports.SIDES:
			var pin := Ports.pin(rect, side)
			var delta := (point - pin) * get_viewport().get_screen_transform().get_scale()
			if (
				pin != pin.clamp(plane.position, plane.end)
				or not Ports.hit(delta, side, _touch >= 0, drop)
			):
				continue
			if delta.length() < best and _card_at(pin - side) == id:
				best = delta.length()
				nearest = {"id": id, "side": side, "point": pin}
	return nearest


func _drop(point: Vector2) -> void:
	var spot := _port_at(point, true)
	var target: String = spot.get("id", _card_at(point))
	var source := _link
	var distance := _distance(_preview.points[0] + _preview.global_position)
	_link = ""
	_light({})
	_preview.clear_points()
	if not _dragged and _distance(point) < 5:
		if distance > 10:
			for child: Node in _panels[source].get_children():
				if (
					child is Button
					and child != _buttons[source]
					and child.get_global_rect().has_point(_start)
				):
					child.pressed.emit()
					return
		if _card_at(point).is_empty() and _select_thread(point - _cards.global_position):
			return
		_source = source
		_picked = _side
		_open_editor(source)
		_targets(source, true)
	elif not target.is_empty() and target != source:
		var pair := [source, target]
		pair.sort()
		if not _threads.has(pair):
			_pins[[source, target]] = _side
			if not spot.is_empty():
				_pins[[target, source]] = spot.side
			_connect_cards(source, target, true)
	_dragged = false


func _limit_card(panel: Control) -> void:
	var low := -_cards.position - panel.size + Vector2(32, 32)
	var high: Vector2 = $Plane.size - _cards.position - Vector2(32, 32)
	panel.position = panel.position.clamp(low, high)


func _key_move(event: InputEventKey) -> void:
	var keys := {
		KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN
	}
	if not keys.has(event.keycode) or not _link.is_empty():
		return
	var delta: Vector2 = keys[event.keycode] * 16
	if event.shift_pressed:
		if _editor.visible:
			cancel()
		_cards.position += delta
		_limit_pan()
		return
	var focus := get_viewport().gui_get_focus_owner()
	if not _buttons.values().has(focus):
		if not _panels.has(_source) or not _selected.is_empty():
			return
		focus = _buttons[_source]
	var address: String = _buttons.find_key(focus)
	if not _panels.has(address):
		return
	_reveal(focus)
	var id := address.get_slice(".", 0)
	var panel := _panels[id]
	panel.position += delta
	_limit_card(panel)
	_board.place(id, _mirror(panel.position, panel))
	if _editor.visible:
		_open_editor(id)
	_cards.queue_redraw()


func _reveal(button: Button, arranged := false) -> void:
	if _moving != null or not _cards.is_ancestor_of(button):
		return
	if not arranged and get_tree().process_frame.is_connected(_arrange):
		# 아직 줄바꿈과 기본 배치가 끝나지 않았다.
		return
	var plane: Rect2 = $Plane.get_global_rect()
	var rect := button.get_global_rect()
	_cards.position += rect.position.clamp(plane.position, plane.end - rect.size) - rect.position


func _limit_pan() -> void:
	var bounds := Rect2(Vector2.ZERO, $Plane.size)
	for panel: Control in _panels.values():
		bounds = bounds.merge(panel.get_rect())
	var margin := Vector2(160, 120)
	_cards.position = _cards.position.clamp(
		$Plane.size - bounds.end - margin, margin - bounds.position
	)


func _begin(point: Vector2) -> void:
	_dragged = false
	if point.y < global_position.y - 10:
		return
	if _editor.visible:
		if not _editor.get_global_rect().has_point(point):
			cancel()
			get_viewport().set_input_as_handled()
		return
	_start = point
	var spot := _port_at(point)
	if not spot.is_empty():
		get_viewport().set_input_as_handled()
		_link = spot.id
		_side = spot.side
		_light(spot)
		_preview.default_color = Card.BRASS
		_preview.add_point(spot.point - _preview.global_position)
		_preview.add_point(point - _preview.global_position)
		return
	if not $Plane.get_global_rect().has_point(point):
		return
	var id := _card_at(point)
	if id.is_empty():
		if _select_thread(point - _cards.global_position):
			return
		_moving = _cards
	else:
		_moving = _panels[id]
	_origin = _moving.position


func _card_at(point: Vector2) -> String:
	if $Plane.get_global_rect().has_point(point):
		for i in range(_cards.get_child_count() - 1, -1, -1):
			var panel: Control = _cards.get_child(i)
			if panel.get_global_rect().has_point(point):
				return _panels.find_key(panel)
	return ""


func _select_thread(point: Vector2) -> bool:
	var distance := (
		(18.0 if _touch >= 0 else 12.0) / get_viewport().get_screen_transform().get_scale().x
	)
	for pair: Array in _threads:
		var path := _path(pair)
		for i in range(1, path.size()):
			var closest := Geometry2D.get_closest_point_to_segment(point, path[i - 1], path[i])
			if point.distance_to(closest) < distance:
				distance = point.distance_to(closest)
				_selected = pair
	if _selected.is_empty():
		return false
	var a: String = _selected[0]
	var b: String = _selected[1]
	_source = a
	var near: Vector2 = _cards.position + point + $Plane.position
	near.x -= _editor.size.x / 2
	near.y += -146 if near.y >= 146 else 16
	_editor.position = near.clamp(Vector2.ZERO, size - Vector2(_editor.size.x, 144))
	_editor.show()
	_shade([a, b])
	_label(_actions, _relation(_selected))
	_button(_actions, _cut_text("끊기", a, b), _connect_cards.bind(a, b, false)).grab_focus()
	_button(_actions, "취소", cancel)
	_cards.queue_redraw()
	return true


func _path(pair: Array) -> PackedVector2Array:
	var a := _endpoint(pair[0], pair[1])
	var b := _endpoint(pair[1], pair[0])
	return Ports.route(a, b, _panels.values())


func _draw_threads() -> void:
	for card: Card in _panels.values():
		card.linked.clear()
		card.queue_redraw()
	for pair: Array in _threads:
		var path := _path(pair)
		for index in 2:
			var card: Card = _panels[pair[index]]
			card.linked.append(Ports.facing(card.get_rect(), path[0 if index == 0 else -1]))
		_cards.draw_polyline(path, T.ACCENT if pair == _selected else T.MUTED, 2, true)
		if _flows.has(pair):
			_arrow(path[-1], path[-2].direction_to(path[-1]))
		if _flows.has([pair[1], pair[0]]):
			_arrow(path[0], path[1].direction_to(path[0]))


func _arrow(tip: Vector2, direction: Vector2) -> void:
	var base := tip - direction * 12
	var side := direction.orthogonal() * 6
	var points := PackedVector2Array([base + side, tip, base - side])
	_cards.draw_polyline(points, get_theme_color("font_color", "Label"), 2.0)


func _endpoint(id: String, other: String) -> Vector2:
	var rect := _panels[id].get_rect()
	var side := Ports.facing(rect, _panels[other].get_rect().get_center())
	return Ports.pin(rect, _pins.get([id, other], side))


func _relation(pair: Array) -> String:
	var forward := _flows.has(pair)
	var backward := _flows.has([pair[1], pair[0]])
	var mark := "→" if forward else "—"
	if backward:
		mark = "↔" if forward else "←"
	return "%s %s %s" % [_names[pair[0]], mark, _names[pair[1]]]


func _shade(active: Array) -> void:
	for id: String in _panels:
		_panels[id].modulate = (
			Color.WHITE if active.is_empty() or id in active else Color(.68, .68, .68)
		)


func cancel() -> void:
	_picked = Vector2.ZERO
	_dragged = _moving != null
	if _moving != null:
		_moving.position = _origin
		_moving = null
	_link = ""
	_light({})
	_preview.clear_points()
	_selected = []
	_cards.queue_redraw()
	_clear(_actions)
	_editor.hide()
	_shade([])
	if not _buttons.is_empty():
		$Status.text = "눌러 뒤집기     끌어 이동     점에서 끌어 실 잇기     실 눌러 끊기     방향키 이동 · Shift 판 이동"
		for pair: Array in _threads:
			$Status.text += "      실   " + _relation(pair)
	if _buttons.has(_source):
		_buttons[_source].grab_focus()
	_source = ""


func _open_editor(id: String) -> void:
	_shade([id])
	var rect := _panels[id].get_global_rect()
	var point := rect.position - global_position
	var x := point.x + rect.size.x + 8
	if x + _editor.size.x > size.x:
		x = point.x - _editor.size.x - 8
	_editor.position = Vector2(x, point.y).clamp(Vector2.ZERO, size - _editor.size)
	_editor.show()


func _select_card(id: String) -> void:
	_open_editor(id)
	_source = id
	_clear(_actions)
	_label(_actions, _names[id])
	_button(_actions, "잇기", _targets.bind(id, true)).grab_focus()
	_button(_actions, "끊기", _targets.bind(id, false))
	_button(_actions, "취소", cancel)


func _cut_text(text: String, a: String, b: String) -> String:
	var count: int = _flows.get([a, b], 0) + _flows.get([b, a], 0)
	return text + ("\n직접 참조 %d개가 풀립니다" % count if count > 0 else "")


func _targets(id: String, link: bool) -> void:
	_clear(_actions)
	_label(_actions, _names[id] + (" · 이을 카드" if link else " · 끊을 카드"))
	for other: String in _board.acquired():
		var pair := [id, other]
		pair.sort()
		if other != id and _threads.has(pair) != link:
			var text := _names[other] if link else _cut_text(_names[other], id, other)
			_button(_actions, text, _connect_cards.bind(id, other, link))
	if _actions.get_child_count() == 1:
		_label(_actions, "해당하는 카드가 없습니다.")
	_button(_actions, "취소", cancel)
	_actions.find_children("*", "Button", false, false)[0].grab_focus()


func _connect_cards(id: String, other: String, link: bool) -> void:
	if link and _picked != Vector2.ZERO:
		_pins[[id, other]] = _picked
	var result := _board.set_thread(id, other, link)
	if result.has("error"):
		_label(_actions, result.error)


func _select_cell(address: String, options: Array) -> void:
	_open_editor(address.get_slice(".", 0))
	_source = address
	_clear(_actions)
	var status := _label(_actions, _address_text(address))
	var cards: Dictionary = _board.view().cards
	var cell: Dictionary = cards[address.get_slice(".", 0)].cells[address.get_slice(".", 1)]
	for option: Variant in options + [null]:
		var action := _button(_actions, _option(option), _choose.bind(address, option, status))
		if option == cell.choice:
			action.text += "     현재"
			action.grab_focus()
		if option != null and option.has("참조"):
			var ref: String = option["참조"]
			var card: Dictionary = cards[ref.get_slice(".", 0)]
			var value: Variant = card.cells[ref.get_slice(".", 1)].value
			var caption := _label(action, "지금은 " + ("미선택" if value == null else value))
			caption.add_theme_font_size_override("font_size", 12)
			caption.add_theme_color_override("font_color", T.MUTED)
			caption.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			action.accessibility_description = caption.text
	_button(_actions, "취소", cancel)


func _choose(address: String, option: Variant, status: Label) -> void:
	var result := _board.choose(address, option)
	if result.has("error"):
		var path: Array = result.get("path", [])
		status.text = result.error + "\n" + " → ".join(path.map(_address_text))
		$Editor/Scroll.scroll_vertical = 0
	elif not _source.is_empty():
		# 같은 선택은 변경 신호가 없다.
		cancel()


func _address_text(address: String) -> String:
	return _names[address.get_slice(".", 0)] + "." + address.get_slice(".", 1)


func _option(option: Variant) -> String:
	if option == null:
		return "미선택"
	if option.has("참조"):
		return "참조 " + _address_text(option["참조"])
	return "고정 " + option["고정"]


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	label.add_theme_font_override("font", _kit.voice)
	label.add_theme_font_size_override("font_size", 17)
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	if parent == _actions:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 40
		button.add_theme_font_override("font", _kit.voice)
		for state: String in ["normal", "hover", "focus", "pressed"]:
			button.add_theme_stylebox_override(state, T.box(Color.TRANSPARENT))
		button.add_theme_color_override("font_hover_color", T.ACCENT)
		button.add_theme_color_override("font_pressed_color", T.ACCENT)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.text = text
	button.focus_entered.connect(_reveal.bind(button))
	button.pressed.connect(
		func() -> void:
			if not _dragged:
				action.call()
	)
	parent.add_child(button)
	return button
