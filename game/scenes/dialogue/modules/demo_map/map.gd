extends Control

signal finished(bundle: Dictionary)
signal request_lines(id: String)
signal save_allowed_changed(allowed: bool)

const BRIEFING := "briefing"
const READING := "reading"
const ROUTES := "routes"
const CLOSED := "closed"

var _phase := BRIEFING

@onready var _briefing: Button = $Briefing
@onready var _ferry: Button = $Ferry
@onready var _trail: Button = $Trail
@onready var _hint: Label = $Hint


func _ready() -> void:
	_briefing.pressed.connect(_read_briefing)
	_ferry.pressed.connect(_choose_route.bind("나루"))
	_trail.pressed.connect(_choose_route.bind("오솔길"))
	_sync_controls()
	(_ferry if _phase == ROUTES else _briefing).grab_focus()


func start(_args: Dictionary) -> void:
	_set_phase(BRIEFING)


func cancel() -> void:
	_set_phase(CLOSED)


func handle_play_input(event: InputEvent) -> void:
	if _phase != ROUTES or not event is InputEventKey or not event.pressed or event.is_echo():
		return
	match event.keycode:
		KEY_1:
			_choose_route("나루")
		KEY_2:
			_choose_route("오솔길")


func pause_for_lines() -> void:
	_set_phase(READING)


func resume_after_lines() -> void:
	_set_phase(ROUTES)
	_ferry.grab_focus()


func can_save() -> bool:
	return _phase == ROUTES


func snapshot() -> Dictionary:
	return {"phase": _phase}


func restore(args: Dictionary, point: Dictionary) -> bool:
	# 진입 사본은 되감기용이며, 슬롯의 현재 사본은 경로 선택 대기 상태만 저장한다.
	var phase: Variant = point.get("phase")
	if not args.is_empty() or point.size() != 1 or not phase is String:
		return false
	if phase != BRIEFING and phase != ROUTES:
		return false
	_phase = phase
	return true


func _read_briefing() -> void:
	if _phase == BRIEFING:
		request_lines.emit("시연지도안내")


func _choose_route(id: String) -> void:
	if _phase == ROUTES:
		_set_phase(CLOSED)
		finished.emit({"노드": id})


func _set_phase(phase: String) -> void:
	var was_allowed := can_save()
	_phase = phase
	if is_inside_tree():
		_sync_controls()
	if can_save() != was_allowed:
		save_allowed_changed.emit(can_save())


func _sync_controls() -> void:
	_briefing.disabled = _phase != BRIEFING
	_ferry.disabled = _phase != ROUTES
	_trail.disabled = _phase != ROUTES
	match _phase:
		BRIEFING:
			_hint.text = "먼저 갈림길 안내를 읽으세요."
		READING:
			_hint.text = "안내를 읽는 중입니다."
		ROUTES:
			_hint.text = "갈 길을 고르세요. (1 / 2)"
