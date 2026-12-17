extends RefCounted

const Format = preload("res://dialogue/format.gd")
const History = preload("res://dialogue/history.gd")
const Playback = preload("res://dialogue/playback.gd")
const SlotRestore = preload("res://scenes/dialogue/slot_restore.gd")
const Backlog = preload("res://scenes/dialogue/backlog.gd")
const Runner = preload("res://dialogue/runner.gd")
const Condition = preload("res://dialogue/condition.gd")
const CHOICE_QUESTIONS := {
	"시연갈림길": "갈림길에서 어디로 갈까요?",
	"시연기억길": "숨은 길에서 무엇을 할까요?",
	"시연덱선택": "어떤 덱으로 비무할까요?",
}
const OPPONENT_DECKS := {
	"시연소멸형": "소멸형",
	"시연연쇄형": "연쇄형",
	"시연누적형": "누적형",
}
const SHOWCASE_ENDS := ["시연_마침선택", "시연_기억길마침"]


static func choice_context(
	current: Dictionary, program: Dictionary, clues: Dictionary, translate: Callable
) -> Dictionary:
	var cursor: Dictionary = current.get("cursor", {})
	var scene: String = cursor.get("scene", "")
	var options: Array = current.get("event", {}).get("options", [])
	var question: String = CHOICE_QUESTIONS.get(scene, "어떻게 할까요?")
	var previous := ""
	if OPPONENT_DECKS.has(scene):
		question = "어떤 상대와 비무할까요?"
		# 덱마다 상대 선택 장면이 따로 있어 오래된 슬롯에서도 이름을 알 수 있다.
		previous = translate.call("고른 덱 · %s") % translate.call(OPPONENT_DECKS[scene])
	else:
		previous = _previous_choice_context(current, translate)
	var badges := {}
	if not options.is_empty():
		var command: Dictionary = program["scenes"][scene][int(cursor["index"])]
		var state_without_clues := Runner._condition_state(
			current["state"], program.get("clues", {}), {}
		)
		for option: Dictionary in command["값"]:
			var key: String = option["글"]
			if key not in options:
				continue
			if key in SHOWCASE_ENDS:
				badges[key] = translate.call("견본 종료")
			elif (
				not clues.is_empty()
				and option.has("조건")
				and Condition.evaluate(option["조건"], state_without_clues) == false
			):
				badges[key] = translate.call("단서로 열린 길")
	return {"question": translate.call(question), "previous": previous, "badges": badges}


static func _previous_choice_context(current: Dictionary, translate: Callable) -> String:
	var backlog: Array = current.get("backlog", [])
	var marks := Backlog.marks_from(current)
	for index in range(marks.size() - 1, -1, -1):
		var mark: Dictionary = marks[index]
		if mark["kind"] == "choice" and int(mark["row"]) == backlog.size():
			return translate.call("직전 선택 · %s") % mark["text"]
	if backlog.is_empty():
		return ""
	var line: Dictionary = backlog.back()
	return Format.render(translate.call(line["text_key"]), line["substitutions"])


## 대사 선조회와 분리한 실제 획득 적용 지점이다.
static func _acquire_card(view: Control, id: String) -> String:
	var result: Dictionary = view.board.acquire(id)
	return result.get("error", "")


