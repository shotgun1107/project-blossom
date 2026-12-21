extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Source = preload("res://scenes/dialogue/program_source.gd")
const PREFIX := "제0장_회색비둘기_"
const DROWNED := "회색비둘기첫익사"

const DEATHS := "제0장.회색비둘기사망"

var program: Dictionary
var visited := {}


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
				var error := _play(path, intro == "인사")
				if not error.is_empty():
					push_error(str(path) + " · " + error)
					quit(1)
					return
	for scene: String in program["scenes"]:
		if scene.begins_with(PREFIX) and not visited.has(scene):
			push_error("미방문 장면 " + scene)
			quit(1)
			return
	print("회색비둘기 완주 · %d장면" % visited.size())
	quit()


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
	var times: Array[String] = []
	for step in range(3000):
		visited[cursor["scene"]] = true
		var result := Runner.step(program, cursor, state, null, clues, current, points)
		var event: Variant = result.get("event")
		if event != null:
			match event["op"]:
				"대사":
					if event["글"] in [PREFIX + "십사분_183", PREFIX + "우물_251", PREFIX + "건너기_484"]:
						times.append(event["글"])
				"복귀점":
					current = event["값"]
					points[current] = {"cursor": result["cursor"], "state": result["state"]}
				"강제회귀":
					if (
						current != "회색비둘기1514"
						or result["cursor"] != points[current]["cursor"]
						or points[current]["state"][DEATHS] != 0
						or result["state"][DEATHS] != 1
						or not result["clues"].has(DROWNED)
					):
						return "첫 익사 복귀점 또는 단서 불일치"
					returns += 1
				"선택":
					if choice >= path.size():
						return "예상 밖 선택 " + str(event["options"])
					var key: String = PREFIX + "선택_" + path[choice]
					result = Runner.step(program, cursor, state, key, clues, current, points)
					choice += 1
				"엔딩":
					var expected := [PREFIX + "십사분_183", PREFIX + "우물_251"]
					expected.append(PREFIX + "십사분_183")
					expected.append(PREFIX + "건너기_484")
					if times != expected or returns != 1:
						return "사망·회귀·생환 순서 오류 " + str(times)
					return "" if choice == path.size() and event["값"] == "제0장" else "엔딩 불일치"
		if not result["ok"]:
			return result["error"]
		cursor = result["cursor"]
		state = result["state"]
		clues = result["clues"]
	return "완주 한도 초과"
