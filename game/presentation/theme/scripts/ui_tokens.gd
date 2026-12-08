extends RefCounted
## VibeLiving design guide (#178): one spacing scale, three radii, four text sizes,
## two border widths, one subtle shadow and the button states. vibeliving_theme.tres
## uses these values; screens that build boxes in code use the helpers below.
##   const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
##   UiTokens.margin(margin_container, UiTokens.SPACE_4)
## Colors come only from palette.gd: this file adds no new colors.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

# Spacing scale (px at 1920x1080). Gaps, paddings and margins use only these.
const SPACE_1 := 4
const SPACE_2 := 8
const SPACE_3 := 12
const SPACE_4 := 16
const SPACE_5 := 24
const SPACE_6 := 32
const SPACES: Array[int] = [SPACE_1, SPACE_2, SPACE_3, SPACE_4, SPACE_5, SPACE_6]

# Corner radii: small (chips, badges), medium (fields, slots), large (panels, buttons, bars).
const RADIUS_S := 6
const RADIUS_M := 10
const RADIUS_L := 16

# Text sizes. BODY is the theme's default_font_size; TITLE is a screen/panel title.
const TITLE := 40
const SUBTITLE := 28
const BODY := 24
const CAPTION := 18  # smallest legible size at 1920x1080

# Borders: hairline (separators, chips) and standard (panels, focus ring).
const BORDER_THIN := 1
const BORDER := 2

# The only shadow: soft, small, dark ink at low alpha.
const SHADOW_SIZE := 4
const SHADOW_OFFSET := Vector2(0, 2)
const SHADOW_COLOR := Color(0.122, 0.098, 0.165, 0.35)  # Palette.OUTLINE at 35 %

# Buttons. Horizontal padding is SPACE_5 (24), vertical SPACE_3 (12).
const BUTTON_PAD_H := 28
const BUTTON_PAD_V := SPACE_3
const BUTTON_RADIUS := 18  # as in dev: R1 options tests lock it
const DISABLED_ALPHA := 0.4
# Glass buttons (team, 7/12): the look of the HUD quick access figures. A translucent
# tint, a light 2 px rim and straight cut corners (corner_detail 1), so every button is
# a symmetric figure: BUTTON_RADIUS cuts make an octagon, a cut of half the height or
# more makes a chevron with pointed ends. The text keeps its dark outline over the glass.
const BUTTON_CUT_DETAIL := 1
## Cut that turns any button into a chevron (clamped to half its height).
const CHEVRON_RADIUS := 64
const GLASS_ALPHA: Dictionary = {&"normal": 0.45, &"hover": 0.62, &"pressed": 0.78, &"disabled": 0.16}
const GLASS_RIM_ALPHA := 0.9
const BUTTON_STATES: Dictionary = {
	&"normal": Color(Palette.BUTTON, 0.45),
	&"hover": Color(Palette.BUTTON_HOVER, 0.62),
	&"pressed": Color(Palette.BUTTON_PRESSED, 0.78),
	&"disabled": Color(Palette.TEXT_MUTED, 0.16),  # neutral faded glass; text TEXT_MUTED
}
# Focus: the theme's single 2 px ring (Button/focus, focus_ring.gd), never a fill.


static func box(bg: Color, radius: int = RADIUS_L, pad_h: int = SPACE_4, pad_v: int = SPACE_4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	return style


## A glass button box for [param state] (normal, hover, pressed, disabled) tinted with
## [param tint]: translucent fill, light rim, straight cut corners. [param radius] is the
## cut: BUTTON_RADIUS gives an octagon, CHEVRON_RADIUS a chevron.
static func glass_button(tint: Color, state: StringName = &"normal", radius: int = BUTTON_RADIUS,
		pad_h: int = BUTTON_PAD_H, pad_v: int = BUTTON_PAD_V) -> StyleBoxFlat:
	var disabled: bool = state == &"disabled"
	var color: Color = Palette.TEXT_MUTED if disabled else tint
	var green: bool = tint.is_equal_approx(Palette.BUTTON)
	if state == &"hover":
		color = Palette.BUTTON_HOVER if green else tint.lightened(0.12)
	elif state == &"pressed":
		color = Palette.BUTTON_PRESSED if green else tint.darkened(0.2)
	var style := box(Color(color, GLASS_ALPHA.get(state, GLASS_ALPHA[&"normal"])), radius, pad_h, pad_v)
	style.corner_detail = BUTTON_CUT_DETAIL
	style.set_border_width_all(BORDER)
	var rim: Color = color.lightened(0.45 if state == &"hover" else 0.3)
	rim.a = 0.35 if disabled else (1.0 if state == &"hover" else GLASS_RIM_ALPHA)
	style.border_color = rim
	style.anti_aliasing = true
	return style


## Panel: PANEL fill, 2 px PANEL_BORDER, RADIUS_L, SPACE_4 padding, optional shadow.
static func panel_style(pad: int = SPACE_4, shadow: bool = false) -> StyleBoxFlat:
	var style := box(Palette.PANEL, RADIUS_L, pad, pad)
	style.set_border_width_all(BORDER)
	style.border_color = Palette.PANEL_BORDER
	if shadow:
		style.shadow_size = SHADOW_SIZE
		style.shadow_offset = SHADOW_OFFSET
		style.shadow_color = SHADOW_COLOR
	return style


## Chip / badge: one height for every chip (CAPTION text, SPACE_1 x SPACE_3 padding, RADIUS_S).
static func chip_style(bg: Color = Palette.PANEL_BORDER) -> StyleBoxFlat:
	var style := box(bg, RADIUS_S, SPACE_3, SPACE_1)
	style.set_border_width_all(BORDER_THIN)
	style.border_color = Palette.PANEL_BORDER
	return style


## Same margin on the four sides of a MarginContainer.
static func margin(container: MarginContainer, n: int) -> void:
	for side in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		container.add_theme_constant_override(side, n)
