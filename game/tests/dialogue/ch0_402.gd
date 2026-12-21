extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const PREFIX := "제0장_402_"
const ACTIONS := ["감정서", "거리", "숟가락", "표준가표", "연재소설", "명세서", "진열장", "게시판"]
const OPTIONAL := ["거리", "진열장", "게시판"]
const ROUTE := [
	"시작",
	"감정서",
	"거리",
	"합류",
	"초벌",
	"숟가락",
	"표준가표",
	"그림자",
	"격벽",
	"연재소설",
	"정산",
	"명세서",
	"전당포",
	"진열장",
	"퇴근길",
	"게시판",
	"귀가"
]


func _initialize() -> void:
	var program: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://generated/dialogue/program.json")
	)
	for mask in range(1 << OPTIONAL.size()):
		var error := _play(program, mask)
		if not error.is_empty():
			push_error("402호 관찰 조합 %d · %s" % [mask, error])
			quit(1)
			return
	print("감정서 제402호 관찰 8가지 조합 완주")
	quit()


func _play(program: Dictionary, mask: int) -> String:
	var route := ROUTE.duplicate()
	for bit in OPTIONAL.size():
		if mask & (1 << bit):
			route.erase(OPTIONAL[bit])
	var state := {}
	for id: String in program["variables"]:
		var variable: Dictionary = program["variables"][id]
		var value: Variant = variable["기본값"]
		state[id] = int(value) if variable["타입"] == "정수" else value
	var cursor := {"scene": program["entry"], "index": 0}
	var visited: Array[String] = []
	var action := -1
	var last_line := ""
	var finished := false
	for _step in range(512):
		# 다음 편 연결 전에는 임시 엔딩, 연결 뒤에는 채광소 진입까지 확인한다.
		if cursor == {"scene": "제0장_채광소_시작", "index": 0}:
			finished = true
			break
		var result := Runner.step(program, cursor, state)
		if not result.ok:
			return result.error
		var event: Variant = result.event
		if event != null and event.op == "엔딩":
			if event["값"] != "제0장진행중":
				return "예상 밖 엔딩 · " + event["값"]
			finished = true
			break
		if event != null and event.op == "대사" and action >= 0:
			var scene: String = cursor.scene.trim_prefix(PREFIX)
			if visited.is_empty() or visited.back() != scene:
				visited.append(scene)
			last_line = event["글"]
		if event != null and event.op == "선택":
			var key := _choice(event.options, action, route)
			if key.is_empty():
				return "선택지 불일치 · " + str(event.options)
			result = Runner.step(program, cursor, state, key)
			if not result.ok:
				return result.error
			action += 1
		state = result.state
		cursor = result.cursor
	if (
		not finished
		or visited != route
		or action != ACTIONS.size()
		or last_line != PREFIX + "귀가_337_2"
	):
		return "경로 불일치 · %s · %s" % [visited, last_line]
	return ""


func _choice(options: Array, action: int, route: Array) -> String:
	if action == -1:
		return PREFIX + "입장" if options.front() == PREFIX + "입장" else ""
	if action >= ACTIONS.size():
		return ""
	var target: String = ACTIONS[action]
	var expected := [PREFIX + target + "선택"]
	if target in OPTIONAL:
		expected.append(PREFIX + target + "건너뛰기")
	if options != expected:
		return ""
	return expected[0] if target in route else expected[1]
