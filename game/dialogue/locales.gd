extends RefCounted

const KOREAN_TRANSLATION := "res://generated/dialogue/texts.ko.translation"


static func register_korean() -> Error:
	var translation := ResourceLoader.load(KOREAN_TRANSLATION, "Translation") as Translation
	if translation == null or translation.locale != "ko":
		push_error("한국어 대본 번역을 불러올 수 없습니다. 대본을 변환하고 CSV를 가져오세요.")
		return ERR_CANT_OPEN
	TranslationServer.add_translation(translation)
	return OK
