extends RefCounted

const Condition = preload("res://dialogue/condition.gd")


static func generate(ending_id: String, state: Dictionary) -> String:
	# JSON에서 읽은 정수와 실행 중 계산한 정수가 같은 바이트로 직렬화돼야 한다.
	var values := {}
	for id: String in state:
		var value: Variant = state[id]
		values[id] = int(value) if Condition.is_script_integer(value) else value
	var payload := JSON.stringify([ending_id, values], "", true)
	return "PB1-" + payload.sha256_text().left(32)
