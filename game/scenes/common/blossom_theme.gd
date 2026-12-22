extends Theme

# 960×540 논리 해상도에서는 시안의 1920×1080 치수를 절반으로 쓴다.
# proof.html과 game.html이 공유하는 list/tokens.css 및 견본의 글자 단계
const SANS := "res://fonts/NotoSansKR/NotoSansKR-500.ttf"
const SERIF := "res://fonts/NotoSerifKR/NotoSerifKR-590.ttf"
const HAND := "res://fonts/NanumPenScript/NanumPenScript-Regular.ttf"
const FACE := ["Noto Sans KR", "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR"]
const VOICE := ["Noto Serif KR", "Batang", "Nanum Myeongjo", "Noto Serif CJK KR"]
const BACKGROUND := Color("#0b0d11")
const INK := Color("#090b0f")
const PANEL := Color("#101317")
const TEXT := Color("#fff9ec")
const COPY := Color("#ede9e2")
const MUTED := Color("#d5cfc3")
const DISABLED := Color("#b6b5b5")
const ACCENT := Color("#ffd15a")
const FOCUS := ACCENT
const TOUCH := Color("#fff1c9")
const DANGER := Color("#ffbb9e")
const LINE := Color("#f7efdc", 0.38)
const SCRIM := Color("#030509", 0.73)
const DETAIL := 12
const LABEL := 15
const COMMAND := 17
const SPEECH := 21
const ENTRY := 22

# kit/tokens.css 원색과 치수. 기존 화면의 여백 이름은 배치가 바뀌지 않게 유지한다.
const NIGHT := Color("#090e14")
const COAL := Color("#0c1219")
const FLOOR := Color("#101820")
const SHADOW := Color("#060b11")
const STONE := Color("#1c2730")
const TIDE := Color("#2a3942")
const FOG := Color("#92a3ad")
const PALE := Color("#e1e6e6")
const MIST := Color("#bdc8cc")
const ASH := Color("#a5b2b8")
const IVORY := Color("#fff7e9")
const WHITE := Color("#fffdf6")
const FIRE := Color("#ff9362")
const GOLD := Color("#ffc596")
const GLINT := Color("#fff2cc")
const RUST := Color("#963523")
const LIGHTNESS := Color("#f3eee6")
const DEEP := Color("#111920")
const DARK_SUB := Color("#384651")
const DARK_MUTE := Color("#4d5960")
const DARK_TRACK := Color("#53616a")
const CINDER := Color("#ef6027")
const VAPOR := Color("#5d94a5")
const SLATE := Color("#090f16")
const POOL := Color("#e4eae7")
const SHADOW_INK := Color("#050a0f")
const BEAM_COLD := Color("#182932")
const BEAM_WARM := Color("#aa5426")
const BEAM_PEAK := Color("#e8a755")
const BODY_LOW := Color("#26343e")
const BODY_HIGH := Color("#212e38")
const STEEL := Color("#b6cbd0")
const TARNISH := Color("#66828c")
const LIFTED := Color("#384c58")
const IDLE := Color("#151f28")
const STRIKE := Color("#fff6e5")
const RETURN := Color("#f2e6d5")
const PREVIEW_HOT := Color("#ffe0a7")
const PREVIEW_WARM := Color("#de763d")
const CONTACT_LIGHT := Color("#ffd392")
const CONTACT := Color("#ee7134")
const PRESSED := Color("#c8d9d9")
const PRESSED_LOW := Color("#adbec2")
const SHUT := Color("#182631")
const HINGE_SHADE := Color("#416578")
const EDGE_COLOR := Color(POOL, .19)
const VEIL := Color(SLATE, .95)
const FILL := Color(POOL, .072)
const WARM := Color(CINDER, .19)
const GLOW := Color(CINDER, .45)
const MIST_GLOW := Color(VAPOR, .16)
const LIGHT := {
	"strike": Color("#132431"),
	"return": Color("#1c3240"),
	"body_low": Color("#cbcfc9"),
	"body_high": Color("#c4c9c9"),
	"steel": Color("#354958"),
	"tarnish": Color("#778184"),
	"lifted": Color("#b1bfc1"),
	"idle": Color("#dadecf"),
	"pressed": Color("#354b56"),
	"pressed_low": Color("#273e47"),
	"contact_light": Color("#ce7135"),
	"contact": Color("#973522"),
	"preview_warm": Color("#8e361b"),
	"preview_hot": Color("#a35524"),
	"shut": Color("#d8e2d9"),
	"hinge_shade": Color("#98abad"),
	"edge": Color(SHADOW_INK, .22),
	"fill": Color(SHADOW_INK, .075),
	"warm": Color(CINDER, .12),
}
const SURFACE := STONE
const HOVER := TIDE
const SUCCESS := IVORY
const TYPE_SCALE := [10.0, 11.04, 12.48, 14.56, 15.12, 17.04, 19.52, 31.2]
const SPACING := [2, 4, 8, 12, 16, 24, 36]
const GUTTER_X := 76
const GAP := 48
const BAR := 40
const HEADER := 92
const BUTTON := 38
const ROW := 48
const THUMB := 12
const DIALOG := 384
const COMPACT := 1.32
const LEADING := 1.54
const TRACKING := -0.026
const PROSE_SPACE := -0.012
const CAPTION := 11
const BODY := 14
const DIALOGUE_TEXT := 16
const HEADING := 22
const LOGO := 48
const XS := 2
const SM := 4
const MD := 8
const LG := 12
const XL := 16
const EDGE := 24
const GUTTER := 32
const TITLE_INSET := 80
const MENU_WIDTH := 240
const MENU_ROW := 32
const HUD_CLEARANCE := MENU_ROW + SM
const SETTINGS_SIZE := Vector2i(800, 460)
const SLOT_SIZE := Vector2i(620, 420)
const SLOT_ROW := 46
const SLOT_LABEL_WIDTH := 80
const CONFIRM_SIZE := Vector2i(440, 144)
const CHOICE_RETURN_HEIGHT := 145
const CHOICE_BADGE_WIDTH := 64
const SETTINGS_NAV_WIDTH := 140
const VALUE_WIDTH := 128
const RADIUS := 1
const RULE := 1
const FOCUS_RULE := 2

