extends RefCounted


# 호출자가 쓰기와 검증을 마친 임시 파일을 설치한다. 실패한 임시 파일도 호출자가 정리한다.
static func replace(temp_path: String, path: String) -> bool:
	var backup := path + ".bak"
	# Windows의 rename은 대상을 먼저 지우므로 교체 실패나 중단에 대비한다.
	if OS.get_name() == "Windows" and FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, backup) != OK:
			return false
	if DirAccess.rename_absolute(temp_path, path) != OK:
		# 복구 이동도 실패하면 다음 실행에서 백업을 읽는다.
		if not FileAccess.file_exists(path) and FileAccess.file_exists(backup):
			DirAccess.rename_absolute(backup, path)
		return false
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	return true
