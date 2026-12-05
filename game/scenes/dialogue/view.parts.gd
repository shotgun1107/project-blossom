extends RefCounted

const Part = preload("res://scenes/dialogue/part.gd")
const WaitPoint = preload("res://scenes/dialogue/wait_point.gd")


static func run_line(parts: Array[Part], line: Dictionary, point: WaitPoint) -> void:
	for part in parts:
		_show_line(part, line, point)
	if not point.done and point.pending > 0:
		await point.completed


static func _show_line(part: Part, line: Dictionary, point: WaitPoint) -> void:
	await part.run_line(line)
	if point.invalidated:
		return
	point.pending -= 1
	if point.pending == 0:
		point.complete()


static func run_options(parts: Array[Part], options: Array, point: WaitPoint = null) -> int:
	if point == null:
		point = WaitPoint.new(parts.size())
	point.is_options = true
	for part in parts:
		_ask_part(part, options, point, parts)
	point.dispatching = false
	_finish_options(point, parts)
	if not point.done:
		await point.completed
	return point.choice


static func _ask_part(part: Part, options: Array, point: WaitPoint, parts: Array[Part]) -> void:
	# 부품 구현에 따라 즉시 반환하거나 입력을 기다린다.
	var choice: int = await part.call(&"run_options", options)
	if point.invalidated or point.done or point.winner != null:
		return
	point.pending -= 1
	if choice >= 0 and choice < options.size():
		point.choice = choice
		point.winner = part
	_finish_options(point, parts)


static func _finish_options(point: WaitPoint, parts: Array[Part]) -> void:
	if point.invalidated or point.dispatching or point.done:
		return
	if point.winner == null and point.pending > 0:
		return
	if point.winner != null:
		# 취소가 동기 응답을 내도 먼저 확정한 응답만 사용한다.
		for part in parts:
			if part != point.winner:
				part.cancel_options()
	point.complete()
