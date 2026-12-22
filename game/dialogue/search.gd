extends RefCounted

const Runner = preload("res://dialogue/runner.gd")
const PROGRAM := "res://generated/dialogue/program.json"
const PLAN := "res://generated/dialogue/search.json"
const DEFAULT_NODE_LIMIT := 50_000
const DEFAULT_EDGE_LIMIT := 200_000


class SearchNode:
	var cursor: Dictionary
	var state: Dictionary
	var clues: Dictionary
	var current_checkpoint: Variant
	var checkpoints: Dictionary
	var parent: int
	var choice: Variant
	var predecessors: Array[int] = []
	var automatic_next := -1


class CommandCost:
	var visited := 0
	var edges := 0
	var growth := 0
	var operation := ""


var _live: Dictionary = {}
var _live_mask := -1
var _ids: Array[String] = []
var _checkpoint_ids: Array[String] = []
var _clue_ids: Array[String] = []
var _entry: Dictionary
var _defaults: Dictionary = {}
var _started_masks: Dictionary[int, bool] = {0: true}
var _restored_paths: Dictionary[int, Array] = {}
var _nodes: Array[SearchNode] = []
var _visited: Dictionary[Array, int] = {}
var _locations: Dictionary[Array, CommandCost] = {}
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
	return _search(program, node_limit, edge_limit, _load_plan(program))


static func _load_plan(program: Dictionary) -> Dictionary:
	# 팩과 다른 시험 입력이나 예전 산출물에는 전체 키를 쓴다.
	if not FileAccess.file_exists(PLAN):
		return {}
	var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	if not plan is Dictionary or not plan.get("live") is Dictionary:
		return {}
	var live: Dictionary = plan["live"]
	if not live.get("scenes") is Dictionary or not live.get("clues") is Array:
		return {}
	var source := FileAccess.get_file_as_string(PROGRAM)
	if source.sha256_text() != plan.get("program_sha256") or JSON.parse_string(source) != program:
		return {}
	return live


static func _search(
	program: Dictionary, node_limit: int, edge_limit: int, live: Dictionary
) -> Dictionary:
	var report: Dictionary = new()._explore(program, node_limit, edge_limit, [], live)
	# 탈출 불가와 자동 순환은 합치기 전의 모든 상태를 진단에 싣는다.
	if not live.is_empty() and report["complete"]:
		for item: Dictionary in report["diagnostics"]:
			if item["kind"] == "no_ending_path":
				return new()._explore(program, node_limit, edge_limit)
	return report


## 팩 검사와 본편 전체를 읽는 시험에 같은 시간 예산을 적용한다.
## 방문 키와 판정은 explore와 같고, 한도를 넘으면 미완료로 실패한다.
static func explore_pack(program: Dictionary) -> Dictionary:
	return explore(program, 300_000, 1_200_000)


## 조합은 같은 명령에서 구별한 방문 키 수다. 한도에 걸리면 중단 시점까지의 관측값만 표시한다.
static func cost_summary(report: Dictionary) -> String:
	var status := "완료" if report["ok"] else "완료 · 진단 있음"
	if not report["complete"]:
		status = "미완료 · 중단 시점까지"
	var lines := PackedStringArray()
	lines.append(
		"탐색 비용 · %s · 총 방문 %d · 간선 %d · 명령 번호는 0부터" % [status, report["visited"], report["edges"]]
	)
	lines.append("탐색 비용 · 조합은 같은 명령에 도달한 상태 수입니다. 각 노드에서 새로 찾은 후속 노드는 둘째부터 증가량에 셉니다.")
	for row: Dictionary in report["scene_costs"]:
		var text := (
			"탐색 비용 · %s · 방문 %d · 간선 %d · 최다 %d조합 [%d]"
			% [row["scene"], row["visited"], row["edges"], row["peak_states"], row["peak_index"]]
		)
		if row["growth"] > 0:
			text += (
				" · 최대 증가 +%d [%d] %s" % [row["growth"], row["growth_index"], row["growth_op"]]
			)
		lines.append(text)
	return "\n".join(lines)


