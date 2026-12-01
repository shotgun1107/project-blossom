extends Control

const Runner = preload("res://dialogue/runner.gd")
const Part = preload("res://scenes/dialogue/part.gd")
const PROGRAM_PATH := "res://generated/dialogue/program.json"

class WaitPoint:
	signal completed

	var pending: int
	var winner: Part
	var choice := -1
	var dispatching := true
	var done := false

	func _init(count: int) -> void:
		pending = count

	func complete() -> void:
		done = true
		completed.emit()


@export var autostart := true
@onready var parts: Array[Part] = [$Stage, $Dialogue]
@onready var status: Label = $Status


func _ready() -> void:
	if autostart:
		var file := FileAccess.open(PROGRAM_PATH, FileAccess.READ)
		if file == null:
			status.text = "시험 대본을 먼저 변환해 주세요."
			return
		var parser := JSON.new()
		if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
			status.text = "시험 대본을 읽을 수 없습니다."
			return
		play(parser.data)


func play(program: Dictionary) -> Dictionary:
	status.text = ""
	var state: Dictionary = {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var characters: Dictionary = program["characters"]
	var cursor: Variant = {"scene": program["entry"], "index": 0}
	var choice_key: Variant = null
	while cursor != null:
		var result := Runner.step(program, cursor, state, choice_key)
		if not result["ok"]:
			return _fail(result["error"])
		cursor = result["cursor"]
		state = result["state"]
		choice_key = null
		var event: Variant = result["event"]
		if event == null:
			continue
		match event["op"]:
			"대사":
				var actor: Variant = event["인물"]
				event["name_key"] = "" if actor == null else characters[actor]["이름"]
				await _run_line(event)
			"선택":
				var options: Array = event["options"]
				var choice := await _run_options(options)
				if choice == -1:
					return _fail("선택지를 처리할 화면 응답이 없습니다.")
				choice_key = options[choice]
			"엔딩":
				status.text = "엔딩 · %s" % event["값"]
				return {"ending": event["값"]}
			"등장", "퇴장", "배경", "음악", "효과음":
				if event["op"] == "등장":
					event["name_key"] = characters[event["값"]["인물"]]["이름"]
				for part in parts:
					part.run_stage(event)
	return _fail("대본이 엔딩 없이 끝났습니다.")


func _run_line(line: Dictionary) -> void:
	var point := WaitPoint.new(parts.size())
	for part in parts:
		_show_line(part, line, point)
	if point.pending > 0:
		await point.completed


func _show_line(part: Part, line: Dictionary, point: WaitPoint) -> void:
	await part.run_line(line)
	point.pending -= 1
	if point.pending == 0:
		point.complete()


func _run_options(options: Array) -> int:
	var point := WaitPoint.new(parts.size())
	for part in parts:
		_ask_part(part, options, point)
	point.dispatching = false
	_finish_options(point)
	if not point.done:
		await point.completed
	return point.choice


func _ask_part(part: Part, options: Array, point: WaitPoint) -> void:
	# 부품 구현에 따라 즉시 반환하거나 입력을 기다린다.
	var choice: int = await part.call(&"run_options", options)
	if point.done or point.winner != null:
		return
	point.pending -= 1
	if choice >= 0 and choice < options.size():
		point.choice = choice
		point.winner = part
	_finish_options(point)


func _finish_options(point: WaitPoint) -> void:
	if point.dispatching or point.done or (point.winner == null and point.pending > 0):
		return
	if point.winner != null:
		# 취소가 동기 응답을 내도 먼저 확정한 응답만 사용한다.
		for part in parts:
			if part != point.winner:
				part.cancel_options()
	point.complete()


func _fail(message: String) -> Dictionary:
	status.text = message
	return {"error": message}
