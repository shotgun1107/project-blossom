extends RefCounted

const Condition = preload("res://dialogue/condition.gd")


## 컴파일된 format 0 대본의 명령 하나를 실행한다. 입력 자료를 수정하지 않는다.
## 커서는 {scene, index}다. 성공 시 다음 커서, 상태, 단서 집합, 이벤트를 반환한다.
## 단서 집합은 획득한 ID만 키로 가진다. 파일 저장은 호출자가 맡는다.
## 선택 대기 때는 같은 커서를, 엔딩 때는 null을 돌려준다.
## 이벤트는 대본의 op를 사용한다. 선택은 options에 글 키, 분기는 index에 간선 순번을 담는다.
## 실패 시 현재 커서와 상태, 오류 원인을 반환한다.
static func step(
	program: Dictionary,
	cursor: Variant,
	state: Dictionary,
	choice_key: Variant = null,
	clues: Dictionary = {}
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
	var add := false
	var acquired := ""
	if choice_key != null and op != "선택":
		return _failure(cursor, state, "선택 명령에서만 선택 응답을 받을 수 있습니다.")
	var definitions: Dictionary = program.get("clues", {})
	match op:
		"대사", "배경", "음악", "효과음", "등장", "퇴장", "무대 연출":
			event = command.duplicate(true)
		"설정", "더함":
			changes = value
			add = op == "더함"
		"단서획득":
			if not value is String or not definitions.has(value):
				return _failure(cursor, state, "선언되지 않은 전역 단서입니다: %s" % str(value))
			acquired = value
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
			if choice_key == null:
				return _success(
					{"scene": scene, "index": int(index)},
					state.duplicate(),
					{"op": op, "options": visible.keys()},
					clues.duplicate()
				)
			if not choice_key is String or not visible.has(choice_key):
				return _failure(cursor, state, "보이는 목록에 없는 선택 응답입니다: %s" % str(choice_key))
			var selected: Dictionary = visible[choice_key]
			add = selected.has("더함")
			changes = selected.get("더함" if add else "설정", {})
			destination = selected.get("이동")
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
	var next_clues := clues.duplicate()
	if not acquired.is_empty():
		next_clues[acquired] = true
	return _success({"scene": scene, "index": next_index}, next_state, event, next_clues)


static func _condition_state(
	state: Dictionary, definitions: Dictionary, clues: Dictionary
) -> Dictionary:
	if definitions.is_empty():
		return state
	var context := state.duplicate()
	for id: String in definitions:
		context["단서." + id] = clues.has(id)
	return context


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
