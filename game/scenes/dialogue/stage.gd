extends "res://scenes/dialogue/part.gd"

const SystemSettings = preload("res://scenes/dialogue/settings.runtime.gd")
const PORTRAIT_TOP := 0.05
const PORTRAIT_HEIGHT := 1.3
const DEBUG_UI := "blossom/debug_ui"
const LEGACY_MUSIC_VOLUME := 100
const FILTER_CHANNEL_PREFIX := "filter:"
const CHANNELS := {
	"전환": "background",
	"대기": "wait",
	"흔들림": "shake",
	"번쩍임": "flash",
	"등장": "actors",
	"퇴장": "actors",
	"음악 시작": "music",
	"음악 정지": "music",
	"음량": "music",
}


class EffectPlayback:
	signal completed

	var tween: Tween
	var settle := Callable()
	var group: RefCounted


var assets: Dictionary = {}
var _characters: Dictionary = {}
var _background := ""
var _shown_background := ""
var _music := ""
var _music_volume := LEGACY_MUSIC_VOLUME
var _actors: Dictionary = {}
var _order: Array[String] = []
var _actors_visible := true
var _effects: Dictionary[String, EffectPlayback] = {}
# 삽입 순서는 아래층부터다. 화면에 남아 있는 해제 트윈은 이 목록에 넣지 않는다.
var _filter_targets: Dictionary = {}
var _filters: Control
var _transition: ColorRect
var _flash: ColorRect
var _reduce_shake_flash := false

@onready var _backdrop: ColorRect = $Backdrop
@onready var _initial_color := _backdrop.color
@onready var _stage_label: Label = $StageLabel
@onready var _music_player: AudioStreamPlayer = $Music
@onready var _system_settings := get_node("/root/DialogueSystemSettings") as SystemSettings


func _ready() -> void:
	resized.connect(_place_actors)
	_stage_label.visible = OS.is_debug_build() and ProjectSettings.get_setting(DEBUG_UI, false)
	# 내부 뒤쪽 자식은 나중에 들어오는 인물 위, 전환막과 번쩍임 아래에 그린다.
	_filters = Control.new()
	_filters.name = &"Filters"
	_filters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_filters, false, Node.INTERNAL_MODE_BACK)
	_filters.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition = _add_curtain(&"Transition", self)
	_flash = _add_curtain(&"Flash", self)
	_system_settings.settings_changed.connect(_sync_effect_settings)
	_sync_effect_settings()


func _exit_tree() -> void:
	cancel_effects()


func run_stage(change: Dictionary) -> void:
	var value: Variant = change["값"]
	match change["op"]:
		"배경":
			_settle_effect("background")
			_background = value
			_draw_background(value)
		"음악":
			_settle_effect("music")
			_music = value
			_music_player.volume_linear = _music_volume / 100.0
			_draw_music(value)
		"효과음":
			var player := AudioStreamPlayer.new()
			player.bus = &"SFX"
			$Sound.add_child(player)
			player.finished.connect(player.queue_free)
			_play_tone(player, value, false)
		"등장":
			_settle_effect("actors")
			_show_actor(value["인물"], value["표정"], change["name_key"])
		"퇴장":
			_settle_effect("actors")
			var actor := _remove_actor(value)
			if actor != null:
				_discard_actor(actor)
	_update_stage_label()


