extends RefCounted

const Condition = preload("res://dialogue/condition.gd")


## 컴파일된 format 0 대본의 명령 하나를 실행한다. 입력 자료를 수정하지 않는다.
## 커서는 {scene, index}다. 성공 시 다음 커서, 상태, 단서 집합, 이벤트를 반환한다.
## 단서 집합은 획득한 ID만 키로 가진다. 파일 저장은 호출자가 맡는다.
## 카드획득은 이벤트만 반환한다. 선조회가 끝나고 실제 명령을 소비할 때 보드에 반영한다.
## 선택·플레이 대기 때는 같은 커서를, 엔딩 때는 null을 돌려준다.
## 선택은 options의 글 키, 플레이는 값의 모듈·인자를 내고 각각 글 키·결과 묶음을 받는다.
## 분기 이벤트의 index는 간선 순번이다. 실패 시 현재 커서와 상태, 오류 원인을 반환한다.
## 복귀점 이벤트는 다음 대기 커서와 선언 ID를 전달한다. 사본 확정은 호출자가 맡는다.
## checkpoints는 경로별 ID → 대기점 사본(cursor, state)이다. 새 게임은 null과 빈 맵으로 시작한다.
## 강제회귀는 대기 명령을 실행하지 않고 돌아갈 커서·상태·current_checkpoint를 반환한다.
## 호출자는 회귀 직전의 checkpoints를 그대로 유지하고 선택지·표시·이력을 복원한다.
static func step(
	program: Dictionary,
	cursor: Variant,
	state: Dictionary,
	response: Variant = null,
	clues: Dictionary = {},
	current_checkpoint: Variant = null,
	checkpoints: Dictionary = {}
) -> Dictionary:
	if not cursor is Dictionary:
		return _failure(cursor, state, "잘못된 커서입니다.")
	var scene: Variant = cursor.get("scene")
	var index: Variant = cursor.get("index")
	var scenes: Dictionary = program["scenes"]
	if not scene is String or not scenes.has(scene):
		return _failure(cursor, state, "커서가 존재하지 않는 장면을 가리킵니다.")
	var commands: Array = scenes[scene]
	if not Condition.is_script_integer(index) or index < 0 or index >= commands.size():
		return _failure(cursor, state, "커서의 명령 인덱스가 장면 범위를 벗어났습니다.")

	var command: Dictionary = commands[int(index)]
	var op: String = command["op"]
	var value: Variant = command.get("값")
	var next_index := int(index) + 1
	var destination: Variant = null
	var event: Variant = null
	var changes: Dictionary = {}
	var additions: Dictionary = {}
	var add := false
	var acquired := ""
	if response != null and op != "선택" and op != "플레이":
		return _failure(cursor, state, "선택 또는 플레이 명령에서만 응답을 받을 수 있습니다.")
	var definitions: Dictionary = program.get("clues", {})
	match op:
		"대사", "배경", "음악", "효과음", "등장", "퇴장", "무대 연출":
			event = command.duplicate(true)
		"설정", "더함":
			changes = value
			add = op == "더함"
		"카드획득":
			var cards: Variant = program.get("cards")
			if not value is String or not cards is Dictionary or not cards.has(value):
				return _failure(cursor, state, "선언되지 않은 카드입니다: %s" % str(value))
			event = command.duplicate(true)
		"단서획득":
			if not value is String or not definitions.has(value):
				return _failure(cursor, state, "선언되지 않은 전역 단서입니다: %s" % str(value))
			acquired = value
		"복귀점":
			if (
				not value is String
				or value.is_empty()
				or not _is_checkpoint_wait(commands, next_index)
			):
				return _failure(cursor, state, "복귀점에는 ID와 바로 뒤 대사 또는 선택이 필요합니다.")
			event = command.duplicate(true)
		"강제회귀":
			return _regress(program, cursor, state, value, clues, current_checkpoint, checkpoints)
		"이동":
			destination = value
		"분기":
			var context := _condition_state(state, definitions, clues)
			for branch_index in range(value.size()):
				var branch: Dictionary = value[branch_index]
				if branch.has("조건"):
					var matches: Variant = Condition.evaluate(branch["조건"], context)
					if not matches is bool:
						return _failure(cursor, state, "분기 항목 %d의 조건을 평가할 수 없습니다." % branch_index)
					if not matches:
						continue
				destination = branch["이동"]
				event = {"op": op, "index": branch_index}
				break
			if destination == null:
				return _failure(cursor, state, "분기의 기본 목적지가 없습니다.")
		"선택":
			var context := _condition_state(state, definitions, clues)
			var visible: Dictionary = {}
			for option: Dictionary in value:
				if option.has("조건"):
					var matches: Variant = Condition.evaluate(option["조건"], context)
					if not matches is bool:
						return _failure(cursor, state, "선택지 %s의 조건을 평가할 수 없습니다." % option["글"])
					if not matches:
						continue
				visible[option["글"]] = option
			if visible.is_empty():
				return _failure(cursor, state, "보이는 선택지가 없습니다.")
			if response == null:
				return _success(
					{"scene": scene, "index": int(index)},
					state.duplicate(),
					{"op": op, "options": visible.keys()},
					clues.duplicate()
				)
			if not response is String or not visible.has(response):
				return _failure(cursor, state, "보이는 목록에 없는 선택 응답입니다: %s" % str(response))
			var selected: Dictionary = visible[response]
			add = selected.has("더함")
			changes = selected.get("더함" if add else "설정", {})
			destination = selected.get("이동")
		"플레이":
			var module_id: String = value["모듈"]
			var modules: Dictionary = program.get("modules", {})
			if not modules.has(module_id):
				return _failure(cursor, state, "등록되지 않은 플레이 모듈입니다: %s" % module_id)
			var module: Dictionary = modules[module_id]
			var rows: Variant = module.get("결과")
			if not rows is Array or rows.is_empty():
				return _failure(cursor, state, "플레이 모듈 %s에 선언된 결과 목록이 없습니다." % module_id)
			if response == null:
				if rows.any(func(row: Variant) -> bool: return not row is Dictionary):
					return _failure(cursor, state, "플레이 모듈 %s의 결과 행이 묶음이 아닙니다." % module_id)
				var args: Dictionary = value["인자"].duplicate(true)
				var arg_types: Dictionary = module["인자형"]
				# Godot JSON은 정수 리터럴도 float로 읽는다. 씬에는 선언된 타입으로 전달한다.
				for id: String in arg_types:
					if arg_types[id] != "정수":
						continue
					var number: Variant = args.get(id)
					if not Condition.is_script_integer(number):
						return _failure(
							cursor, state, "플레이 모듈 %s의 인자 %s는 32비트 정수여야 합니다." % [module_id, id]
						)
					args[id] = int(number)
				event = {"op": op, "값": {"모듈": module_id, "인자": args}}
				return _success(cursor.duplicate(), state.duplicate(), event, clues.duplicate())
			if not _is_declared_result(rows, response):
				return _failure(cursor, state, "플레이 모듈 %s에 선언되지 않은 결과 묶음입니다." % module_id)
			# 컴파일러가 받기 대상을 서로 다르게 검사한다. 두 목록 모두 적용돼야 커밋한다.
			var bindings: Dictionary = value["받기"]
			for field: String in bindings:
				var binding: Dictionary = bindings[field]
				if binding.has("설정"):
					changes[binding["설정"]] = response[field]
				else:
					additions[binding["더함"]] = response[field]
		"엔딩":
			return _success(null, state.duplicate(), command.duplicate(true), clues.duplicate())
		_:
			return _failure(cursor, state, "알 수 없는 명령입니다: %s" % op)

	if destination != null:
		if not scenes.has(destination) or scenes[destination].is_empty():
			return _failure(cursor, state, "이동할 장면에 명령이 없습니다: %s" % str(destination))
		scene = destination
		next_index = 0
	elif next_index >= commands.size():
		return _failure(cursor, state, "다음 명령이 없어 장면 끝으로 추락했습니다.")

	var next_state := state.duplicate()
	if not changes.is_empty():
		var error := _apply_changes(program["variables"], next_state, changes, add)
		if not error.is_empty():
			return _failure(cursor, state, error)
	if not additions.is_empty():
		var error := _apply_changes(program["variables"], next_state, additions, true)
		if not error.is_empty():
			return _failure(cursor, state, error)
	var next_clues := clues.duplicate()
	if not acquired.is_empty():
		next_clues[acquired] = true
	return _success({"scene": scene, "index": next_index}, next_state, event, next_clues)


