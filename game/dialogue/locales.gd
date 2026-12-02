extends Node

const KOREAN_TRANSLATION := "res://generated/dialogue/texts.ko.translation"


func _ready() -> void:
	# 변환 전에도 편집기에서 시작 씬을 열 수 있어야 한다.
	if not ResourceLoader.exists(KOREAN_TRANSLATION, "Translation"):
		return
	var translation := ResourceLoader.load(KOREAN_TRANSLATION, "Translation") as Translation
	if translation == null or translation.locale != "ko":
		push_error("한국어 대본 번역을 불러올 수 없습니다. 대본을 변환하고 CSV를 가져오세요.")
		return
	TranslationServer.add_translation(translation)
