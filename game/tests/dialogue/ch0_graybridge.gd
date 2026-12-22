extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Source = preload("res://scenes/dialogue/program_source.gd")
const PREFIX := "제0장_회색비둘기_"
const DROWNED := "회색비둘기첫익사"

const RUN := "제0장.회색비둘기"
const DEATHS := RUN + "사망"
const FAILURES := ["신호", "매듭", "쇠고리"]
const ROUTES := [["답신", "신호"], ["여분줄", "매듭"], ["마른자리", "붙잡기", "쇠고리"]]

var program: Dictionary
var visited := {}
var played := {}


func _initialize() -> void:
	var data := Source.new().read("res://generated/dialogue/program.json")
	if data.has("error"):
		push_error(data["error"])
		quit(1)
		return
	program = data["program"]
	for intro: String in ["물살", "책자", "인사"]:
		for reply: String in ["만조", "되묻기"]:
			for bridge: String in ["제도판", "서류철", "맨손"]:
				var path := [intro]
				if reply == "만조":
					path.append_array(["딱따기", "굴대", "찻잔"])
				path.append_array(["대장", reply])
				if reply == "되묻기":
					path.append_array(["손등불", "돌보", "흰줄"])
				path.append_array(["채비", bridge])
				path.append_array(["종잇조각", "가리기", "고정", "검지", "정질"])
				path.append_array(["답신", "물러나기", "붙잡기", "놓기"])
				var error := _play(path, intro == "인사")
				if not error.is_empty():
					push_error(str(path) + " · " + error)
					quit(1)
					return
	for first in range(3):
		var path := ["인사", "대장", "되묻기", "채비", "제도판", "고정", "벌레", "장력"]
		for death in range(5):
			var reason := (first + death) % 3
			path.append_array(ROUTES[reason])
			if death == 0:
				path.append_array(["부탁", "건너뛰기", "재시험", "부표"])
			else:
				path.append_array(["숨고르기", "가설", "관찰" + FAILURES[reason]])
				path.append("바로가기" if death == 4 else "재선택")
		path.append("잎")
		var error := _play(path, first != 0)
		if not error.is_empty():
			push_error(str(path) + " · " + error)
			quit(1)
			return
	var release := ["책자", "대장", "만조", "채비", "서류철", "고정", "벌레", "부표", "여분줄", "풀기", "잎"]
	var release_error := _play(release, false)
	if not release_error.is_empty():
		push_error(release_error)
		quit(1)
		return
	var coverage_error := _check_coverage()
	if not coverage_error.is_empty():
		push_error(coverage_error)
		quit(1)
		return
	print("회색비둘기 완주 · %d장면 · 대사와 선택 %d개" % [visited.size(), played.size()])
	quit()


func _check_coverage() -> String:
	for scene: String in program["scenes"]:
		if not scene.begins_with(PREFIX):
			continue
		if not visited.has(scene):
			return "미방문 장면 " + scene
		for command: Dictionary in program["scenes"][scene]:
			if command["op"] == "대사" and not played.has(command["글"]):
				return "읽지 않은 대사 " + command["글"]
			if command["op"] == "선택":
				for option: Dictionary in command["값"]:
					if not played.has(option["글"]):
						return "누르지 않은 선택지 " + option["글"]
	return ""


func _play(path: Array, known: bool) -> String:
	var state := {}
	for id: String in program["variables"]:
		state[id] = program["variables"][id]["기본값"]
	var cursor := {"scene": PREFIX + "시작", "index": 0}
	var clues := {DROWNED: true} if known else {}
	var current: Variant = null
	var points := {}
	var choice := 0
	var returns := 0
	var failures: Array[String] = []
	var replies: Array[String] = []
	var times: Array[String] = []
	for step in range(3000):
		visited[cursor["scene"]] = true
		var scene: String = cursor["scene"].trim_prefix(PREFIX)
		if (
			cursor["index"] == 0
			and (scene in ["두번째", "세번째"] or scene.begins_with("표시") or scene.begins_with("감각"))
		):
			replies.append(scene)
		var result := Runner.step(program, cursor, state, null, clues, current, points)
		var event: Variant = result.get("event")
		if event != null:
			match event["op"]:
				"대사":
					played[event["글"]] = true
					if event["글"] in [PREFIX + "십사분_183", PREFIX + "우물_251", PREFIX + "건너기_484"]:
						times.append(event["글"])
				"복귀점":
					current = event["값"]
					points[current] = {"cursor": result["cursor"], "state": result["state"]}
				"강제회귀":
					var error := _check_return(result, current, points, failures)
					if not error.is_empty():
						return error
					returns += 1
				"선택":
					var error := _check_options(scene, event["options"], failures)
					if choice >= path.size() or not error.is_empty():
						return "예상 밖 선택 " + str(event["options"]) + error
					if path[choice] in FAILURES:
						failures.append(path[choice])
					var key: String = PREFIX + "선택_" + path[choice]
					result = Runner.step(program, cursor, state, key, clues, current, points)
					played[key] = true
					choice += 1
				"엔딩":
					if choice != path.size() or event["값"] != "제0장" or scene != "햇빛":
						return "엔딩 불일치"
					return _check_history(times, returns, failures, replies)
		if not result["ok"]:
			return result["error"]
		cursor = result["cursor"]
		state = result["state"]
		clues = result["clues"]
	return "완주 한도 초과"


func _check_return(
	result: Dictionary, current: Variant, points: Dictionary, failures: Array[String]
) -> String:
	if current != "회색비둘기1514" or result["cursor"] != points[current]["cursor"]:
		return "15:14 복귀점 불일치"
	var start: Dictionary = points[current]["state"]
	var restored: Dictionary = result["state"]
	if start[DEATHS] != 0 or start[RUN + "직전"] != "없음":
		return "새 게임의 사망 기록이 비어 있지 않음"
	if not result["clues"].has(DROWNED) or restored[DEATHS] != mini(5, failures.size() + 1):
		return "첫 익사 단서 또는 누적 횟수 오류"
	var cause: String = "없음" if failures.is_empty() else failures.back()
	if restored[RUN + "직전"] != cause:
		return "회귀 직전 실패 원인 불일치"
	for reason: String in FAILURES:
		var key := RUN + reason + "경험"
		if start[key] or restored[key] != failures.has(reason):
			return "회귀 전후 경험 오류 " + reason
	return ""


func _check_options(scene: String, options: Array, failures: Array[String]) -> String:
	if scene == "건너뛰기" and options.has(PREFIX + "선택_바로가기") != failures.has("쇠고리"):
		return "16:04 직행 조건 불일치"
	if scene == "가설":
		var expected := []
		for cause: String in FAILURES:
			if failures.has(cause):
				expected.append(PREFIX + "선택_관찰" + cause)
		if options != expected:
			return "관찰 대상 불일치"
	return ""


func _check_history(
	times: Array[String], returns: int, failures: Array[String], replies: Array[String]
) -> String:
	var expected := [PREFIX + "십사분_183", PREFIX + "우물_251"]
	expected.append(PREFIX + "십사분_183")
	expected.append(PREFIX + "건너기_484")
	for failure in failures:
		expected.append(PREFIX + "십사분_183")
	if times != expected or returns != 1 + failures.size():
		return "사망·회귀·생환 순서 오류 " + str(times)
	var answers := []
	for i in range(failures.size()):
		match i:
			0:
				answers.append("두번째")
			1:
				answers.append("세번째")
			2:
				answers.append("표시" + failures[i])
			_:
				answers.append("감각" + failures[i])
	return "" if answers == replies else "누적 죽음 응답 오류 " + str(replies)
