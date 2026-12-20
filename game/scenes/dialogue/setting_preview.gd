extends VBoxContainer

const T = preload("res://scenes/common/blossom_theme.gd")
const Store = preload("res://dialogue/settings.gd")
var _kit: T = preload("res://scenes/common/blossom_theme.tres")
var _sample := Label.new()
var _tone := AudioStreamPlayer.new()
var _animation: Tween
var _running: Button
var _caption := ""


func _ready() -> void:
	var who := Label.new()
	who.text = "미리 보기"
	who.add_theme_font_override("font", _kit.voice)
	who.add_theme_color_override("font_color", T.ACCENT)
	add_child(who)
	_sample.text = "이 속도로 대사가 표시됩니다."
	_sample.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sample.add_theme_font_override("font", _kit.voice)
	add_child(_sample)
	add_child(_tone)
	_kit.changed.connect(_scale)
	_scale()


func _scale() -> void:
	var large: bool = get_node("/root/DialogueSystemSettings").large
	_sample.add_theme_font_size_override("font_size", 22 if large else 19)


func stop() -> void:
	if _animation:
		_animation.kill()
	if _running:
		_running.text = _caption
		_running = null
	_tone.stop()
	_sample.visible_characters = -1


func read(speed: float, instant: bool) -> void:
	stop()
	if instant or not is_visible_in_tree():
		return
	_sample.visible_characters = 0
	var count := _sample.get_total_character_count()
	_animation = create_tween()
	_animation.tween_property(_sample, "visible_characters", count, count / speed)


func interval(button: Button, delay: float) -> void:
	stop()
	_running = button
	_caption = button.text
	button.text = "첫 줄 완료"
	_animation = create_tween()
	_animation.tween_interval(delay)
	_animation.tween_property(button, "text", "다음 줄 시작", 0)
	_animation.tween_interval(1.05)
	_animation.tween_callback(stop)


func listen(button: Button, key: String) -> void:
	stop()
	var system := get_node("/root/DialogueSystemSettings")
	if key == "master_volume":
		key = "sfx_volume" if system.value("sfx_volume") else "music_volume"
	if not system.value("master_volume") or not system.value(key):
		_running = button
		_caption = button.text
		button.text = "음소거"
		_animation = create_tween()
		_animation.tween_interval(1.3)
		_animation.tween_callback(stop)
		return
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var samples := PackedByteArray()
	var count := 11025
	samples.resize(count * 2)
	var hz := 440 if key == "music_volume" else 660
	for i in count:
		var t := float(i) / wave.mix_rate
		var envelope := minf(1, t * 100) * exp(-9 * t)
		samples.encode_s16(i * 2, roundi(8000 * envelope * sin(TAU * hz * t)))
	wave.data = samples
	_tone.bus = Store.VOLUME_BUSES[key]
	_tone.stream = wave
	_tone.play()
