extends "res://scenes/dialogue/part.gd"

var _background := ""
var _music := ""
var _actors: Dictionary = {}
var _order: Array[String] = []

@onready var _backdrop: ColorRect = $Backdrop
@onready var _initial_color := _backdrop.color
@onready var _stage_label: Label = $StageLabel
@onready var _music_player: AudioStreamPlayer = $Music


func run_stage(change: Dictionary) -> void:
	var value: Variant = change["값"]
	match change["op"]:
		"배경":
			_set_background(value)
		"음악":
			_set_music(value)
		"효과음":
			var player := AudioStreamPlayer.new()
			player.bus = &"SFX"
			$Sound.add_child(player)
			player.finished.connect(player.queue_free)
			_play_tone(player, value, false)
		"등장":
			_show_actor(value["인물"], value["표정"], change["name_key"])
		"퇴장":
			if _actors.has(value):
				var actor: Label = _actors[value]["label"]
				actor.hide()
				actor.queue_free()
				_actors.erase(value)
				_order.erase(value)
				_place_actors()
	_update_stage_label()


func snapshot() -> Dictionary:
	var expressions: Dictionary = {}
	for id in _order:
		expressions[id] = _actors[id]["expression"]
	return {
		"background": _background,
		"music": _music,
		"expressions": expressions,
		"order": _order.duplicate(),
	}


func restore(stage: Dictionary, characters: Dictionary) -> void:
	for id in _order:
		var actor: Label = _actors[id]["label"]
		remove_child(actor)
		actor.queue_free()
	_actors.clear()
	_order.clear()
	for player: AudioStreamPlayer in $Sound.get_children():
		player.stop()
		$Sound.remove_child(player)
		player.queue_free()
	_set_background(stage.get("background", ""))
	var music: String = stage.get("music", "")
	if music != _music:
		_set_music(music)
	for id: String in stage.get("order", []):
		_show_actor(id, stage["expressions"][id], characters[id]["이름"])
	_update_stage_label()


func _set_background(id: String) -> void:
	_background = id
	_backdrop.color = (
		_initial_color
		if id.is_empty()
		else Color.from_hsv(posmod(hash(id), 360) / 360.0, 0.42, 0.30)
	)


func _set_music(id: String) -> void:
	_music = id
	if id.is_empty():
		_music_player.stop()
		_music_player.stream = null
	else:
		_play_tone(_music_player, id, true)


func _update_stage_label() -> void:
	_stage_label.text = "배경 · %s    음악 · %s" % [_background, _music]


func _show_actor(id: String, expression: String, name_key: String) -> void:
	if not _actors.has(id):
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var rectangle := StyleBoxFlat.new()
		rectangle.bg_color = Color.from_hsv(posmod(hash(id), 360) / 360.0, 0.28, 0.45)
		label.add_theme_stylebox_override("normal", rectangle)
		add_child(label)
		label.set_anchor_and_offset(SIDE_TOP, 0.3, 0.0, true)
		label.set_anchor_and_offset(SIDE_BOTTOM, 0.6, 0.0)
		_actors[id] = {"label": label}
		_order.append(id)
		_place_actors()
	_actors[id]["expression"] = expression
	_actors[id]["label"].text = "%s\n%s" % [tr(name_key), expression]


func _place_actors() -> void:
	var spacing := 1.0 / (_order.size() + 1)
	for index in range(_order.size()):
		var label: Label = _actors[_order[index]]["label"]
		var center := spacing * (index + 1)
		label.set_anchor_and_offset(SIDE_LEFT, center - spacing * 0.42, 0.0, true)
		label.set_anchor_and_offset(SIDE_RIGHT, center + spacing * 0.42, 0.0)


func _play_tone(player: AudioStreamPlayer, id: String, loop: bool) -> void:
	# 외부 소리 파일 없이 짧은 임시음을 만든다.
	var tone := AudioStreamWAV.new()
	tone.mix_rate = 8000
	var length := 1600
	var frames := tone.mix_rate if loop else length
	var data := PackedByteArray()
	data.resize(frames)
	var pitch := (220 if loop else 440) + posmod(hash(id), 120)
	for index in range(length):
		var envelope := sin(PI * index / length)
		var sample := sin(TAU * pitch * index / tone.mix_rate)
		data.encode_s8(index, int(sample * envelope * (10 if loop else 24)))
	tone.data = data
	if loop:
		tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
		tone.loop_end = frames
	player.stream = tone
	player.play()