# 컴파일된 연출의 값. 0ms도 호출 안에서 완료를 전달한다.
func play_effect(
	effect: Dictionary,
	characters: Dictionary,
	on_completed := Callable(),
	instant := false,
	group: RefCounted = null
) -> void:
	var kind: String = effect["종류"]
	var is_filter := kind == "필터" or kind == "필터 해제"
	var channel: String = FILTER_CHANNEL_PREFIX + effect["층"] if is_filter else CHANNELS[kind]
	_settle_effect(channel)
	# 같은 층의 이전 해제를 끝내고 나서야 존재 여부와 그리기 순서가 정해진다.
	var layer: ColorRect = _filters.get_node_or_null(NodePath(effect["층"])) if is_filter else null
	var playback := EffectPlayback.new()
	playback.group = group
	if on_completed.is_valid():
		playback.completed.connect(on_completed, CONNECT_ONE_SHOT)
	_effects[channel] = playback
	var seconds: float = 0.0 if instant else effect["시간"] / 1000.0
	if (kind == "퇴장" and not _actors.has(effect["인물"])) or (kind == "필터 해제" and layer == null):
		seconds = 0.0
	if seconds > 0.0:
		playback.tween = create_tween()
	var tween := playback.tween
	match channel:
		"background":
			_background = effect["배경"]
			_transition.color = Color(Color(effect["색"]), 0.0)
			playback.settle = _finish_transition.bind(_background)
			if tween != null:
				tween.tween_property(_transition, "color:a", 1.0, seconds / 2.0)
				tween.tween_callback(_draw_background.bind(_background))
				tween.tween_property(_transition, "color:a", 0.0, seconds / 2.0)
		"wait":
			if tween != null:
				tween.tween_interval(seconds)
		"shake":
			playback.settle = _shake.bind(1.0, 0.0)
			if tween != null:
				tween.tween_method(_shake.bind(effect["폭"] / 100.0), 0.0, 1.0, seconds)
		"flash":
			_flash.color = Color(Color(effect["색"]), 0.0)
			playback.settle = _set_flash_alpha.bind(0.0)
			if tween != null:
				var peak: float = effect["밝기"] / 100.0
				tween.tween_method(_set_flash_alpha, 0.0, peak, seconds / 2.0)
				tween.tween_method(_set_flash_alpha, peak, 0.0, seconds / 2.0)
		"actors":
			_play_actor(effect, characters, playback, seconds)
		"music":
			_play_music(effect, playback, seconds)
		_:
			_play_filter(effect, layer, playback, seconds)
	if tween == null:
		_complete_effect(channel, playback)
	else:
		tween.finished.connect(_complete_effect.bind(channel, playback), CONNECT_ONE_SHOT)


func finish_effects(group: RefCounted = null) -> void:
	var active: Dictionary[String, EffectPlayback] = {}
	for channel: String in _effects:
		var playback := _effects[channel]
		if group == null or playback.group == group:
			active[channel] = playback
	# 화면부터 정리하되, 콜백이 초기화하거나 교체한 재생은 알리지 않는다.
	for channel: String in active:
		var playback: EffectPlayback = active[channel]
		if _effects.get(channel) == playback:
			_apply_end(playback)
	for channel: String in active:
		_complete_effect(channel, active[channel])


func cancel_effects() -> void:
	for channel: String in _effects.keys():
		_settle_effect(channel)


func _complete_effect(channel: String, playback: EffectPlayback) -> void:
	if _effects.get(channel) != playback:
		return
	_apply_end(playback)
	if _effects.get(channel) == playback:
		_effects.erase(channel)
		playback.completed.emit()


func _settle_effect(channel: String) -> void:
	var playback: EffectPlayback = _effects.get(channel)
	if playback == null:
		return
	_effects.erase(channel)
	_apply_end(playback)


func _apply_end(playback: EffectPlayback) -> void:
	if playback.tween != null:
		playback.tween.kill()
		playback.tween = null
	var settle := playback.settle
	playback.settle = Callable()
	if settle.is_valid():
		settle.call()


func start_game(characters: Dictionary, defaults: Dictionary) -> void:
	# 연출 기본값 파일 없이 컴파일한 v0 대본은 기존 음량을 유지한다.
	_music_volume = int(defaults.get("music_volume", LEGACY_MUSIC_VOLUME))
	_reset_stage({}, characters)


func snapshot() -> Dictionary:
	var expressions: Dictionary = {}
	for id in _order:
		expressions[id] = _actors[id]["expression"]
	return {
		"background": _background,
		"music": _music,
		"music_volume": _music_volume,
		"expressions": expressions,
		"order": _order.duplicate(),
		"filters": _filter_targets.values().duplicate(true),
	}


func set_actors_visible(shown: bool) -> void:
	_actors_visible = shown
	for actor: Dictionary in _actors.values():
		actor["label"].visible = shown


func restore(stage: Dictionary, characters: Dictionary) -> void:
	_music_volume = int(stage.get("music_volume", LEGACY_MUSIC_VOLUME))
	_reset_stage(stage, characters)


# 단서 쓰기 재시도로 임시로 되그려도 목표 음량과 필터 재생은 유지한다.
func redraw(stage: Dictionary, characters: Dictionary) -> void:
	for channel: String in _effects.keys():
		if not channel.begins_with(FILTER_CHANNEL_PREFIX):
			_settle_effect(channel)
	_draw_stage(stage, characters)


func _reset_stage(stage: Dictionary, characters: Dictionary) -> void:
	cancel_effects()
	for layer: ColorRect in _filters.get_children():
		_remove_filter(layer)
	_filter_targets.clear()
	for filter: Dictionary in stage.get("filters", []):
		var id: String = filter["층"]
		_filter_targets[id] = filter.duplicate()
		_add_curtain(StringName(id), _filters).color = _filter_target_color(filter)
	_draw_stage(stage, characters)


