extends HBoxContainer

const Board = preload("res://dialogue/board.gd")

var _board: Board
var _changed: Array = []
var _threads: Array = []
var _buttons: Dictionary[String, Button] = {}
var _source := ""

@onready var _lines: MarginContainer = $Scroll/Lines
@onready var _cards: VBoxContainer = $Scroll/Lines/Cards
@onready var _actions: VBoxContainer = $Editor/Actions


func _ready() -> void:
	_lines.draw.connect(_draw_threads)
	_cards.sort_children.connect(_lines.queue_redraw)


func display(board: Board) -> void:
	if board != _board:
		if _board != null:
			_board.changed.disconnect(_update)
		_board = board
		_board.changed.connect(_update)
		_changed = []
	_source = ""
	_render()


func _update(edit: Dictionary) -> void:
	if edit.has("changed") or edit.has("restored"):
		_changed = edit.get("changed", [])
	if is_visible_in_tree():
		_render()


func _render() -> void:
	var data := _board.view()
	_threads = data.threads
	_clear(_cards)
	_buttons.clear()
	_lines.add_theme_constant_override("margin_left", 16 + 8 * mini(20, _threads.size()))
	for id: String in data.cards:
		var card: Dictionary = data.cards[id]
		var panel := PanelContainer.new()
		_cards.add_child(panel)
		var column := VBoxContainer.new()
		panel.add_child(column)
		_buttons[id] = _button(column, id, _select_card.bind(id))
		_label(column, card.observation)
		for key: String in card.cells:
			var address := id + "." + key
			var cell: Dictionary = card.cells[key]
			var value: String = "미선택" if cell.value == null else cell.value
			var text := "%s   %s   →   %s" % [key, _option(cell.choice), value]
			if address in _changed:
				text += " 〈변경됨〉"
			_buttons[address] = _button(column, text, _select_cell.bind(address, cell.options))
	_lines.queue_redraw()
	cancel()


func _draw_threads() -> void:
	var x := 8.0
	for pair: Array in _threads:
		var a := _endpoint(pair[0]) + Vector2.DOWN * 5
		var b := _endpoint(pair[1]) + Vector2.UP * 5
		var points := PackedVector2Array([a, Vector2(x, a.y), Vector2(x, b.y), b])
		_lines.draw_polyline(points, get_theme_color("font_color", "Label"), 2.0)
		x += minf(8.0, 160.0 / _threads.size())


func _endpoint(id: String) -> Vector2:
	var rect := _buttons[id].get_global_rect()
	return Vector2(_cards.position.x, rect.get_center().y - _lines.global_position.y)


func cancel() -> void:
	_clear(_actions)
	if _buttons.is_empty():
		_label(_actions, "획득한 카드가 없습니다.")
	else:
		_label(_actions, "카드를 선택해 실을 편집하거나 해석 칸을 선택하세요.")
		for pair: Array in _threads:
			_label(_actions, "실   %s — %s" % pair)
	if _buttons.has(_source):
		_buttons[_source].grab_focus()
	_source = ""


func _select_card(id: String) -> void:
	_source = id
	_clear(_actions)
	_label(_actions, id)
	_button(_actions, "잇기", _targets.bind(id, true)).grab_focus()
	_button(_actions, "끊기", _targets.bind(id, false))
	_button(_actions, "취소", cancel)


func _targets(id: String, link: bool) -> void:
	_clear(_actions)
	_label(_actions, id + (" · 이을 카드" if link else " · 끊을 카드"))
	for other: String in _board.acquired():
		var pair := [id, other]
		pair.sort()
		if other != id and _threads.has(pair) != link:
			_button(_actions, other, _connect_cards.bind(id, other, link))
	if _actions.get_child_count() == 1:
		_label(_actions, "해당하는 카드가 없습니다.")
	_button(_actions, "취소", cancel)
	_actions.find_children("*", "Button", false, false)[0].grab_focus()


func _connect_cards(id: String, other: String, link: bool) -> void:
	var result := _board.set_thread(id, other, link)
	if result.has("error"):
		_label(_actions, result.error)


func _select_cell(address: String, options: Array) -> void:
	_source = address
	_clear(_actions)
	var status := _label(_actions, address)
	for option: Variant in options + [null]:
		_button(_actions, _option(option), _choose.bind(address, option, status))
	_button(_actions, "취소", cancel)
	_actions.get_child(1).grab_focus()


func _choose(address: String, option: Variant, status: Label) -> void:
	var result := _board.choose(address, option)
	if result.has("error"):
		status.text = result.error + "\n" + " → ".join(result.get("path", []))
		$Editor.scroll_vertical = 0
	elif not _source.is_empty():
		# 같은 선택은 변경 신호가 없다.
		cancel()


func _option(option: Variant) -> String:
	if option == null:
		return "미선택"
	if option.has("참조"):
		return "참조 " + option["참조"]
	return "고정 " + option["고정"]


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = text
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button