# CI 진입점은 빈 집합으로 시작한다. 시험만 저장·획득·복원으로 재생한 대기점을 전달한다.
func _explore(
	program: Dictionary,
	node_limit: int,
	edge_limit: int,
	restored_points: Array[Dictionary] = [],
	live: Dictionary = {}
) -> Dictionary:
	var variables: Dictionary = program["variables"]
	_ids.assign(variables.keys())
	_ids.sort()
	var definitions: Dictionary = program.get("clues", {})
	_clue_ids.assign(definitions.keys())
	_clue_ids.sort()
	if not live.is_empty():
		_live = live["scenes"]
		_live_mask = 0
		for bit in range(_clue_ids.size()):
			if _clue_ids[bit] in live["clues"]:
				_live_mask |= 1 << bit
	for id: String in _ids:
		var definition: Dictionary = variables[id]
		# 회차 값은 현재 상태에서만 구별한다. 사본에 있던 값은 회귀 때 쓰지 않는다.
		if definition.get("범위") != "회차":
			_checkpoint_ids.append(id)
		var value: Variant = definition["기본값"]
		# Godot JSON은 정수 리터럴도 float로 읽고, 실행기의 상태 변경은 int를 돌려준다.
		_defaults[id] = int(value) if definition["타입"] == "정수" else value

	_entry = {"scene": program["entry"], "index": 0}
	if node_limit <= 0:
		return _incomplete(program, "nodes", 1, 0, [_path_entry(_entry, null)])
	var start := _start_point()
	_register(_visit_key(start, 0), start)
	var restore_limit := _queue_restored(program, restored_points, node_limit)
	if not restore_limit.is_empty():
		return restore_limit
	var head := 0
	while head < _nodes.size():
		var node := _nodes[head]
		var cost := _locations[[node.cursor["scene"], node.cursor["index"]]]
		var has_new_successor := false
		var result := _step(program, node)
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
				cost.edges += 1
				var next := result
				if response != null:
					next = _step(program, node, response)
				if not next["ok"]:
					_record_error(head, choice, next["error"])
					continue
				if op == "분기":
					var index: int = event["index"]
					_branches[[node.cursor["scene"], node.cursor["index"], index]] = {
						"cursor": node.cursor,
						"index": index,
					}
				_inherit_checkpoints(node, next)
				var mask := _clue_mask(next["clues"])
				var key := _visit_key(next, mask)
				if not _visited.has(key):
					if _nodes.size() >= node_limit:
						return _incomplete(
							program,
							"nodes",
							_nodes.size() - head,
							_clue_mask(node.clues),
							_path(head, choice)
						)
					_register(key, next, head, choice)
					# 한 노드에서 처음 발견한 후속 노드가 N개면 분기로 N-1개가 더 생긴다.
					if has_new_successor:
						cost.growth += 1
						cost.operation = op
					has_new_successor = true
				var target: int = _visited[key]
				_nodes[target].predecessors.append(head)
				# 무대 연출과 강제회귀는 탐색에서는 입력 없는 자동 간선이다.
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


func _step(program: Dictionary, node: SearchNode, response: Variant = null) -> Dictionary:
	return Runner.step(
		program,
		node.cursor,
		node.state,
		response,
		node.clues,
		node.current_checkpoint,
		node.checkpoints
	)


func _inherit_checkpoints(node: SearchNode, next: Dictionary) -> void:
	# 회귀에서는 현재 ID만 바뀐다. 선언을 지날 때만 경로의 맵을 복사해 해당 ID를 교체한다.
	var checkpoints := node.checkpoints
	var current: Variant = next.get("current_checkpoint", node.current_checkpoint)
	var event: Variant = next["event"]
	if event != null and event["op"] == "복귀점":
		current = event["값"]
		checkpoints = checkpoints.duplicate()
		checkpoints[current] = {"cursor": next["cursor"], "state": next["state"]}
	next["current_checkpoint"] = current
	next["checkpoints"] = checkpoints


func _queue_restored(program: Dictionary, points: Array[Dictionary], node_limit: int) -> Dictionary:
	for restored: Dictionary in points:
		var point := restored.duplicate(true)
		var mask := _clue_mask(point["clues"])
		var key := _visit_key(point, mask)
		if _visited.has(key):
			continue
		var replay: Array[Dictionary] = point["path"]
		var target := _nodes.size()
		if target >= node_limit:
			replay.append(_path_entry(point["cursor"], null))
			return _incomplete(program, "nodes", target, mask, replay)
		_restored_paths[target] = replay
		_register(key, point)
		if not _queue_new_game(mask, target, node_limit):
			return _incomplete(program, "nodes", _nodes.size(), mask, _path(target, _restart(mask)))
	return {}


