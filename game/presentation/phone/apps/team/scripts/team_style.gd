extends RefCounted
## Texts, colors and small widgets shared by the team view cards (#138). Display only:
## ids come from the phone contract; nothing here is a game rule.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const FontSizes = preload("res://game/presentation/theme/scripts/font_sizes.gd")
const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
const DASH := "—"

## Crews look (light corporate), the app that hosts the team view (OQ-14).
const INK := Color(0.12, 0.1, 0.17)
const MUTED := Color(0.36, 0.34, 0.46)
const CARD := Color(1, 1, 1)
const CARD_SOFT := Color(0.95, 0.95, 1.0)
const ACCENT := Color(0.357, 0.373, 0.78)        # 5B5FC7, the Crews icon
const LOCKED := Color(0.86, 0.85, 0.9)

## Tool names (#141, GDD tabla 10) by `tool_level` (0-3, as in presentation_computer).
const TOOL_NAMES: Array[String] = ["Optical Studio con Copassanger", "OpenVibe", "Vibex", "Pointer con Clawd"]
const TOOL_NUMERALS: Array[String] = ["I", "II", "III", "IV"]
## Cost per station every 5 days, fixed by the GDD (p. 15 and 38, ECO-010).
const TOOL_PRICES: Array[int] = [80, 150, 300, 1000]
const NO_TOOL_TEXT := "Sin suscripción"

const STAGES: Array[StringName] = [&"freelancer", &"startup", &"enterprise"]
const STAGE_TEXT: Dictionary[StringName, String] = {&"freelancer": "Freelancer", &"startup": "Startup", &"enterprise": "Enterprise"}
const ROLE_TEXT: Dictionary[StringName, String] = {&"development": "Desarrollo", &"coordination": "Coordinación", &"acquisition": "Adquisición"}
const LEVEL_TEXT: Dictionary[StringName, String] = {&"junior": "Junior", &"intermediate": "Intermedio", &"senior": "Senior"}
## Employee states shown (GDD fig. 6). Unknown states are shown as received.
const STATUS_TEXT: Dictionary[StringName, String] = {
	&"working": "Trabajando", &"distracted": "Distraído", &"idle": "Sin tarea",
	&"off_shift": "Fuera de jornada", &"in_meeting": "En reunión",
}
const STATUS_COLORS: Dictionary[StringName, Color] = {
	&"working": Color(0.298, 0.765, 0.353), &"distracted": Color(1.0, 0.62, 0.25),
	&"idle": Color(0.86, 0.85, 0.9), &"off_shift": Color(0.75, 0.74, 0.82), &"in_meeting": Color(0.45, 0.72, 1.0),
}
## Attributes of GDD tabla 20 shown on every card, in this order.
const ATTRIBUTES: Array[StringName] = [&"productivity", &"social", &"discipline", &"scrolltok"]
const ATTRIBUTE_TEXT: Dictionary[StringName, String] = {
	&"productivity": "Productividad", &"social": "Social", &"discipline": "Disciplina", &"scrolltok": "ScrollTok",
}
## Enterprise policies (GDD p. 23, AUT-002), in screen order.
const POLICIES: Array[StringName] = [&"min_profit", &"viable_deadline", &"max_difficulty", &"station_reserve"]
const POLICY_TEXT: Dictionary[StringName, String] = {
	&"min_profit": "Rentabilidad mínima", &"viable_deadline": "Plazo viable",
	&"max_difficulty": "Dificultad máxima", &"station_reserve": "Reserva de estaciones",
}
const POLICY_HELP: Dictionary[StringName, String] = {
	&"min_profit": "Solo ofertas que paguen al menos esto.",
	&"viable_deadline": "Solo ofertas con al menos este plazo.",
	&"max_difficulty": "Solo ofertas hasta esta dificultad.",
	&"station_reserve": "Estaciones que las políticas no ocupan.",
}
## Daily meeting states (#203). Unknown states are shown as received, with no actions.
const MEETING_STATE_TEXT: Dictionary[StringName, String] = {
	&"pending": "Pendiente", &"attended": "Atendida", &"skipped": "Saltada",
	&"delegated": "Delegada", &"expired": "Vencida",
}
const MEETING_STATE_COLORS: Dictionary[StringName, Color] = {
	&"pending": Color(1.0, 0.776, 0.161), &"attended": Color(0.298, 0.765, 0.353),
	&"delegated": Color(0.45, 0.72, 1.0), &"skipped": Color(0.86, 0.85, 0.9), &"expired": Color(1.0, 0.55, 0.5),
}
const AVATAR_COLORS: Array[Color] = [
	Color(0.357, 0.373, 0.78), Color(0.961, 0.635, 0.039), Color(0.298, 0.765, 0.353),
	Color(0.184, 0.502, 0.929), Color(1.0, 0.435, 0.682), Color(0.635, 0.349, 0.969),
]


## Worked hours as shown to the player: "12 h" or "12.5 h"; [param hours] < 0 means unknown.
static func hours_text(hours: float) -> String:
	if hours < 0.0:
		return DASH
	var rounded: float = roundf(hours * 10.0) / 10.0
	if is_equal_approx(rounded, roundf(rounded)):
		return "%d h" % roundi(rounded)
	return "%.1f h" % rounded


static func text_or_dash(table: Dictionary, key: StringName) -> String:
	if key == &"":
		return DASH
	return table.get(key, String(key))


