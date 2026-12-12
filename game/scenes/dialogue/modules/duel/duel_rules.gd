extends RefCounted

const Condition = preload("res://dialogue/condition.gd")

# 시연용 임시 수치. 초식·심법의 두 수는 각각 공격과 방어다.
const EFFECTS := {
	"찌름": Vector2i(3, 0),
	"흘림": Vector2i(1, 2),
	"되치기": Vector2i(2, 1),
	"집중": Vector2i(1, 0),
	"호신": Vector2i(0, 1),
	"축기": Vector2i.ZERO,
	"일섬": Vector2i(4, 0),
	"막기": Vector2i(0, 2),
	"연환": Vector2i.ZERO,
	"기세": Vector2i.ZERO,
}
const PATTERN := ["일반", "강공", "일반", "필살"]
const HEALTH := 7
const MOVES := ["찌름", "흘림", "되치기"]
const MINDS := ["집중", "호신", "축기"]
const DECKS := {
	1: {"이름": "기본", "초식": MOVES, "심법": MINDS},
	2: {"이름": "연쇄형", "초식": MOVES, "심법": ["집중", "호신", "연환"]},
	3: {"이름": "소멸형", "초식": ["일섬", "막기", "되치기"], "심법": MINDS},
	4: {"이름": "누적형", "초식": MOVES, "심법": ["집중", "기세", "호신"]},
}
# 상대 2는 강호 지도의 봉쇄·간파 결전에서 쓴다.
const OPPONENTS := {
	1: {"이름": "정공형", "체력": 10, "수": PATTERN, "위력": [2, 4, 2, 5]},
	3: {"이름": "속공형", "체력": 11, "수": ["강공", "일반", "강공", "일반"], "위력": [4, 1, 4, 2]},
}

var deck: int
var opponent: int
var hand: Array[Array]
var health := HEALTH
var rival: int
var history: Array[Dictionary] = []
var report := ""


func _init(deck_id := 1, opponent_id := 1) -> void:
	deck = deck_id
	opponent = opponent_id
	hand = [DECKS[deck]["초식"].duplicate(), DECKS[deck]["심법"].duplicate()]
	rival = OPPONENTS[opponent]["체력"]


static func accepts(args: Dictionary) -> bool:
	return (
		args.size() == 3
		and Condition.is_script_integer(args.get("상대"))
		and OPPONENTS.has(int(args["상대"]))
		and Condition.is_script_integer(args.get("덱"))
		and DECKS.has(int(args["덱"]))
		and is_same(args.get("간파"), false)
	)


func intent(turn: int) -> String:
	return OPPONENTS[opponent]["수"][turn]


func power() -> int:
	return OPPONENTS[opponent]["위력"][history.size()]


func heavy() -> bool:
	return intent(history.size()) != "일반"


func chain_ready() -> bool:
	return not history.is_empty() and history.back()["초식"] == "흘림"


func effect(move: String, mind: String) -> Vector2i:
	var value: Vector2i = EFFECTS[move] + EFFECTS[mind]
	if not history.is_empty() and history.back()["심법"] == "축기":
		value.x += 2
	if mind == "연환" and move == "되치기" and chain_ready():
		value.x += 2
	if mind == "기세":
		value.x += history.size()
	return value


func resolve(move: String, mind: String, bonus: int) -> void:
	var value := effect(move, mind)
	var damage := maxi(0, power() - value.y - bonus)
	report = "준 피해 %d     받은 피해 %d" % [mini(value.x, rival), mini(damage, health)]
	health = maxi(0, health - damage)
	rival = maxi(0, rival - value.x)
	history.append({"초식": move, "심법": mind, "보정": bonus})
	hand[0].erase(move)
	if move != "일섬":
		hand[0].append(move)
	hand[1].erase(mind)
	hand[1].append(mind)


func result() -> String:
	if health == 0:
		return "패배"
	if rival == 0:
		return "승리"
	return "패배" if history.size() == OPPONENTS[opponent]["수"].size() else ""


func snapshot() -> Dictionary:
	return {
		"인자": {"상대": opponent, "덱": deck, "간파": false},
		"단계": "진입" if history.is_empty() else "턴사이",
		"다음합": history.size() + 1,
		"기록": history.duplicate(true),
	}


# 트리에 붙이기 전에 새 규칙 객체로만 재생한다. 현재 설정으로 과거 보정을 다시 정하지 않는다.
func replay(point: Dictionary) -> bool:
	var records: Variant = point.get("기록")
	if (
		point.size() != 4
		or not point.get("인자") is Dictionary
		or not accepts(point["인자"])
		or point["인자"]["상대"] != opponent
		or point["인자"]["덱"] != deck
		or not records is Array
		or records.size() >= OPPONENTS[opponent]["수"].size()
		or not Condition.is_script_integer(point.get("다음합"))
		or point["다음합"] != records.size() + 1
		or not is_same(point.get("단계"), "진입" if records.is_empty() else "턴사이")
	):
		return false
	for row: Variant in records:
		if not row is Dictionary or row.size() != 3:
			return false
		var bonus: Variant = row.get("보정")
		if (
			hand[0].find(row.get("초식")) not in [0, 1]
			or hand[1].find(row.get("심법")) not in [0, 1]
			or not Condition.is_script_integer(bonus)
			or bonus < 0
			or bonus > (2 if heavy() else 0)
		):
			return false
		resolve(row["초식"], row["심법"], int(bonus))
		if not result().is_empty():
			return false
	return true
