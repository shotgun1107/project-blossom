extends RefCounted

const PARTICLES := {
	"이/가": ["이", "가"],
	"은/는": ["은", "는"],
	"을/를": ["을", "를"],
	"과/와": ["과", "와"],
	"으로/로": ["으로", "로"],
	"이나/나": ["이나", "나"],
	"이랑/랑": ["이랑", "랑"],
	"아/야": ["아", "야"],
}

static var _placeholder := RegEx.create_from_string("\\{([^{}]+)\\}")


## 표시 시점의 값만 보관한다. 원문 키는 이력에 따로 남는다.
static func capture(text: String, characters: Dictionary, translate: Callable) -> Dictionary:
	var values := {}
	for placeholder: RegExMatch in _placeholder.search_all(text):
		var token := placeholder.get_string(1)
		if values.has(token):
			continue
		var parts := token.split(":", true, 1)
		var actor := parts[0]
		if not characters.has(actor):
			continue
		var name: String = translate.call(characters[actor]["이름"])
		if parts.size() == 2:
			var particle := _particle(name, parts[1])
			if particle.is_empty():
				push_error("치환 자리 {%s}에서 인물 이름 %s에 붙일 조사를 고를 수 없습니다." % [token, name])
				continue
			name += particle
		values[token] = name
	return values


static func render(text: String, values: Dictionary) -> String:
	if values.is_empty():
		return text
	var chunks := PackedStringArray()
	var cursor := 0
	for placeholder: RegExMatch in _placeholder.search_all(text):
		var start := placeholder.get_start()
		chunks.append(text.substr(cursor, start - cursor))
		chunks.append(str(values.get(placeholder.get_string(1), placeholder.get_string())))
		cursor = placeholder.get_end()
	chunks.append(text.substr(cursor))
	return "".join(chunks)


static func _particle(name: String, pair: String) -> String:
	if name.is_empty() or not PARTICLES.has(pair):
		return ""
	var last := name.unicode_at(name.length() - 1)
	if last < 0xac00 or last > 0xd7a3:
		return ""
	var final_consonant := (last - 0xac00) % 28
	# 종성 인덱스 8은 ㄹ이다.
	var vowel_form := final_consonant == 0 or (pair == "으로/로" and final_consonant == 8)
	return PARTICLES[pair][int(vowel_form)]
