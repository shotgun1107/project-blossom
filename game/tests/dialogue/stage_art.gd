extends SceneTree

const View = preload("res://scenes/dialogue/view.gd")
const ViewScene = preload("res://scenes/dialogue/view.tscn")
const Stage = preload("res://scenes/dialogue/stage.gd")
const ART := "res://tests/dialogue/fixtures/stage_art/"
const SHEET := "res://대본/정의/시연/inspection-sheet.tres"
const ACTORS := {
	"가":
	{
		"이름": "가",
		"표정": ["기본", "웃음", "없음"],
		"그림": {"기본": ART + "neutral.png", "웃음": ART + "smile.png"},
	},
	"나": {"이름": "나", "표정": ["기본"]},
}
var _view: View
var _stage: Stage
var _textures: Dictionary = {}
var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	# tests/.gdignore로 자동 임포트되지 않는 PNG를 이 시험 동안만 등록한다.
	for file: String in ["background.png", "neutral.png", "smile.png"]:
		var texture := ImageTexture.create_from_image(Image.load_from_file(ART + file))
		texture.take_over_path(ART + file)
		_textures[file] = texture
	var directory := ProjectSettings.globalize_path("res://../build/tmp").path_join(
		"stage-art-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	_view = ViewScene.instantiate()
	_view.autostart = false
	_view.slots_path = directory
	root.add_child(_view)
	_stage = _view.get_node("Stage")
	_view.playback_settings.instant_text = true
	_view.play(_program(), "stage-art")
	await _round_trip()
	_view.free()
	for file: String in DirAccess.get_files_at(directory):
		_check(DirAccess.remove_absolute(directory.path_join(file)) == OK, "시험 슬롯 삭제")
	_check(DirAccess.remove_absolute(directory) == OK, "시험 경로 삭제")
	if not _failed:
		print("무대 그림 검사 통과")
	quit(1 if _failed else 0)


func _round_trip() -> void:
	var background: TextureRect = _stage.get_node("Backdrop/Picture")
	_check(background.texture is GradientTexture2D, "배경 명령으로 그라데이션 표시")
	_check(
		(
			background.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED
			and background.size == _stage.size
		),
		"배경 비율 유지 채움"
	)
	await _portrait("neutral.png")
	var other: Label = _stage._actors["나"]["label"]
	_check(other.get_rect().get_center().x > _stage.size.x / 2, "그림 없는 인물은 오른쪽 색 상자")
	_advance()
	_check(background.texture == _textures["background.png"], "전환으로 PNG 표시")
	await _portrait("smile.png")
	_view._save_slot(1)
	_advance()
	_check(_stage._actors["가"]["label"] is Label, "그림 없는 표정은 색 상자")
	_check(background.texture == null, "소리는 배경색 유지")
	await process_frame
	_advance()
	_check(not _stage._actors.has("가"), "퇴장")
	_view._load_slot(1)
	_check(background.texture == _textures["background.png"], "저장 배경 복원")
	await _portrait("smile.png")
	_check(_view.rewind() and background.texture is GradientTexture2D, "이력에서 배경 복원")
	await _portrait("neutral.png")
	for id: String in ["시연", "채광소", "누락"]:
		_stage.run_stage({"op": "배경", "값": id})
		var expected := Color.from_hsv(posmod(hash(id), 360) / 360.0, 0.42, 0.30)
		_check(
			background.texture == null and background.get_parent().color == expected, id + " 배경색"
		)


func _portrait(file: String) -> void:
	await process_frame
	await process_frame
	var frame: Control = _stage._actors["가"]["label"]
	if not frame is AspectRatioContainer:
		_check(false, file + " 그림 누락")
		return
	var picture: TextureRect = frame.get_child(0)
	_check(picture.texture == _textures[file], file + " 표정")
	_check(absf(picture.size.aspect() - picture.texture.get_size().aspect()) < 0.01, "비율 유지")
	_check(absf(picture.get_global_rect().end.y - _stage.size.y * 0.65) < 1, "대사창 위 아래 정렬")
	_check(absf(picture.get_global_rect().get_center().x - _stage.size.x / 3) < 1, "왼쪽 자리 유지")


func _advance() -> void:
	_view.get_node("Dialogue/Line/Margin/Text/Advance").pressed.emit()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)


func _program() -> Dictionary:
	var commands := [
		{"op": "배경", "값": "종이"},
		{"op": "등장", "값": {"인물": "가", "표정": "기본"}},
		{"op": "등장", "값": {"인물": "나", "표정": "기본"}},
		{"op": "대사", "인물": null, "글": "intro"},
		{"op": "무대 연출", "값": {"종류": "전환", "배경": "낮", "색": "#000000", "시간": 0, "기다림": false}},
		{"op": "등장", "값": {"인물": "가", "표정": "웃음"}},
		{"op": "대사", "인물": null, "글": "smile"},
		{"op": "배경", "값": "소리"},
		{"op": "등장", "값": {"인물": "가", "표정": "없음"}},
		{"op": "대사", "인물": null, "글": "box"},
		{"op": "퇴장", "값": "가"},
		{"op": "대사", "인물": null, "글": "out"},
		{"op": "엔딩", "값": "끝"},
	]
	return {
		"entry": "시작",
		"scenes": {"시작": commands},
		"variables": {},
		"characters": ACTORS,
		"assets":
		{
			"종이": {"종류": "배경", "경로": SHEET},
			"낮": {"종류": "배경", "경로": ART + "background.png"},
			"소리": {"종류": "배경", "경로": "res://대본/정의/시연/theme.tres"},
			"시연": {"종류": "배경", "경로": "res://대본/정의/시연/ferry.tres"},
			"채광소": {"종류": "배경", "경로": "res://대본/정의/채광소/placeholder.tres"},
			"누락": {"종류": "배경", "경로": ART + "missing.png"},
		}
	}