func _draw_stage(stage: Dictionary, characters: Dictionary) -> void:
	_characters = characters
	for id in _order:
		var actor: Control = _actors[id]["label"]
		remove_child(actor)
		actor.queue_free()
	_actors.clear()
	_order.clear()
	for player: AudioStreamPlayer in $Sound.get_children():
		player.stop()
		$Sound.remove_child(player)
		player.queue_free()
	_background = stage.get("background", "")
	_draw_background(_background)
	_music_player.volume_linear = _music_volume / 100.0
	var music: String = stage.get("music", "")
	if music != _music:
		_music = music
		_draw_music(music)
	for id: String in stage.get("order", []):
		_show_actor(id, stage["expressions"][id], characters[id]["이름"])
	_update_stage_label()


func _add_curtain(node_name: StringName, parent: Control) -> ColorRect:
	var curtain := ColorRect.new()
	curtain.name = node_name
	curtain.color = Color.TRANSPARENT
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mode := Node.INTERNAL_MODE_BACK if parent == self else Node.INTERNAL_MODE_DISABLED
	parent.add_child(curtain, false, mode)
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return curtain


func _play_filter(
	effect: Dictionary, layer: ColorRect, playback: EffectPlayback, seconds: float
) -> void:
	var id: String = effect["층"]
	var target: Color
	if effect["종류"] == "필터 해제":
		_filter_targets.erase(id)
		if layer == null:
			return
		target = Color(layer.color, 0.0)
		playback.settle = _remove_filter.bind(layer)
	else:
		var filter := {"층": id, "색": effect["색"], "농도": effect["농도"]}
		_filter_targets[id] = filter
		target = _filter_target_color(filter)
		if layer == null:
			layer = _add_curtain(StringName(id), _filters)
			layer.color = Color(target, 0.0)
		playback.settle = layer.set_color.bind(target)
	if playback.tween != null:
		playback.tween.tween_property(layer, "color", target, seconds)


func _filter_target_color(filter: Dictionary) -> Color:
	return Color(Color(filter["색"]), filter["농도"] / 100.0)


func _remove_filter(layer: ColorRect) -> void:
	_filters.remove_child(layer)
	layer.queue_free()


func _finish_transition(id: String) -> void:
	_transition.color.a = 0.0
	_draw_background(id)


func _draw_background(id: String) -> void:
	_shown_background = id
	var path: String = assets.get(id, {}).get("경로", "")
	# 시연·0장이 공유하는 임시 자원은 그림 연결 전까지 기존 배경색을 유지한다.
	if path in ["res://대본/정의/시연/ferry.tres", "res://대본/정의/채광소/placeholder.tres"]:
		path = ""
	$Backdrop/Picture.texture = _texture(path)
	_backdrop.color = (
		_initial_color
		if id.is_empty()
		else Color.from_hsv(posmod(hash(id), 360) / 360.0, 0.42, 0.30)
	)
	_update_stage_label()


func _texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _sync_effect_settings() -> void:
	_reduce_shake_flash = _system_settings.value("reduce_shake_flash")
	if _reduce_shake_flash:
		# 화면만 원위치로 돌리고 재생 중인 트윈과 완료 신호는 건드리지 않는다.
		_shake(0.0, 0.0)
		_set_flash_alpha(0.0)


func _set_flash_alpha(alpha: float) -> void:
	_flash.color.a = 0.0 if _reduce_shake_flash else alpha


func _shake(progress: float, width: float) -> void:
	var offset := 0.0 if _reduce_shake_flash else sin(TAU * 3.0 * progress) * width * size.x
	position.x = offset
	# 흔들리는 동안 배경의 가장자리를 채우고 막은 화면에 고정한다.
	_backdrop.offset_left = minf(0.0, -offset)
	_backdrop.offset_right = maxf(0.0, -offset)
	for curtain in [_filters, _transition, _flash]:
		curtain.offset_left = -offset
		curtain.offset_right = -offset


func _play_music(effect: Dictionary, playback: EffectPlayback, seconds: float) -> void:
	var gain := _music_volume / 100.0
	var stop: bool = effect["종류"] == "음악 정지"
	match effect["종류"]:
		"음악 시작":
			_music = effect["음악"]
			_music_player.volume_linear = 0.0
			_draw_music(_music)
		"음악 정지":
			_music = ""
			gain = 0.0
		"음량":
			_music_volume = int(effect["목표"])
			gain = _music_volume / 100.0
	_update_stage_label()
	playback.settle = _finish_music.bind(gain, stop)
	if playback.tween != null:
		playback.tween.tween_property(_music_player, "volume_linear", gain, seconds)


