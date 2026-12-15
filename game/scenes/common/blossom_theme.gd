extends Theme

# 960×540 논리 해상도에서는 시안의 1920×1080 치수를 절반으로 쓴다.
const BACKGROUND := Color("#0b0e10")
const PANEL := Color("#161b1f")
const SURFACE := Color("#1c2227")
const HOVER := Color("#262e34")
const TEXT := Color("#e9e4d8")
const MUTED := Color("#a3a9b0")
const DISABLED := Color("#6e7780")
const SCRIM := Color(BACKGROUND, 0.90)
const ACCENT := Color("#d2ac66")
const DANGER := Color("#db7a5e")
const SUCCESS := Color("#6fb3a3")
const LINE := Color(TEXT, 0.12)
const FOCUS := Color("#e6c98f")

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


func _init() -> void:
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
