extends RefCounted

signal completed

const Part = preload("res://scenes/dialogue/part.gd")

var pending: int
var winner: Part
var choice := -1
var dispatching := true
var done := false
var invalidated := false
var is_options := false


func _init(count: int) -> void:
	pending = count


func complete() -> void:
	if done:
		return
	done = true
	completed.emit()


func run_line(parts: Array[Part], line: Dictionary) -> void:
	for part in parts:
		_show_line(part, line)
	if not done and pending > 0:
		await completed


func _show_line(part: Part, line: Dictionary) -> void:
	await part.run_line(line)
	if invalidated:
		return
	pending -= 1
	if pending == 0:
		complete()


func run_options(parts: Array[Part], options: Array) -> int:
	is_options = true
	for part in parts:
		_ask_part(part, parts, options)
	dispatching = false
	_finish_options(parts)
	if not done:
		await completed
	return choice


func _ask_part(part: Part, parts: Array[Part], options: Array) -> void:
	# 부품 구현에 따라 즉시 반환하거나 입력을 기다린다.
	var response: int = await part.call(&"run_options", options)
	if invalidated or done or winner != null:
		return
	pending -= 1
	if response >= 0 and response < options.size():
		choice = response
		winner = part
	_finish_options(parts)


func _finish_options(parts: Array[Part]) -> void:
	if invalidated or dispatching or done:
		return
	if winner == null and pending > 0:
		return
	if winner != null:
		# 취소가 동기 응답을 내도 먼저 확정한 응답만 사용한다.
		for part in parts:
			if part != winner:
				part.cancel_options()
	complete()
