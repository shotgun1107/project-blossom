extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Source = preload("res://scenes/dialogue/program_source.gd")
const PREFIX := "제0장_마지막근무_"
# 원고 행 순서. 726~727행은 516행을 골랐을 때만 열린다.
const BUTTONS := [
	[61],
	[98, 99],
	[132, 133],
	[144, 145],
	[159],
	[262],
	[293, 294, 295],
	[319],
	[392, 393],
	[414, 415],
	[500],
	[515, 516],
	[521, 522],
	[559, 560],
	[599],
	[600],
	[631, 632],
	[699, 700],
	[726, 727],
	[758, 759, 760],
	[834, 835],
	[960, 961],
]
# 뒤에서 다시 쓰는 선택은 실행기 상태와 별도로 기억한다.
const DELAYED := [98, 132, 144, 293, 515, 726, 758]

var _program: Dictionary
var _suffixes: Dictionary = {}
var _seen: Dictionary = {}


func _initialize() -> void:
	var data := Source.new().read("res://generated/dialogue/program.json")
	if data.has("error"):
		push_error(data["error"])
		quit(1)
		return
	_program = data["program"]
	var state := {}
	for id: String in _program["variables"]:
		state[id] = _program["variables"][id]["기본값"]
	state["제0장.맑은소리마침"] = true
	state["제0장.그믐밤마침"] = true
	var entry := Runner.step(_program, {"scene": "제0장_일상완료", "index": 0}, state)
	if not entry["ok"] or entry["cursor"] != {"scene": PREFIX + "시작", "index": 0}:
		push_error("일상완료에서 마지막 근무 시작으로 연결되지 않습니다.")
		quit(1)
		return
	var count := _play(entry["cursor"], entry["state"], 0, {})
	# 이지선다 11회, 상함 3가지, 잘린 금 3가지(넷째/즉시 수정/나중 수정), 예상 3가지.
	if count != 2048 * 3 * 3 * 3:
		push_error("마지막 근무 완주 경로 수 오류 · %d" % count)
		quit(1)
		return
	for scene: String in _program["scenes"]:
		if scene.begins_with(PREFIX) and not _seen.has(scene):
			push_error("들르지 않은 장면 · " + scene)
			quit(1)
			return
	print("마지막 근무 · %d경로 완주 · %d장면" % [count, _seen.size()])
	quit()


func _play(cursor: Dictionary, state: Dictionary, index: int, answers: Dictionary) -> int:
	var last_line := ""
	for step in range(1000):
		var scene: String = cursor["scene"]
		if scene == "제0장_회색비둘기_시작":
			var complete: bool = (
				index == BUTTONS.size()
				and last_line == PREFIX + "모퉁이_975_2"
				and cursor["index"] == 0
			)
			if not complete:
				push_error("종막 진입 오류 · %s · %s" % [last_line, cursor])
			return int(complete)
		_seen[scene] = true
		var result := Runner.step(_program, cursor, state)
		if not result["ok"]:
			push_error(result["error"])
			return 0
		var event: Variant = result["event"]
		if event != null:
			match event["op"]:
				"대사":
					last_line = event["글"]
				"선택":
					return _choose(cursor, state, index, answers, event["options"])
				"분기":
					var target: String = result["cursor"]["scene"]
					if target != PREFIX + _expected(scene.trim_prefix(PREFIX), answers):
						push_error("분기 오류 · %s → %s · %s" % [scene, target, answers])
						return 0
				"엔딩":
					push_error("종막 진입 전 엔딩 · %s · %s" % [last_line, event])
					return 0
		cursor = result["cursor"]
		state = result["state"]
	push_error("진행 한도 초과")
	return 0


func _choose(
	cursor: Dictionary, state: Dictionary, index: int, answers: Dictionary, options: Array
) -> int:
	if index == 18 and answers[515] == 515:
		index += 1
	var expected: Array[String] = []
	if index < BUTTONS.size():
		for row: int in BUTTONS[index]:
			expected.append(PREFIX + "선택_%03d" % row)
	if options != expected or options.is_empty():
		push_error("선택 순서 오류 · %s · 기대 %s" % [options, expected])
		return 0

	# 같은 선택점에 같은 상태와 기록으로 합류한 경우 이미 검증한 나머지 경로 수를 쓴다.
	var key := [cursor, state, index, answers]
	if _suffixes.has(key):
		return _suffixes[key]
	var count := 0
	for i in options.size():
		var result := Runner.step(_program, cursor, state, options[i])
		if not result["ok"]:
			push_error(result["error"])
			return 0
		var next := answers.duplicate()
		var first: int = BUTTONS[index][0]
		if first in DELAYED:
			next[first] = BUTTONS[index][i]
		count += _play(result["cursor"], result["state"], index + 1, next)
	_suffixes[key] = count
	return count


func _expected(scene: String, answers: Dictionary) -> String:
	var target := ""
	match scene:
		"두시기록":
			target = "별약기록" if answers[132] == 132 else "봉인기록"
		"실측확인":
			target = "실측기록" if answers[144] == 144 else "남은시각"
		"포장지":
			target = "탁본대조" if answers[144] == 144 else "재개봉"
		"검수장부":
			target = "서명" if answers[132] == 132 else "뒤늦은대조"
		"귀착예정":
			target = ["반출정정", "복구확인", "보류해소"][answers[293] - 293]
		"십이분":
			target = "넷째대조" if answers[515] == 515 else "다섯째대기"
		"이의통고":
			target = "다섯째관찰" if answers[515] == 515 else "수첩수정"
		"여섯걸음":
			target = "예상일치" if answers[758] == 758 else "예상밖"
		"수정확인":
			target = "뒤늦은수정" if answers.get(726) == 727 else "열다섯초"
		"밤열시":
			target = "미정산" if answers[98] == 98 else "덤"
	return target
