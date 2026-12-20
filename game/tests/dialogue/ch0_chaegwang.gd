extends SceneTree

const Runner = preload("res://dialogue/runner.gd")
const Source = preload("res://scenes/dialogue/program_source.gd")
const START := "제0장_채광소_시작"
const DAILY := "제0장_일상선택"
const SOUND := "제0장_선택_맑은소리"
const NIGHT := "제0장_선택_그믐밤"
const SOUND_DONE := "제0장.맑은소리마침"
const NIGHT_DONE := "제0장.그믐밤마침"
const NEXT := {
	SOUND: "제0장_맑은소리_시작",
	NIGHT: "제0장_그믐밤_시작",
	"": "제0장_마지막근무_시작",
}
const ACTION := "제0장_채광소_선택_"
const ACTIONS := [
	[ACTION + "문서열람"],
	[ACTION + "직접체험"],
	[ACTION + "현장분류"],
	[ACTION + "선택관찰", ACTION + "건너뛰기"],
	[ACTION + "머무르기"],
]

var _program: Dictionary


func _initialize() -> void:
	var source := Source.new().read("res://generated/dialogue/program.json")
	if source.has("error"):
		push_error(source.error)
		quit(1)
		return
	_program = source.program
	var defaults := {}
	for id: String in _program.variables:
		defaults[id] = _program.variables[id]["기본값"]
	if defaults.get(SOUND_DONE) != false or defaults.get(NIGHT_DONE) != false:
		push_error("일상 마침 상태의 초기값 오류")
		quit(1)
		return
	for skip: bool in [false, true]:
		for choice: String in [SOUND, NIGHT]:
			if not _follow(START, defaults, skip, [SOUND, NIGHT], choice):
				quit(1)
				return
	for done: String in [SOUND, NIGHT, "둘 다"]:
		var state := defaults.duplicate()
		state[SOUND_DONE] = done != NIGHT
		state[NIGHT_DONE] = done != SOUND
		var remaining := [SOUND, NIGHT]
		remaining.erase(done)
		if done == "둘 다":
			remaining.clear()
		if not _follow(DAILY, state, false, remaining, remaining[0] if remaining else ""):
			quit(1)
			return
	print("채광소 관찰·생략과 일상 선택 7경로 통과")
	quit()


func _follow(start: String, state: Dictionary, skip: bool, options: Array, choice: String) -> bool:
	var cursor := {"scene": start, "index": 0}
	var initial := state.duplicate()
	var target: String = NEXT[choice]
	var linked: bool = _program.scenes.has(target)
	var action := 0 if start == START else ACTIONS.size()
	var saw_garden := false
	var saw_exit := false
	var selected := false
	for step in range(512):
		var result := Runner.step(_program, cursor, state)
		if not result.ok:
			push_error(str(result))
			return false
		var event: Variant = result.event
		if event != null and event.op == "대사":
			saw_garden = saw_garden or event["글"] == "제0장_채광소_서술_195"
			saw_exit = saw_exit or event["글"] == "제0장_채광소_서술_237b"
		if event != null and event.op == "선택":
			var response := choice
			var expected := options
			if action < ACTIONS.size():
				expected = ACTIONS[action]
				response = expected.back() if skip else expected.front()
				action += 1
			elif not selected:
				selected = true
			else:
				break
			if event.options != expected:
				push_error("선택 불일치 %s · %s" % [cursor, event.options])
				return false
			result = Runner.step(_program, cursor, state, response)
			if not result.ok:
				push_error(str(result))
				return false
		var ending: bool = event != null and event.op == "엔딩"
		if ending or result.cursor.scene == target:
			if linked == ending or (ending and event["값"] != "제0장진행중"):
				break
			if start == START and (not saw_exit or saw_garden == skip):
				break
			if action != ACTIONS.size() or selected != (not options.is_empty()):
				break
			if result.state == initial:
				return true
			break
		cursor = result.cursor
		state = result.state
	push_error("채광소 경로 실패 %s · 생략 %s · 일상 %s" % [cursor, skip, choice])
	return false
