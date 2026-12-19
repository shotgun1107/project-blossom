extends "res://dialogue/clues.gd"

const ClueStore = preload("res://dialogue/clues.gd")
const RETIRED := {"시험종이": true, "시험반동": true}


# 시연 구판이 저장한 ID는 읽을 때만 인정한다. 저장 직전 원본 대조에도 같은 규칙을 쓴다.
func load_ids() -> Dictionary:
	if not _definitions.has("시연표식"):
		return super.load_ids()
	var reader := ClueStore.new(_path, _definitions.merged(RETIRED))
	var loaded := reader.load_ids()
	if loaded.has("error"):
		return loaded
	# 중복과 미등록 ID 검사를 마친 뒤에만 거른다. 다음 단서 획득 전에는 파일을 쓰지 않는다.
	for id: String in RETIRED:
		if not _definitions.has(id):
			loaded.clues.erase(id)
	return loaded
