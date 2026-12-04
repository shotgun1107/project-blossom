extends RefCounted

const Runner = preload("res://dialogue/runner.gd")
const DEFAULT_NODE_LIMIT := 50_000
const DEFAULT_EDGE_LIMIT := 200_000


class SearchNode:
	var cursor: Dictionary
	var state: Dictionary
	var clues: Dictionary
	var parent: int
	var choice: Variant
	var predecessors: Array[int] = []
	var automatic_next := -1


var _ids: Array[String] = []
var _clue_ids: Array[String] = []
var _entry: Dictionary
var _defaults: Dictionary = {}
var _started_masks: Dictionary[int, bool] = {0: true}
var _restored_paths: Dictionary[int, Array] = {}
var _nodes: Array[SearchNode] = []
var _visited: Dictionary[Array, int] = {}
var _locations: Dictionary[Array, bool] = {}
var _branches: Dictionary[Array, Dictionary] = {}
var _endings: Array[int] = []
var _diagnostics: Array[Dictionary] = []
var _errors: Dictionary[Array, bool] = {}
var _edges := 0


## format 0 대본을 탐색하고 CI 판정(ok), 탐색 완료 여부(complete), 진단을 반환한다.
## 경로는 선택·플레이 응답과 단서 획득 뒤 새 게임을 시작한 위치를 기록한다.
## 마지막 항목은 진단 위치와 해당 응답이다.
static func explore(
	program: Dictionary, node_limit: int = DEFAULT_NODE_LIMIT, edge_limit: int = DEFAULT_EDGE_LIMIT
) -> Dictionary:
	return new()._explore(program, node_limit, edge_limit)


# CI 진입점은 빈 집합으로 시작한다. 시험만 저장·획득·복원으로 재생한 대기점을 전달한다.
func _explore(
	program: Dictionary, node_limit: int, edge_limit: int, restored_points: Array[Dictionary] = []
) -> Dictionary:
	var variables: Dictionary = program["variables"]
	_ids.assign(variables.keys())
	_ids.sort()
	var definitions: Dictionary = program.get("clues", {})
	_clue_ids.assign(definitions.keys())
	_clue_ids.sort()
	for id: String in _ids:
		var definition: Dictionary = variables[id]
		var value: Variant = definition["기본값"]
		# Godot JSON은 정수 리터럴도 float로 읽고, 실행기의 상태 변경은 int를 돌려준다.
		_defaults[id] = int(value) if definition["타입"] == "정수" else value

	_entry = {"scene": program["entry"], "index": 0}
	if node_limit <= 0:
		return _incomplete(program, "nodes", 1, 0, [_path_entry(_entry, null)])
	_register(_visit_key(_entry, _defaults, 0), _entry, _defaults, {})
	var restore_limit := _queue_restored(program, restored_points, node_limit)
	if not restore_limit.is_empty():
		return restore_limit
	var head := 0
	while head < _nodes.size():
		var node := _nodes[head]
		var result := Runner.step(program, node.cursor, node.state, null, node.clues)
		var event: Variant = result.get("event")
		var op: String = event["op"] if event != null else ""
		if op == "엔딩":
			_endings.append(head)
		else:
			# 대기 이벤트 조회와 엔딩을 제외한 전이 시도를 간선으로 센다.
			var responses: Array = [null]
			var module_id := ""
			if op == "선택":
				responses = event["options"]
			elif op == "플레이":
				module_id = event["값"]["모듈"]
				responses = program["modules"][module_id]["결과"]
			for response: Variant in responses:
				var choice: Variant = (
					response if module_id.is_empty() else {"module": module_id, "result": response}
				)
				if _edges >= edge_limit:
					return _incomplete(
						program,
						"edges",
						_nodes.size() - head,
						_clue_mask(node.clues),
						_path(head, choice)
					)
				_edges += 1
				var next := result
				if response != null:
					next = Runner.step(program, node.cursor, node.state, response, node.clues)
				if not next["ok"]:
					_record_error(head, choice, next["error"])
					continue
				if op == "분기":
					var index: int = event["index"]
					_branches[[node.cursor["scene"], node.cursor["index"], index]] = {
						"cursor": node.cursor,
						"index": index,
					}
				var next_clues: Dictionary = next["clues"]
				var mask := _clue_mask(next_clues)
				var key := _visit_key(next["cursor"], next["state"], mask)
				if not _visited.has(key):
					if _nodes.size() >= node_limit:
						return _incomplete(
							program,
							"nodes",
							_nodes.size() - head,
							_clue_mask(node.clues),
							_path(head, choice)
						)
					_register(key, next["cursor"], next["state"], next_clues, head, choice)
				var target: int = _visited[key]
				_nodes[target].predecessors.append(head)
				# 화면에서 기다리는 무대 연출도 탐색에서는 자동으로 진행한다.
				if op != "대사" and op != "선택" and op != "플레이":
					node.automatic_next = target
				if not _queue_new_game(mask, target, node_limit):
					return _incomplete(
						program, "nodes", _nodes.size() - head, mask, _path(target, _restart(mask))
					)
		head += 1

	var gaps := _coverage_gaps(program)
	if not gaps.is_empty():
		_diagnostics.append({"kind": "unreachable", "locations": gaps})
	_check_escape()
	_check_automatic_cycles()
	return _report(true)