func _queue_new_game(mask: int, parent: int, node_limit: int) -> bool:
	if _started_masks.has(mask & _live_mask):
		return true
	var start := _start_point(_nodes[parent].clues)
	var key := _visit_key(start, mask)
	if not _visited.has(key):
		if _nodes.size() >= node_limit:
			return false
		# 부모는 재현 경로에만 쓴다. 새 게임은 막다른 길의 탈출 간선이 아니다.
		_register(key, start, parent, _restart(mask))
	_started_masks[mask & _live_mask] = true
	return true


func _start_point(clues: Dictionary = {}) -> Dictionary:
	return {"cursor": _entry, "state": _defaults, "clues": clues}


func _restart(mask: int) -> Dictionary:
	return {"restart": true, "clue_mask": mask}


func _visit_key(point: Dictionary, mask: int) -> Array:
	var key := _snapshot_key(point)
	key.append(mask & _live_mask)
	key.append(point.get("current_checkpoint"))
	var checkpoints: Dictionary = point.get("checkpoints", {})
	var checkpoint_ids := checkpoints.keys()
	checkpoint_ids.sort()
	for id: String in checkpoint_ids:
		key.append([id, _snapshot_key(checkpoints[id], true)])
	return key


func _snapshot_key(point: Dictionary, checkpoint: bool = false) -> Array:
	var cursor: Dictionary = point["cursor"]
	var state: Dictionary = point["state"]
	var key := [cursor["scene"], cursor["index"]]
	for id: String in _live.get(cursor["scene"], _ids):
		if not checkpoint or id in _checkpoint_ids:
			key.append(state[id])
	return key


func _clue_mask(clues: Dictionary) -> int:
	var mask := 0
	for bit in range(_clue_ids.size()):
		if clues.has(_clue_ids[bit]):
			mask |= 1 << bit
	return mask


func _register(key: Array, point: Dictionary, parent: int = -1, choice: Variant = null) -> void:
	var node := SearchNode.new()
	node.cursor = point["cursor"]
	node.state = point["state"]
	node.clues = point["clues"]
	node.current_checkpoint = point.get("current_checkpoint")
	node.checkpoints = point.get("checkpoints", {})
	node.parent = parent
	node.choice = choice
	_visited[key] = _nodes.size()
	var location := [node.cursor["scene"], node.cursor["index"]]
	if not _locations.has(location):
		_locations[location] = CommandCost.new()
	_locations[location].visited += 1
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
		"scene_costs": _scene_costs(),
		"taken_branches": _branches.values(),
		"diagnostics": _diagnostics,
	}


func _scene_costs() -> Array[Dictionary]:
	var scenes: Dictionary[String, Dictionary] = {}
	for location: Array in _locations:
		var scene: String = location[0]
		var index: int = location[1]
		var cost := _locations[location]
		if not scenes.has(scene):
			scenes[scene] = {
				"scene": scene,
				"visited": 0,
				"edges": 0,
				"peak_states": 0,
				"peak_index": index,
				"growth": 0,
				"growth_index": null,
				"growth_op": null,
			}
		var row := scenes[scene]
		row["visited"] += cost.visited
		row["edges"] += cost.edges
		# 같은 수라면 탐색에서 먼저 발견한 명령을 남긴다.
		if cost.visited > row["peak_states"]:
			row["peak_states"] = cost.visited
			row["peak_index"] = index
		if cost.growth > row["growth"]:
			row["growth"] = cost.growth
			row["growth_index"] = index
			row["growth_op"] = cost.operation
	var rows: Array[Dictionary] = []
	rows.assign(scenes.values())
	rows.sort_custom(_larger_cost)
	return rows


func _larger_cost(a: Dictionary, b: Dictionary) -> bool:
	if a["visited"] != b["visited"]:
		return a["visited"] > b["visited"]
	if a["edges"] != b["edges"]:
		return a["edges"] > b["edges"]
	return a["scene"] < b["scene"]
