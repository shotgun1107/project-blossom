extends ColorRect

const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")
const SAVE_ERROR := "소품 팝업을 닫기 전에는 저장할 수 없습니다."

var point: WaitPoint
var _held: Dictionary[Vector3i, bool] = {}

@onready var _image: TextureRect = $Image
@onready var _close: Button = $Close
@onready var _save_error: Label = $SaveError


func open_prop(id: String, assets: Dictionary) -> String:
	var asset: Dictionary = assets.get(id, {})
	var path: String = asset.get("경로", "")
	var texture: Texture2D
	if asset.get("종류") == "소품" and ResourceLoader.exists(path, "Texture2D"):
		texture = ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture == null or texture.get_width() <= 0 or texture.get_height() <= 0:
		return "소품 이미지를 불러올 수 없습니다: %s (%s)" % [id, path]
	point = WaitPoint.new(1)
	_image.texture = texture
	return ""


func wait_for_close() -> bool:
	var active := point
	var close := _finish.bind(active)
	_close.pressed.connect(close)
	_save_error.hide()
	show()
	_close.grab_focus()
	await active.completed
	_close.pressed.disconnect(close)
	hide()
	_image.texture = null
	point = null
	return not active.invalidated


func _input(event: InputEvent) -> void:
	# 마우스는 전체 화면 막과 닫기 버튼에서 GUI로 소비한다.
	if event is InputEventMouse:
		return
	var press := _press_id(event)
	var active := point
	if active == null:
		if not _held.has(press):
			return
		# 팝업에서 소비한 누름의 반복·해제만 버린다. 새 누름은 즉시 보낸다.
		if not event.is_echo():
			_held.erase(press)
			if event.is_pressed():
				return
	else:
		if press != Vector3i.ZERO and not event.is_echo():
			if event.is_pressed():
				_held[press] = true
			else:
				_held.erase(press)
	get_viewport().set_input_as_handled()
	if active == null:
		return
	if event.is_action_pressed(&"quick_save", false, true):
		_save_error.text = SAVE_ERROR
		_save_error.show()
	elif _close.has_focus() and event.is_action_pressed(&"ui_accept", false, true):
		_finish(active)


func _finish(active: WaitPoint) -> void:
	if active != null and point == active and not active.invalidated:
		active.complete()


func _press_id(event: InputEvent) -> Vector3i:
	if event is InputEventKey:
		var key: int = (
			event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		)
		return Vector3i(1, event.device, key)
	if event is InputEventJoypadButton:
		return Vector3i(2, event.device, event.button_index)
	return Vector3i.ZERO