func _queue_restored(program: Dictionary, points: Array[Dictionary], node_limit: int) -> Dictionary:
	for point: Dictionary in points:
		var cursor: Dictionary = point["cursor"].duplicate()
		var state: Dictionary = point["state"].duplicate()
		var clues: Dictionary = point["clues"].duplicate()
		var mask := _clue_mask(clues)
		var key := _visit_key(cursor, state, mask)
		if _visited.has(key):
			continue
		var replay: Array[Dictionary] = point["path"].duplicate(true)
		var target := _nodes.size()
		if target >= node_limit:
			replay.append(_path_entry(cursor, null))
			return _incomplete(program, "nodes", target, mask, replay)
		_restored_paths[target] = replay
		_register(key, cursor, state, clues)
		if not _queue_new_game(mask, target, node_limit):
			return _incomplete(program, "nodes", _nodes.size(), mask, _path(target, _restart(mask)))
	return {}


func _queue_new_game(mask: int, parent: int, node_limit: int) -> bool:
	if _started_masks.has(mask):
		return true
	var key := _visit_key(_entry, _defaults, mask)
	if not _visited.has(key):
		if _nodes.size() >= node_limit:
			return false
		# 부모는 재현 경로에만 쓴다. 새 게임은 막다른 길의 탈출 간선이 아니다.
		_register(
			key,
			_entry,
			_defaults.duplicate(),
			_nodes[parent].clues.duplicate(),
			parent,
			_restart(mask)
		)
	_started_masks[mask] = true
	return true


func _restart(mask: int) -> Dictionary:
	return {"restart": true, "clue_mask": mask}


func _visit_key(cursor: Dictionary, state: Dictionary, mask: int) -> Array:
	var key := [cursor["scene"], cursor["index"]]
	for id: String in _ids:
		key.append(state[id])
	key.append(mask)
	return key


func _clue_mask(clues: Dictionary) -> int:
	var mask := 0
	for bit in range(_clue_ids.size()):
		if clues.has(_clue_ids[bit]):
			mask |= 1 << bit
	return mask


func _register(
	key: Array,
	cursor: Dictionary,
	state: Dictionary,
	clues: Dictionary,
	parent: int = -1,
	choice: Variant = null
) -> void:
	var node := SearchNode.new()
	node.cursor = cursor
	node.state = state
	node.clues = clues
	node.parent = parent
	node.choice = choice
	_visited[key] = _nodes.size()
	_locations[[cursor["scene"], cursor["index"]]] = true
	_nodes.append(node)


func _path(index: int, choice: Variant) -> Array[Dictionary]:
	var node := _nodes[index]
	var path: Array[Dictionary] = [_path_entry(node.cursor, choice)]
	while node.parent != -1:
		var parent := _nodes[node.parent]
		if node.choice != null:
			path.append(_path_entry(parent.cursor, node.choice))
		index = node.parent
		node = parent
	path.reverse()
	if _restored_paths.has(index):
		var replay: Array[Dictionary] = _restored_paths[index].duplicate(true)
		replay.append_array(path)
		return replay
	return path


