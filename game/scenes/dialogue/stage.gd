extends "res://scenes/dialogue/part.gd"

var _background := ""
var _music := ""
var _actors: Dictionary = {}
var _order: Array[String] = []

@onready var _backdrop: ColorRect = $Backdrop
@onready var _stage_label: Label = $StageLabel
@onready var _music_player: AudioStreamPlayer = $Music


func run_stage(change: Dictionary) -> void:
	var value: Variant = change["값"]
	match change["op"]:
		"배경":
			_background = value
			_backdrop.color = Color.from_hsv(posmod(hash(value), 360) / 360.0, 0.42, 0.30)
		"음악":
			_music = value
			_play_tone(_music_player, value, true)
		"효과음":
			var player := AudioStreamPlayer.new()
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
	_stage_label.text = "배경 · %s    음악 · %s" % [_background, _music]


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