static func tool_name(level: int) -> String:
	if level < 0 or level >= TOOL_NAMES.size():
		return NO_TOOL_TEXT
	return "%s · %s" % [TOOL_NUMERALS[level], TOOL_NAMES[level]]


## A policy value with its unit ("2 palos", "3 días", "hasta 3", "1 estación").
## [param value] < 0 means it did not arrive.
static func policy_value(policy: StringName, value: int) -> String:
	if value < 0:
		return DASH
	match policy:
		&"min_profit":
			return CurrencyFormat.format(value)
		&"viable_deadline":
			return "%d %s" % [value, "día" if value == 1 else "días"]
		&"max_difficulty":
			return "hasta %d" % value
		&"station_reserve":
			return "%d %s" % [value, "estación" if value == 1 else "estaciones"]
	return str(value)


## Whole number with the Spanish thousands separator.
static func thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "." + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


static func box(bg: Color, border: int, border_color: Color, radius: int, pad_v: int = 8, pad_h: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border_color
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.anti_aliasing = true
	return style


static func label(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var node := Label.new()
	node.theme_type_variation = &"BoldLabel" if bold else &""
	node.add_theme_font_size_override(&"font_size", FontSizes.bold(font_size) if bold else font_size)
	node.add_theme_color_override(&"font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.text = text
	return node


## A label that never widens its card: it wraps, also inside a long word.
static func wrapped(text: String, font_size: int, color: Color, bold: bool) -> Label:
	var node := label(text, font_size, color, bold)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node


## Card button in the Crews style. [param kind]: &"primary" (violet), &"danger" (red
## border, as "Despedir") or anything else (plain). [param parent] may be null.
static func button(node_name: String, text: String, kind: StringName, parent: Control) -> Button:
	var node := Button.new()
	node.name = node_name
	node.text = text
	node.custom_minimum_size = Vector2(0, UiTokens.SPACE_6 + UiTokens.SPACE_5)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.clip_text = true
	node.add_theme_font_size_override(&"font_size", UiTokens.BODY)
	var fill: Color = ACCENT if kind == &"primary" else CARD_SOFT
	var ink: Color = Color.WHITE if kind == &"primary" else INK
	var edge: Color = Palette.STRESS_CRITICAL if kind == &"danger" else Palette.OUTLINE
	node.add_theme_stylebox_override(&"normal", box(fill, UiTokens.BORDER_THIN, edge if kind == &"danger" else Palette.OUTLINE, UiTokens.RADIUS_M, UiTokens.SPACE_1, UiTokens.SPACE_3))
	node.add_theme_stylebox_override(&"hover", box(fill.lightened(0.12), UiTokens.BORDER_THIN, edge, UiTokens.RADIUS_M, UiTokens.SPACE_1, UiTokens.SPACE_3))
	node.add_theme_stylebox_override(&"pressed", box(fill.darkened(0.12), UiTokens.BORDER_THIN, edge, UiTokens.RADIUS_M, UiTokens.SPACE_1, UiTokens.SPACE_3))
	node.add_theme_stylebox_override(&"disabled", box(LOCKED, UiTokens.BORDER_THIN, Color(Palette.OUTLINE, 0.45), UiTokens.RADIUS_M, UiTokens.SPACE_1, UiTokens.SPACE_3))
	node.add_theme_stylebox_override(&"focus", FocusRing.ring(12, true))   # white Crews cards
	for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		node.add_theme_color_override(color_name, ink)
	node.add_theme_color_override(&"font_disabled_color", MUTED)
	node.add_theme_constant_override(&"outline_size", 1)
	if parent != null:
		parent.add_child(node)
	return node


## Round avatar with the initial (decorative; the name is always written next to it).
static func avatar(display_name: String, diameter: int) -> PanelContainer:
	var node := PanelContainer.new()
	node.custom_minimum_size = Vector2(diameter, diameter)
	node.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var color: Color = AVATAR_COLORS[absi(display_name.hash()) % AVATAR_COLORS.size()]
	node.add_theme_stylebox_override(&"panel", box(color, UiTokens.BORDER, Palette.OUTLINE, diameter >> 1, 0, 0))
	var letter := label(display_name.left(1).to_upper(), int(diameter * 0.46), Palette.TEXT, true)
	letter.name = "Initial"
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_child(letter)
	return node


## Padlock drawn with Godot, shown next to the text of anything locked or disabled.
static func lock_icon(ink: Color = Palette.OUTLINE) -> Control:
	var node := Control.new()
	node.name = "Lock"
	node.custom_minimum_size = Vector2(20, 22)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.draw.connect(func() -> void:
		var c: Vector2 = node.size * 0.5
		node.draw_arc(c + Vector2(0, -3), 5.5, PI, TAU, 12, ink, 2.6, true)
		node.draw_style_box(box(ink, 0, ink, UiTokens.RADIUS_S, 0, 0), Rect2(c + Vector2(-8, -2), Vector2(16, 12)))
		node.draw_circle(c + Vector2(0, 3.5), 1.8, Color.WHITE, true, -1.0, true))
	return node


## Check mark drawn with Godot, next to the word "Actual".
static func check_icon(ink: Color) -> Control:
	var node := Control.new()
	node.name = "Check"
	node.custom_minimum_size = Vector2(20, 20)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.draw.connect(func() -> void:
		var c: Vector2 = node.size * 0.5
		node.draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 5), c + Vector2(7, -6)]), ink, 3.0, true))
	return node