static func _regress(
	program: Dictionary,
	cursor: Dictionary,
	state: Dictionary,
	value: Variant,
	clues: Dictionary,
	current_checkpoint: Variant,
	checkpoints: Dictionary
) -> Dictionary:
	var location := "%s:%d 강제회귀" % [cursor["scene"], int(cursor["index"]) + 1]
	if not value is Dictionary or not value.get("구간") is String or not value.get("과거") is bool:
		return _failure(cursor, state, location + "의 구간 또는 과거 값이 잘못되었습니다.")
	var target: String = value["구간"]
	if typeof(current_checkpoint) not in [TYPE_NIL, TYPE_STRING]:
		return _failure(
			cursor, state, "%s (대상 %s): 현재 구간 ID는 문자열 또는 null이어야 합니다." % [location, target]
		)
	var context := "%s (현재 %s, 대상 %s): " % [location, str(current_checkpoint), target]
	if not value["과거"] and (not current_checkpoint is String or current_checkpoint != target):
		return _failure(cursor, state, context + "기본형은 현재 구간으로만 돌아갈 수 있습니다.")
	if not checkpoints.has(target):
		return _failure(cursor, state, context + "이 경로에서 지난 복귀점 사본이 없습니다.")
	var point: Variant = checkpoints[target]
	if (
		not point is Dictionary
		or not point.get("cursor") is Dictionary
		or not point.get("state") is Dictionary
	):
		return _failure(cursor, state, context + "복귀점 사본에 대기 커서 또는 일반 상태가 없습니다.")
	var landing: Dictionary = point["cursor"]
	if not _matches_checkpoint(program["scenes"], landing, target):
		return _failure(cursor, state, context + "사본의 커서가 대상 복귀점의 대기 위치가 아닙니다.")
	var restored: Dictionary = point["state"].duplicate()
	var variables: Dictionary = program.get("variables", {})
	for id: String in variables:
		if variables[id].get("범위") == "회차":
			if not state.has(id):
				return _failure(cursor, state, context + "회귀 직전 회차 상태가 없습니다. (%s)" % id)
			restored[id] = state[id]
	var result := _success(
		landing.duplicate(), restored, {"op": "강제회귀", "값": value.duplicate()}, clues.duplicate()
	)
	result["current_checkpoint"] = target
	return result


