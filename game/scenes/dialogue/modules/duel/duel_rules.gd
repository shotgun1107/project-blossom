extends RefCounted

const Condition = preload("res://dialogue/condition.gd")

# 시험대련의 기본 덱과 상대. 초식·심법의 두 수는 각각 공격과 방어다.
const EFFECTS := {
	"찌름": Vector2i(3, 0),
	"흘림": Vector2i(1, 2),
	"되치기": Vector2i(2, 1),
	"집중": Vector2i(1, 0),
	"호신": Vector2i(0, 1),
	"축기": Vector2i.ZERO,
}
const PATTERN := ["일반", "강공", "일반", "필살"]
const POWER := [2, 4, 2, 5]
const HEALTH := 7
const RIVAL := 10

var hand := [["찌름", "흘림", "되치기"], ["집중", "호신", "축기"]]
var health := HEALTH
var rival := RIVAL
var history: Array[Dictionary] = []
var report := ""


static func accepts(args: Dictionary) -> bool:
	return (
		args.size() == 3
		and Condition.is_script_integer(args.get("상대"))
		and args["상대"] == 1
		and Condition.is_script_integer(args.get("덱"))
		and args["덱"] == 1
		and is_same(args.get("간파"), false)
	)


func heavy() -> bool:
	return PATTERN[history.size()] != "일반"


func effect(move: String, mind: String) -> Vector2i:
	var value: Vector2i = EFFECTS[move] + EFFECTS[mind]
	if not history.is_empty() and history.back()["심법"] == "축기":
		value.x += 2
	return value


func resolve(move: String, mind: String, bonus: int) -> void:
	var value := effect(move, mind)
	var damage := maxi(0, POWER[history.size()] - value.y - bonus)
	report = "준 피해 %d     받은 피해 %d" % [mini(value.x, rival), mini(damage, health)]
	health = maxi(0, health - damage)
	rival = maxi(0, rival - value.x)
	history.append({"초식": move, "심법": mind, "보정": bonus})
	hand[0].erase(move)
	hand[0].append(move)
	hand[1].erase(mind)
	hand[1].append(mind)


func result() -> String:
	if health == 0:
		return "패배"
	if rival == 0:
		return "승리"
	return "패배" if history.size() == PATTERN.size() else ""


func snapshot() -> Dictionary:
	return {
		"인자": {"상대": 1, "덱": 1, "간파": false},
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
		or not records is Array
		or records.size() >= PATTERN.size()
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