static func step_to_wait(
	view: Control,
	cursor: Variant,
	state: Dictionary,
	choice_key: Variant = null,
	resume: Dictionary = {}
) -> Dictionary:
	var stage: Node = view.get_node("Stage")
	var dialogue: Node = view.get_node("Dialogue")
	var segment := Playback.Segment.new(view._program, cursor, state, choice_key, view._clues)
	var entering_scene: bool = (
		view._history.current.is_empty()
		if resume.is_empty()
		else resume["module"]["scene_autosave_pending"]
	)
	var source: Dictionary = view._history.current if resume.is_empty() else resume
	var backlog: Array = source.get("backlog", []).duplicate()
	var marks := Backlog.marks_from(source)
	if choice_key != null:
		var text: String = view.tr(choice_key)
		Backlog.add_mark(
			marks,
			backlog.size(),
			"choice",
			Format.render(text, Format.capture(text, view._program["characters"], view.tr))
		)
	var section: String = source.get("cursor", {}).get("scene", "")
	var context := History.checkpoint_context(source)
	var regress := SlotRestore.regress.bind(view._program, view._slot_store, context)
	var initial_stage: Dictionary = stage.snapshot()
	var pending: History = view._history
	var declaration := {}
	var error := ""
	while true:
		var result := segment.take_step(regress)
		if result.has("history"):
			var returned: History = result["history"]
			var previous_options: Array = result["previous_options"]
			for point: Dictionary in view._history.previous + [source]:
				if point.get("cursor") == returned.current["cursor"]:
					previous_options = point["event"].get("options", previous_options)
			view._history = result["history"]
			view._restore_current(true)
			dialogue.present_regression(
				returned.current["current_checkpoint"], view._clues, previous_options
			)
			return {"restored": true}
		if not result.get("ok", false):
			error = SlotRestore.wait_error(declaration, result["error"])
			break
		var next_clues: Dictionary = result["clues"]
		if next_clues != view._clues:
			# 쓰기를 재시도하는 동안 이 전이의 커서와 상태를 그대로 둔다.
			await view._save_clues_with_retry(next_clues)
			view._clues = next_clues
		var event: Variant = result["event"]
		if event != null:
			if event["op"] in ["대사", "선택", "엔딩", "플레이"]:
				var scene: String = result["from"]["scene"]
				if scene != section:
					Backlog.add_mark(marks, backlog.size(), "section", scene)
					section = scene
			match event["op"]:
				"대사", "선택", "엔딩":
					if event["op"] == "대사":
						prepare_line(event, view._program["characters"], view.tr)
						Backlog.before_line(marks, backlog)
					var next := SlotRestore.with_next(pending, context.duplicate(true))
					next.current["backlog"] = backlog
					next.arrive(
						result["from"], result["cursor"], result["state"], stage.snapshot(), event
					)
					next.current["backlog_marks"] = marks
					if not declaration.is_empty():
						error = SlotRestore.capture_checkpoint(view._slot_store, next, declaration)
						if not error.is_empty():
							break
					view._history = next
					if view.autosave_enabled and entering_scene and event["op"] != "엔딩":
						view._save_auto_slot()
					return {}
				"카드획득":
					error = _acquire_card(view, event["값"])
					if not error.is_empty():
						break
				"복귀점":
					declaration = result
				"플레이":
					view._history = pending
					var returned: Dictionary = await view._play_module(
						result, backlog, marks, resume, entering_scene
					)
					resume = {}
					if not returned.get("ok", false):
						return returned
					if returned.has("entry"):
						pending = SlotRestore.with_next(view._history, returned["entry"])
					segment = Playback.Segment.new(
						view._program, returned["cursor"], returned["state"], null, view._clues
					)
				"등장", "퇴장", "배경", "음악", "효과음", "무대 연출":
					var interrupted: Dictionary = await view._play_stage_change(event, segment)
					if not interrupted.is_empty():
						return interrupted
		# 이동·분기 뒤 연출이나 단서 재시도를 거쳐도 첫 입력 대기점에서만 저장한다.
		var next: Variant = result["cursor"]
		entering_scene = entering_scene or (next != null and next["index"] == 0)
	dialogue.stop_playback()
	stage.restore(view._history.current.get("stage", initial_stage), view._program["characters"])
	return {"error": error}


static func prepare_line(line: Dictionary, characters: Dictionary, translate: Callable) -> void:
	var actor: Variant = line["인물"]
	line["name_key"] = "" if actor == null else characters[actor]["이름"]
	if not line.has("substitutions"):
		var values := Format.capture(translate.call(line["글"]), characters, translate)
		if not values.is_empty():
			line["substitutions"] = values