static func _matches_checkpoint(scenes: Dictionary, cursor: Dictionary, id: String) -> bool:
	var scene: Variant = cursor.get("scene")
	var index: Variant = cursor.get("index")
	if not scene is String or not scenes.has(scene) or not Condition.is_script_integer(index):
		return false
	var commands: Array = scenes[scene]
	if not _is_checkpoint_wait(commands, int(index)):
		return false
	var declaration: Dictionary = commands[int(index) - 1]
	return declaration["op"] == "복귀점" and declaration.get("값") == id


static func _is_checkpoint_wait(commands: Array, index: int) -> bool:
	return index > 0 and index < commands.size() and commands[index]["op"] in ["대사", "선택"]


static func _condition_state(
	state: Dictionary, definitions: Dictionary, clues: Dictionary
) -> Dictionary:
	if definitions.is_empty():
		return state
	var context := state.duplicate()
	for id: String in definitions:
		context["단서." + id] = clues.has(id)
	return context


static func _is_declared_result(rows: Array, response: Variant) -> bool:
	if not response is Dictionary:
		return false
	for row: Variant in rows:
		if row is Dictionary and _matches_result(row, response):
			return true
	return false


static func _matches_result(row: Dictionary, response: Dictionary) -> bool:
	if row.size() != response.size():
		return false
	for field: String in row:
		if not response.has(field):
			return false
		var expected: Variant = row[field]
		var actual: Variant = response[field]
		if Condition.is_script_integer(expected):
			if not Condition.is_script_integer(actual) or int(expected) != int(actual):
				return false
		elif not (expected is String or expected is bool) or not is_same(expected, actual):
			return false
	return true


static func _apply_changes(
	variables: Dictionary, state: Dictionary, changes: Dictionary, add: bool
) -> String:
	for id: String in changes:
		if not variables.has(id):
			return "선언되지 않은 상태입니다: %s" % id
		var definition: Dictionary = variables[id]
		var value: Variant = changes[id]
		if definition["타입"] == "논리":
			if add or not value is bool:
				return "논리 상태에는 논리값만 설정할 수 있습니다: %s" % id
		elif definition["타입"] == "문자열열거":
			if add or not value is String or value not in definition["허용값"]:
				return "문자열열거 상태에는 허용된 값만 설정할 수 있습니다: %s" % id
		else:
			if not Condition.is_script_integer(value):
				return "정수 상태에 정수가 아닌 값을 적용할 수 없습니다: %s" % id
			value = int(value)
			if add:
				var previous: Variant = state.get(id)
				if not Condition.is_script_integer(previous):
					return "더함에 필요한 현재 정수 상태가 없습니다: %s" % id
				value += int(previous)
			if value < definition["최소"] or value > definition["최대"]:
				return (
					"상태 %s의 결과 %s이(가) 범위 [%s, %s]를 벗어났습니다."
					% [
						id,
						value,
						definition["최소"],
						definition["최대"],
					]
				)
		state[id] = value
	return ""


static func _success(
	cursor: Variant, state: Dictionary, event: Variant, clues: Dictionary
) -> Dictionary:
	return {"ok": true, "cursor": cursor, "state": state, "event": event, "clues": clues}


static func _failure(cursor: Variant, state: Dictionary, error: String) -> Dictionary:
	var location: Variant = cursor.duplicate() if cursor is Dictionary else cursor
	return {"ok": false, "cursor": location, "state": state.duplicate(), "error": error}