func _path_entry(cursor: Dictionary, choice: Variant) -> Dictionary:
	if choice is Dictionary:
		if choice.has("restart"):
			return {"cursor": cursor, "restart": true, "clue_mask": choice["clue_mask"]}
		var result: Dictionary = choice["result"]
		return {"cursor": cursor, "module": choice["module"], "result": result.duplicate()}
	return {"cursor": cursor, "choice": choice}


func _record_error(index: int, choice: Variant, reason: String) -> void:
	var node := _nodes[index]
	var key := [node.cursor["scene"], node.cursor["index"], choice, reason]
	if not _errors.has(key):
		_errors[key] = true
		(
			_diagnostics
			. append(
				{
					"kind": "execution_error",
					"reason": reason,
					"state": node.state,
					"path": _path(index, choice),
				}
			)
		)


func _coverage_gaps(program: Dictionary) -> Dictionary:
	var gaps: Dictionary = {}
	var modules: Dictionary = program.get("modules", {})
	var fragments: Dictionary = {}
	for module: Dictionary in modules.values():
		for id: String in module.get("대사조각", []):
			fragments[id] = true
	var scenes: Dictionary = program["scenes"]
	for scene: String in scenes:
		if fragments.has(scene):
			continue
		if not _locations.has([scene, 0]):
			gaps.get_or_add("scenes", []).append(scene)
		var commands: Array = scenes[scene]
		for index in range(commands.size()):
			var command: Dictionary = commands[index]
			var cursor := {"scene": scene, "index": index}
			match command["op"]:
				"대사", "엔딩":
					if not _locations.has([scene, index]):
						var is_line: bool = command["op"] == "대사"
						(
							gaps
							. get_or_add("lines" if is_line else "endings", [])
							. append(
								{
									"cursor": cursor,
									"id": command["글" if is_line else "값"],
								}
							)
						)
				"분기":
					for branch_index in range(command["값"].size()):
						if not _branches.has([scene, index, branch_index]):
							gaps.get_or_add("branches", []).append(
								{"cursor": cursor, "index": branch_index}
							)
	return gaps


func _check_escape() -> void:
	var can_end := PackedByteArray()
	can_end.resize(_nodes.size())
	var queue := _endings.duplicate()
	for index: int in queue:
		can_end[index] = 1
	var head := 0
	while head < queue.size():
		for parent: int in _nodes[queue[head]].predecessors:
			if not can_end[parent]:
				can_end[parent] = 1
				queue.append(parent)
		head += 1

	var trapped: Array[Dictionary] = []
	for index in range(_nodes.size()):
		if not can_end[index]:
			var node := _nodes[index]
			trapped.append({"cursor": node.cursor, "state": node.state})
	if not trapped.is_empty():
		_diagnostics.append({"kind": "no_ending_path", "nodes": trapped})


func _check_automatic_cycles() -> void:
	# 입력 없는 노드의 다음 간선은 하나다. 현재 순회의 번호를 다시 만나면 순환이다.
	var marks := PackedInt32Array()
	marks.resize(_nodes.size())
	marks.fill(-1)
	var cycles: Array[Dictionary] = []
	for start in range(_nodes.size()):
		var index := start
		while index != -1 and marks[index] == -1:
			marks[index] = start
			index = _nodes[index].automatic_next
		if index != -1 and marks[index] == start:
			var node := _nodes[index]
			cycles.append({"cursor": node.cursor, "state": node.state})
	if not cycles.is_empty():
		_diagnostics.append({"kind": "automatic_cycle", "nodes": cycles})


func _incomplete(
	program: Dictionary, limit: String, pending: int, clue_mask: int, path: Array[Dictionary]
) -> Dictionary:
	(
		_diagnostics
		. append(
			{
				"kind": "incomplete",
				"limit": limit,
				"visited": _nodes.size(),
				"edges": _edges,
				"pending": pending,
				"clue_mask": clue_mask,
				"path": path,
				"unconfirmed": _coverage_gaps(program),
			}
		)
	)
	return _report(false)


func _report(complete: bool) -> Dictionary:
	return {
		"ok": complete and _diagnostics.is_empty(),
		"complete": complete,
		"visited": _nodes.size(),
		"edges": _edges,
		"taken_branches": _branches.values(),
		"diagnostics": _diagnostics,
	}