func _finish_music(gain: float, stop: bool) -> void:
	_music_player.volume_linear = gain
	if stop:
		_draw_music("")


func _draw_music(id: String) -> void:
	if id.is_empty():
		_music_player.stop()
		_music_player.stream = null
	else:
		_play_tone(_music_player, id, true)


func _update_stage_label() -> void:
	_stage_label.text = "배경 · %s    음악 · %s" % [_shown_background, _music]


func _play_actor(
	effect: Dictionary, characters: Dictionary, playback: EffectPlayback, seconds: float
) -> void:
	var id: String = effect["인물"]
	var entering: bool = effect["종류"] == "등장"
	var existing := _actors.has(id)
	var actor: Control
	if entering:
		_show_actor(id, effect["표정"], characters[id]["이름"])
		actor = _actors[id]["label"]
	else:
		actor = _remove_actor(id)
		if actor == null:
			return
		playback.settle = _discard_actor.bind(actor)
	var tween := playback.tween
	if tween == null:
		return
	if entering and existing:
		tween.tween_interval(seconds)
		return
	var slide := _slide_actor.bind(actor, effect["방향"] == "왼쪽")
	var start := 1.0 if entering else 0.0
	var end := 1.0 - start
	slide.call(start)
	tween.tween_method(slide, start, end, seconds)
	if entering:
		playback.settle = slide.bind(0.0)


func _slide_actor(progress: float, actor: Control, left: bool) -> void:
	var anchor_x := actor.anchor_left * size.x
	var outside := -actor.size.x if left else size.x
	actor.position.x = lerpf(anchor_x, outside, progress)


func _remove_actor(id: String) -> Control:
	if not _actors.has(id):
		return null
	var actor: Control = _actors[id]["label"]
	_actors.erase(id)
	_order.erase(id)
	_place_actors()
	return actor


func _discard_actor(actor: Control) -> void:
	actor.hide()
	actor.queue_free()


func _show_actor(id: String, expression: String, name_key: String) -> void:
	var pictures: Dictionary = _characters.get(id, {}).get("그림", {})
	var texture := _texture(pictures.get(expression, ""))
	var actor: Control = _actors.get(id, {}).get("label")
	if actor == null or (actor is Label) != (texture == null):
		var previous := actor
		actor = _actor_box(id) if texture == null else _portrait()
		actor.visible = _actors_visible
		add_child(actor)
		if previous == null:
			_order.append(id)
		else:
			move_child(actor, previous.get_index())
			_discard_actor(previous)
		_actors[id] = {"label": actor}
	_actors[id]["expression"] = expression
	if actor is AspectRatioContainer:
		actor.ratio = texture.get_size().aspect()
		actor.get_child(0).texture = texture
	elif _stage_label.visible:
		actor.text = "%s\n%s" % [tr(name_key), expression]
	_place_actors()


func _actor_box(id: String) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var rectangle := StyleBoxFlat.new()
	rectangle.bg_color = Color.from_hsv(posmod(hash(id), 360) / 360.0, 0.28, 0.45)
	label.add_theme_stylebox_override("normal", rectangle)
	label.anchor_top = 0.3
	label.anchor_bottom = 0.6
	return label


func _portrait() -> AspectRatioContainer:
	var frame := AspectRatioContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.alignment_vertical = AspectRatioContainer.ALIGNMENT_END
	frame.anchor_top = PORTRAIT_TOP
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.add_child(picture)
	return frame


func speaker_position(id: Variant) -> float:
	if not _actors.has(id):
		return .5
	var actor: Control = _actors[id]["label"]
	return (actor.anchor_left + actor.anchor_right) / 2


func _place_actors() -> void:
	var spacing := 1.0 / (_order.size() + 1)
	for index in range(_order.size()):
		var actor: Control = _actors[_order[index]]["label"]
		var center := spacing * (index + 1)
		var left := center - spacing * 0.42
		var right := center + spacing * 0.42
		if actor is AspectRatioContainer:
			# 기존 자리 사이의 중점을 경계로 삼고 양 끝은 화면 가장자리까지 쓴다.
			left = 0.0 if index == 0 else center - spacing * 0.5
			right = 1.0 if index == _order.size() - 1 else center + spacing * 0.5
			# 폭 때문에 줄어든 그림도 화면 아래에서 뜨지 않게 한다.
			var height: float = (right - left) * size.aspect() / actor.ratio
			actor.anchor_bottom = maxf(1.0, PORTRAIT_TOP + minf(PORTRAIT_HEIGHT, height))
		actor.set_anchor_and_offset(SIDE_LEFT, left, 0.0, true)
		actor.set_anchor_and_offset(SIDE_RIGHT, right, 0.0)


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
