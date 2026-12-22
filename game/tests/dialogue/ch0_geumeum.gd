extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Source = preload("res://scenes/dialogue/program_source.gd")
const PREFIX := "제0장_그믐밤_"
const MENU := "제0장_일상선택"
const OTHER := "제0장_선택_맑은소리"
const NIGHT := "제0장_선택_그믐밤"
const DONE := "제0장.그믐밤마침"


func _initialize() -> void:
	var data := Source.new().read("res://generated/dialogue/program.json")
	if data.has("error"):
		push_error(data["error"])
		quit(1)
		return
	var program: Dictionary = data["program"]
	if program["variables"].get(DONE, {}).get("기본값") != false:
		push_error("그믐밤 마침 상태가 꺼져 있어야 합니다.")
		quit(1)
		return
	# 단추, 좌판, 꼬치, 장대 시도, 오렌지 각각 두 경우와 세 결말을 조합한다.
	for outcome: String in ["권고", "잔류", "소실"]:
		for mask in range(32):
			var error := _play(program, mask, outcome)
			if not error.is_empty():
				push_error("그믐밤 · %s · 조합 %d · %s" % [outcome, mask, error])
				quit(1)
				return
	print("그믐밤 · B-A, B-B, C 각 32경로 완주")
	quit()


func _choices(mask: int, outcome: String) -> Array:
	# 각 행은 누를 버튼과 화면에 표시될 버튼 순서다.
	var rows := [
		[0, "종달새"],
		[0 if mask & 1 else 1, "단추", "단추건너뛰기"],
		[0, "굴착"],
		[0 if mask & 2 else 1, "좌판", "좌판건너뛰기"],
		[0 if mask & 4 else 1, "구입", "지나친다"],
		[0, "끈"],
	]
	var route := 1 if outcome == "소실" else 0
	if mask & 8:
		rows.append([0, "장대", "사슬", "기록"])
		rows.append([route, "사슬", "기록"])
	else:
		rows.append([1 + route, "장대", "사슬", "기록"])
	if outcome != "소실":
		rows.append([0, "고리"])
		rows.append([0 if outcome == "권고" else 1, "권고", "잔류"])
	rows.append([0 if mask & 16 else 1, "받는다", "사양한다"])
	return rows


func _answer_menu(options: Array) -> String:
	return NIGHT if options == [OTHER, NIGHT] else ""


func _answer(rows: Array, actual: Array) -> String:
	if rows.is_empty():
		return ""
	var row: Array = rows.pop_front()
	var options: Array[String] = []
	for key: String in row.slice(1):
		options.append(PREFIX + "선택_" + key)
	if actual != options:
		return ""
	return options[row[0]]


func _play(program: Dictionary, mask: int, outcome: String) -> String:
	var state := {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var cursor := {"scene": MENU, "index": 0}
	var rows := _choices(mask, outcome)
	var scenes: Array[String] = []
	var last_line := ""
	for step in range(600):
		var result := Runner.step(program, cursor, state)
		if not result["ok"]:
			return result["error"]
		var event: Variant = result["event"]
		if event != null and event["op"] == "대사":
			var scene: String = cursor["scene"].trim_prefix(PREFIX)
			if scenes.is_empty() or scenes.back() != scene:
				scenes.append(scene)
			last_line = event["글"]
		elif event != null and event["op"] == "선택":
			if cursor["scene"] == "제0장_일상목록" and not scenes.is_empty():
				return _check_return(state, rows, event["options"], scenes, mask, outcome)
			var answer := (
				_answer_menu(event["options"])
				if cursor["scene"] == "제0장_일상목록"
				else _answer(rows, event["options"])
			)
			result = Runner.step(program, cursor, state, answer)
			if not result["ok"]:
				return "선택 목록 %s · %s" % [event["options"], result["error"]]
		elif event != null and event["op"] == "엔딩":
			return "목록 복귀 전 엔딩"
		state = result["state"]
		cursor = result["cursor"]
		if state[DONE] and last_line != PREFIX + "끝_688_2":
			return "귀로 마지막 문장 전에 마침 상태가 켜졌습니다."
	return "진행 한도 초과"


func _check_return(
	state: Dictionary,
	rows: Array,
	options: Array,
	scenes: Array[String],
	mask: int,
	outcome: String
) -> String:
	if not state[DONE] or not rows.is_empty() or options != [OTHER]:
		return "마침 후 목록 오류 · " + str(options)
	return _check_scenes(scenes, mask, outcome)


func _check_scenes(scenes: Array[String], mask: int, outcome: String) -> String:
	var expected := [
		"시작",
		"조합",
		"종달새",
		"평탄공",
		"감정" if mask & 1 else "사양",
		"품삯",
		"굴착",
		"최종회차",
		"그믐장",
		"오딜" if mask & 2 else "통과",
		"꼬치",
		"구입" if mask & 4 else "허기",
		"혼인",
	]
	if mask & 1:
		expected.append("닻")
	expected.append_array(["잔치", "끈", "새벽"])
	if mask & 8:
		expected.append("제지")
	if outcome == "소실":
		(
			expected
			. append_array(
				[
					"내려놓은장대" if mask & 8 else "장대외면",
					"정황",
					"제지기록" if mask & 8 else "판단기록",
					"조기복토",
					"소실",
				]
			)
		)
	else:
		expected.append_array(["사슬", "고리", "복토"])
		if outcome == "권고":
			(
				expected
				. append_array(
					[
						"인계",
						"소견" if mask & 2 else "감정가",
						"권고",
						"수리" if mask & 2 else "제작자",
						"운송",
					]
				)
			)
		else:
			expected.append("한줄")
	expected.append_array(["기적", "오렌지" if mask & 16 else "거절", "질문", "답" + outcome, "귀로"])
	if mask & 4:
		expected.append("꼬치값")
	(
		expected
		. append_array(
			[
				"엄지",
				"셈" + outcome + ("이틀반" if mask & 4 else "사흘"),
				"여운" + outcome,
				"끝",
			]
		)
	)
	if scenes != expected:
		return "장면 순서 불일치 · %s (기대 %s)" % [scenes, expected]
	return ""
