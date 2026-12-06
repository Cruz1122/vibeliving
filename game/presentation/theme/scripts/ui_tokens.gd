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
const BUTTON_STATES: Dictionary = {
	&"normal": Palette.BUTTON,
	&"hover": Palette.BUTTON_HOVER,
	&"pressed": Palette.BUTTON_PRESSED,
	&"disabled": Color(0.298, 0.765, 0.353, DISABLED_ALPHA),  # BUTTON with alpha; text TEXT_MUTED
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
