extends SceneTree

const Duel = preload("res://scenes/dialogue/modules/duel/duel.gd")
const Rules = preload("res://scenes/dialogue/modules/duel/duel_rules.gd")
const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const DECK_IDS := [3, 2, 4]
const OPPONENT_IDS := [1, 3]

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_rules()
	var data := View.SlotRestore.read_program(View.PROGRAM_PATH)
	if not _check(not data.has("error"), "시연 대본을 읽는다"):
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var parent := (
		ProjectSettings.globalize_path("res://../build/tmp") if args.is_empty() else args[0]
	)
	var folder := parent.path_join("deck-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	data.program.entry = "시연덱선택"
	for opponent in OPPONENT_IDS:
		var openers := {}
		for deck in DECK_IDS:
			var rules := Rules.new(deck, opponent)
			var stats := {"random": 0.0, "greedy": 0.0, "turns": 0, "hp": 0, "best": []}
			_explore(rules, 1.0, 1.0, stats)
			_check(stats.random > 0.0 and stats.random < 1.0, "각 덱·상대에서 두 결과가 가능하다")
			if stats.best.is_empty():
				continue
			for path: Array in stats.best:
				var first: String = path[0]["초식"]
				if opponent == 1:
					_check(openers.get(first, deck) == deck, "정공형 상대의 최적 첫 초식이 서로 다르다")
					openers[first] = deck
			print("DUEL ", JSON.stringify({"deck": deck, "opponent": opponent, "stats": stats}))
			await _play(data, folder, deck, opponent, stats.best.front())
	if DirAccess.dir_exists_absolute(folder):
		_check(DirAccess.remove_absolute(folder.path_join("1.json")) == OK, "시험 슬롯 정리")
		_check(DirAccess.remove_absolute(folder) == OK, "시험 경로 정리")
	if not _failed:
		print("비무 세 덱·두 상대의 대전 및 저장 재현 통과")
	quit(1 if _failed else 0)


func _check_rules() -> void:
	var burst := Rules.new(3)
	burst.resolve("일섬", "집중", 0)
	_check(burst.rival == 5 and burst.hand[0] == ["막기", "되치기"], "일섬은 한 번 쓰면 사라진다")
	var tampered := burst.snapshot()
	tampered["기록"].append({"초식": "일섬", "심법": "호신", "보정": 1})
	tampered["다음합"] = 3
	_check(not Rules.new(3).replay(tampered), "사라진 초식을 다시 쓴 기록은 거절한다")
	var chain := Rules.new(2)
	chain.resolve("흘림", "집중", 0)
	var broken := Rules.new(2)
	broken.resolve("찌름", "집중", 0)
	_check(
		(
			chain.effect("되치기", "연환").x == 4
			and broken.effect("되치기", "연환").x == 2
			and chain.effect("찌름", "연환").x == 3
		),
		"흘림 직후 되치기와 연환을 함께 낼 때만 강화한다"
	)
	var growth := Rules.new(4)
	for i in 3:
		_check(growth.effect("찌름", "기세").x == 3 + i, "기세는 지난 합 수만큼 강화된다")
		# 찌름과 기세를 손에 남겨 같은 조합으로 비교한다.
		growth.resolve(
			growth.hand[0][1], growth.hand[1][0 if i == 0 else 1], 1 if growth.heavy() else 0
		)
	_check(Rules.new(3, 3).heavy() and not Rules.new(3, 1).heavy(), "속공형만 첫 합에 강공을 예고한다")


# 쳐내기를 끄고 네 조합을 모두 진행한다. 매 합의 선택 확률을 곱해 조기 종료도 반영한다.
func _explore(state: Rules, random: float, greedy: float, stats: Dictionary) -> void:
	if not state.result().is_empty():
		if state.result() == "승리":
			stats.random += random
			stats.greedy += greedy
			_record_win(state, stats)
		return
	var next: Array[Rules] = []
	var scores: Array[int] = []
	for move: String in state.hand[0].slice(0, 2):
		for mind: String in state.hand[1].slice(0, 2):
			var child := Rules.new(state.deck, state.opponent)
			if not _check(child.replay(state.snapshot()), "진행 중 기록을 재생한다"):
				return
			child.resolve(move, mind, 1 if child.heavy() else 0)
			next.append(child)
			scores.append((state.rival - child.rival) - (state.health - child.health))
	var best: int = scores.max()
	for i in next.size():
		var weight := greedy / scores.count(best) if scores[i] == best else 0.0
		_explore(next[i], random / next.size(), weight, stats)


# 승리까지 적은 합, 같으면 남은 체력이 높은 순. 동률은 전부 남긴다.
func _record_win(state: Rules, stats: Dictionary) -> void:
	var turns := state.history.size()
	if (
		stats.best.is_empty()
		or turns < stats.turns
		or (turns == stats.turns and state.health > stats.hp)
	):
		stats.best.clear()
		stats.turns = turns
		stats.hp = state.health
	if turns == stats.turns and state.health == stats.hp:
		stats.best.append(state.history)


func _check(ok: bool, message: String) -> bool:
	if not ok:
		_failed = true
		push_error(message)
	return ok


func _play(data: Dictionary, folder: String, deck: int, opponent: int, path: Array) -> void:
	var view := ViewScene.instantiate() as View
	view.autostart = false
	view.slots_path = folder
	root.add_child(view)
	view.play(data.program, data.hash)
	var label: String = "비무_" + Rules.DECKS[deck]["이름"]
	_pick(view, label)
	_pick(view, label + Rules.OPPONENTS[opponent]["이름"])
	if _check(view._module_call != null, "덱과 상대를 골라 비무를 연다"):
		await _fight(view, deck, opponent, path)
	view.free()


func _fight(view: View, deck: int, opponent: int, path: Array) -> void:
	var duel := view._module_call.scene as Duel
	var args := {"상대": opponent, "덱": deck, "간파": false}
	_check(duel.snapshot()["인자"] == args and not duel.can_save(), "시연 인자와 진입 단계 확인")
	if duel.timing_enabled:
		_tap(KEY_T)
	for row: Dictionary in path:
		var hand := duel._rules.hand
		if hand[0][1] == row["초식"]:
			_tap(KEY_RIGHT)
		if hand[1][1] == row["심법"]:
			_tap(KEY_DOWN)
			_tap(KEY_RIGHT)
		_tap(KEY_ENTER)
		_check(duel._rules.history.back() == row, "선택한 두 장과 보정을 대전 기록과 대조한다")
		if duel._phase == Duel.Phase.RESULT:
			_check(duel._rules.history == path, "승리까지 합 수와 수순이 같다")
			_check(
				not view._module_call.answered and not duel.can_save(), "최종 판정은 저장 없이 계속 입력을 기다린다"
			)
			_tap(KEY_ENTER)
			break
		if not _check(duel.can_save() and view._write_slot(1).is_empty(), "합을 마치고 저장한다"):
			return
		var point := duel.snapshot()
		var saved_hand := hand.duplicate(true)
		var wrong := args.merged({"상대": 3 if opponent == 1 else 1}, true)
		_check(not duel.restore(wrong, point) and duel.snapshot() == point, "상대가 다른 사본을 거절한다")
		wrong = args.merged({"덱": 2 if deck != 2 else 4}, true)
		_check(not duel.restore(wrong, point) and duel.snapshot() == point, "덱이 다른 사본을 거절한다")
		if not _check(view._restore_slot(1).is_empty(), "합 사이 슬롯을 읽는다"):
			return
		duel = view._module_call.scene
		_check(duel.snapshot() == point and duel._rules.hand == saved_hand, "합 기록과 손패를 그대로 복원한다")
		_tap(KEY_ENTER)
		_check(not duel.can_save(), "패 선택 중에는 저장할 수 없다")
	await process_frame
	_check(
		view._history.current.get("event", {}).get("글") == "시연_비무승리", "자동 대전의 승리 수순을 실제 화면에서 재현한다"
	)


func _pick(view: View, key: String) -> void:
	for button: Button in view.get_node("Dialogue/Options/Margin").get_child(0).get_children():
		if button.text == view.tr(key):
			button.pressed.emit()
			return
	_check(false, "선택지가 보인다: " + key)


func _tap(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = pressed
		root.push_input(event, true)
