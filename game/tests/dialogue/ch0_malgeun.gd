extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Source = preload("res://scenes/dialogue/program_source.gd")
const PREFIX := "제0장_맑은소리_"
const DONE := "제0장.맑은소리마침"
const DAILY := "제0장_일상선택"
const MENU := "제0장_일상목록"
const COMPLETE := "제0장_일상완료"
const NIGHT_DONE := "제0장.그믐밤마침"
const SOUND := "제0장_선택_맑은소리"
const NIGHT := "제0장_선택_그믐밤"
const REQUIRED := ["배정서", "반납품", "달걀", "수조", "타진음"]


func _initialize() -> void:
	var data := Source.new().read("res://generated/dialogue/program.json")
	if data.has("error"):
		push_error(data["error"])
		quit(1)
		return
	if data["program"]["variables"].get(DONE, {}).get("기본값") != false:
		push_error("마침 상태는 꺼진 채 시작해야 합니다.")
		quit(1)
		return
	for observe: bool in [true, false]:
		var error := _play(data["program"], observe)
		if not error.is_empty():
			push_error("맑은 소리 · 송수관 관찰 %s · %s" % [observe, error])
			quit(1)
			return
	for order: Array in [[SOUND, NIGHT], [NIGHT, SOUND]]:
		var error := _play_both(data["program"], order)
		if not error.is_empty():
			push_error("일상 순서 %s · %s" % [order, error])
			quit(1)
			return
	print("맑은 소리 · 송수관 관찰과 건너뛰기, 두 일상 순서 모두 완주")
	quit()


func _play(program: Dictionary, observe: bool) -> String:
	var state := {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]

	var cursor := {"scene": DAILY, "index": 0}
	var entered := false
	var returned := false
	var lines: Array[String] = []
	var choices := 0
	var pipes := 0
	for step in range(500):
		if cursor["scene"] == DAILY and entered:
			returned = true
		var result := Runner.step(program, cursor, state)
		var event: Variant = result.get("event")
		if event != null and event["op"] == "대사":
			lines.append(event["글"])
			if cursor["scene"] == PREFIX + "송수관":
				pipes += 1
		elif event != null and event["op"] == "선택":
			var options: Array = event["options"]
			if not entered:
				result = _enter(program, cursor, state, options)
				entered = true
			elif returned:
				return _check_end(options, state[DONE], choices, pipes, observe, lines)
			elif options != _options(choices):
				return "예상 밖 선택 · %s" % str(options)
			else:
				var answer: String = options.back() if not observe else options.front()
				result = Runner.step(program, cursor, state, answer)
				choices += 1
		elif event != null and event["op"] == "엔딩":
			return "일상 선택으로 복귀하기 전에 끝났습니다."
		if not result["ok"]:
			return result["error"]
		state = result["state"]
		if state[DONE] and (lines.is_empty() or lines.back() != PREFIX + "광장_425"):
			return "광장 마지막 줄 전에 마침 상태가 켜졌습니다."
		cursor = result["cursor"]
	return "진행 한도 초과"


func _enter(
	program: Dictionary, cursor: Dictionary, state: Dictionary, options: Array
) -> Dictionary:
	if options != [SOUND, NIGHT]:
		return {"ok": false, "error": "일상 선택 오류 · %s" % str(options)}
	var result := Runner.step(program, cursor, state, SOUND)
	if not result["ok"] or result["cursor"] != {"scene": PREFIX + "시작", "index": 0}:
		return {"ok": false, "error": "맑은 소리 시작 장면에 진입하지 못했습니다."}
	return result


func _options(index: int) -> Array:
	if index < REQUIRED.size():
		return [PREFIX + "선택_" + REQUIRED[index]]
	return [PREFIX + "선택_송수관", PREFIX + "선택_건너뛰기"]


func _check_end(
	options: Array, done: bool, choices: int, pipes: int, observe: bool, lines: Array[String]
) -> String:
	if options != [NIGHT]:
		return "완주 뒤 그믐밤만 보여야 합니다 · %s" % str(options)
	if not done:
		return "마침 상태 오류"
	if choices != REQUIRED.size() + 1 or pipes != (10 if observe else 0):
		return "선택 또는 송수관 관찰 분량 오류"
	if lines.size() != 246 + pipes or lines.back() != PREFIX + "광장_425":
		return "광장 마지막 줄까지 진행하지 못했습니다."
	return ""


# 마침 상태를 미리 설정하지 않고 두 편 모두 마지막 대사까지 재생한다.
func _play_both(program: Dictionary, order: Array) -> String:
	var state := {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var cursor := {"scene": DAILY, "index": 0}
	var played := 0
	var finished: Array[String] = []
	for step in range(1200):
		if cursor["scene"] == COMPLETE:
			if played != 2 or finished != order or not state[DONE] or not state[NIGHT_DONE]:
				return "두 편을 끝내기 전에 일상완료에 도달했습니다."
			return ""
		var result := Runner.step(program, cursor, state)
		var event: Variant = result.get("event")
		if event != null and event["op"] == "대사":
			match event["글"]:
				"제0장_맑은소리_광장_425":
					finished.append(SOUND)
				"제0장_그믐밤_끝_688_2":
					finished.append(NIGHT)
		elif event != null and event["op"] == "선택":
			var options: Array = event["options"]
			var answer: String = options.front()
			if cursor["scene"] == MENU:
				var expected := [SOUND, NIGHT] if played == 0 else [order[1]]
				if played >= 2 or finished.size() != played or options != expected:
					return "일상 목록 오류 · %s" % str(options)
				answer = order[played]
				played += 1
			result = Runner.step(program, cursor, state, answer)
		elif event != null and event["op"] == "엔딩":
			return "일상완료에 도달하기 전에 끝났습니다."
		if not result["ok"]:
			return result["error"]
		state = result["state"]
		cursor = result["cursor"]
	return "두 일상 진행 한도 초과"