var right := false:
	set(value):
		right = value
		emit_changed()

var voice := _font(SERIF, VOICE, 590)
var hand := _written()


static func _font(path: String, names: PackedStringArray, weight: int) -> FontVariation:
	var fallback := SystemFont.new()
	fallback.font_names = names
	fallback.font_weight = weight
	var font := FontVariation.new()
	font.base_font = load(path)
	font.fallbacks = [fallback]
	return font


# 주드가 손으로 적은 글. 펜 글꼴에 없는 글자는 본명조로 읽힌다.
func _written() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load(HAND)
	font.variation_embolden = .2
	font.fallbacks = [voice]
	return font


func _init() -> void:
	default_font = _font(SANS, FACE, 500)
	default_font_size = BODY
	set_color("font_color", &"Label", TEXT)
	_label(&"GameLogo", LOGO, TEXT)
	_label(&"ScreenHeading", HEADING, TEXT)
	_label(&"Hint", CAPTION, MUTED)
	_label(&"ErrorText", BODY, DANGER)
	_label(&"DialogueText", DIALOGUE_TEXT, TEXT)
	_label(&"NamePlate", BODY, FOCUS)
	_label(&"ChoiceBadge", CAPTION, SUCCESS)
	_label(&"RecordMark", BODY, MUTED)
	var name_plate := box(SURFACE, ACCENT, MD, XS)
	name_plate.set_border_width_all(0)
	name_plate.border_width_left = FOCUS_RULE
	set_stylebox("normal", &"NamePlate", name_plate)
	set_stylebox("panel", &"PanelContainer", box(PANEL))
	set_type_variation(&"DialogueBox", &"PanelContainer")
	set_stylebox("panel", &"DialogueBox", box(Color(PANEL, 0.88), Color(ACCENT, 0.55)))
	set_type_variation(&"RecordsPanel", &"PanelContainer")
	set_stylebox("panel", &"RecordsPanel", box(PANEL, LINE, XL, LG))
	set_type_variation(&"ChoicePanel", &"PanelContainer")
	set_stylebox("panel", &"ChoicePanel", box(SURFACE, LINE))
	set_stylebox("panel", &"SlotCard", box(SURFACE, LINE))
	set_stylebox("panel", &"PopupMenu", box(PANEL))
	var rule := StyleBoxLine.new()
	rule.color = LINE
	rule.thickness = RULE
	set_stylebox("separator", &"HSeparator", rule)
	var vertical := rule.duplicate() as StyleBoxLine
	vertical.vertical = true
	set_stylebox("separator", &"VSeparator", vertical)
	_button(&"Button", SURFACE, true)
	set_type_variation(&"ChoiceItem", &"Button")
	_button(&"ChoiceItem", PANEL, true)
	set_type_variation(&"DangerAction", &"Button")
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		set_color(state, &"DangerAction", DANGER)
	var danger_pressed := get_stylebox("pressed", &"Button").duplicate() as StyleBoxFlat
	danger_pressed.bg_color = DANGER
	for state in ["pressed", "hover_pressed"]:
		set_stylebox(state, &"DangerAction", danger_pressed)
	set_type_variation(&"MenuItem", &"Button")
	_button(&"MenuItem", Color.TRANSPARENT, false)
	set_type_variation(&"FocusMenuItem", &"MenuItem")
	set_stylebox("hover", &"FocusMenuItem", get_stylebox("normal", &"MenuItem"))
	set_color("font_hover_color", &"FocusMenuItem", MUTED)
	set_type_variation(&"Category", &"MenuItem")
	set_font_size("font_size", &"Category", CAPTION + RULE)
	var active := box(HOVER, ACCENT, LG, SM)
	active.set_border_width_all(0)
	active.border_width_left = FOCUS_RULE
	for state in ["pressed", "hover_pressed"]:
		set_stylebox(state, &"Category", active)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		set_color(state, &"Category", TEXT)
	_button(&"OptionButton", SURFACE, true)
	_button(&"CheckBox", SURFACE, true)
	set_stylebox("normal", &"LineEdit", box(SURFACE, LINE, MD, SM))
	set_stylebox("focus", &"LineEdit", box(Color.TRANSPARENT, FOCUS, MD, SM))
	set_color("font_color", &"LineEdit", TEXT)
	set_color("font_placeholder_color", &"LineEdit", MUTED)
	set_color("font_color", &"PopupMenu", TEXT)
	set_stylebox("hover", &"PopupMenu", box(HOVER))
	set_stylebox("slider", &"HSlider", box(SURFACE, LINE, SM, XS))
	set_stylebox("grabber_area", &"HSlider", box(ACCENT, Color.TRANSPARENT, SM, XS))
	set_stylebox("grabber_area_highlight", &"HSlider", box(FOCUS, Color.TRANSPARENT, SM, XS))


