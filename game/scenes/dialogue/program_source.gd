extends RefCounted

## 대기점 검증 한 번 동안만 같은 경로에서 읽은 실행 대본을 공유한다.

var _records: Dictionary[String, Dictionary] = {}


func read(path: String) -> Dictionary:
	if not _records.has(path):
		_records[path] = _read_file(path)
	return _records[path]


func _read_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "시험 대본을 먼저 변환해 주세요."}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {"error": "시험 대본을 읽을 수 없습니다."}
	var hash_context := HashingContext.new()
	if hash_context.start(HashingContext.HASH_SHA256) != OK or hash_context.update(bytes) != OK:
		return {"error": "실행 대본의 해시를 계산할 수 없습니다."}
	return {"program": parser.data, "hash": hash_context.finish().hex_encode()}
