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
# Glass buttons (team, 7/12; reworked 8/12 "C1"): the calm glass of the HUD quick access
# figures on a rounded rectangle. A faint tint, a thin light rim and round corners, so
# every button shares one silhouette; juicy_button.gd morphs it into a capsule (the
# quick bar's "esfera" stretched) while it is hovered or focused. Colour stays quiet:
# the tint is pulled toward TEXT_MUTED and the fill is mostly see-through.
const BUTTON_CORNER_DETAIL := 16  # enough arcs for a smooth capsule at full radius
## Radius that turns any button into a capsule (StyleBoxFlat clamps it to half its height).
const PILL_RADIUS := 999
## Share of TEXT_MUTED mixed into a button tint so no glass reads as a saturated slab.
const GLASS_CALM := 0.4
const GLASS_ALPHA: Dictionary = {&"normal": 0.18, &"hover": 0.28, &"pressed": 0.36, &"disabled": 0.08}
const GLASS_RIM_ALPHA := 0.55
# BUTTON / BUTTON_HOVER / BUTTON_PRESSED mixed GLASS_CALM toward TEXT_MUTED (a constant
# expression cannot call lerp; test_ui_tokens.gd checks they match glass_button()).
const BUTTON_STATES: Dictionary = {
	&"normal": Color(0.4956, 0.765, 0.5522, 0.18),
	&"hover": Color(0.5616, 0.807, 0.6158, 0.28),
	&"pressed": Color(0.4392, 0.6708, 0.4934, 0.36),
	&"disabled": Color(Palette.TEXT_MUTED, 0.08),  # neutral faded glass; text TEXT_MUTED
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
## [param tint]: calm translucent fill, thin light rim, round corners of [param radius]
## (BUTTON_RADIUS at rest; PILL_RADIUS for a capsule).
static func glass_button(tint: Color, state: StringName = &"normal", radius: int = BUTTON_RADIUS,
		pad_h: int = BUTTON_PAD_H, pad_v: int = BUTTON_PAD_V) -> StyleBoxFlat:
	var disabled: bool = state == &"disabled"
	var color: Color = Palette.TEXT_MUTED if disabled else tint
	var green: bool = tint.is_equal_approx(Palette.BUTTON)
	if state == &"hover":
		color = Palette.BUTTON_HOVER if green else tint.lightened(0.12)
	elif state == &"pressed":
		color = Palette.BUTTON_PRESSED if green else tint.darkened(0.2)
	if not disabled:
		color = color.lerp(Palette.TEXT_MUTED, GLASS_CALM)
	var style := box(Color(color, GLASS_ALPHA.get(state, GLASS_ALPHA[&"normal"])), radius, pad_h, pad_v)
	style.corner_detail = BUTTON_CORNER_DETAIL
	style.set_border_width_all(BORDER)
	var rim: Color = color.lightened(0.45 if state == &"hover" else 0.3)
	rim.a = 0.3 if disabled else (0.95 if state == &"hover" else GLASS_RIM_ALPHA)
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