func _label(type: StringName, size: int, color: Color) -> void:
	set_type_variation(type, &"Label")
	set_font_size("font_size", type, size)
	set_color("font_color", type, color)


func _button(type: StringName, surface: Color, outline: bool) -> void:
	var border := LINE if outline else Color.TRANSPARENT
	var focus := box(Color.TRANSPARENT, FOCUS, LG, SM)
	if not outline:
		focus.set_border_width_all(0)
		focus.border_width_left = FOCUS_RULE
	set_stylebox("normal", type, box(surface, border, LG, SM))
	set_stylebox("hover", type, box(HOVER, border, LG, SM))
	var pressed := box(ACCENT, Color.TRANSPARENT, LG, SM)
	pressed.content_margin_top += RULE
	pressed.content_margin_bottom -= RULE
	set_stylebox("pressed", type, pressed)
	set_stylebox("hover_pressed", type, pressed)
	set_stylebox("disabled", type, box(surface, border, LG, SM))
	set_stylebox("focus", type, focus)
	set_color("font_color", type, TEXT if outline else MUTED)
	set_color("font_hover_color", type, TEXT)
	set_color("font_focus_color", type, FOCUS)
	set_color("font_pressed_color", type, BACKGROUND)
	set_color("font_hover_pressed_color", type, BACKGROUND)
	set_color("font_disabled_color", type, DISABLED)


static func box(
	fill: Color, edge := Color.TRANSPARENT, horizontal := 0, vertical := 0
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(RULE if edge.a > 0.0 else 0)
	style.set_corner_radius_all(RADIUS)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style
