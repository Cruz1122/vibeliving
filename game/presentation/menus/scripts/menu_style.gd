extends RefCounted
## PS5-like look shared by the menu controls: flat, near-black cards, one light
## focus ring and a clear selected state (lighter fill + a short light bar).
## No saturated fills, no glow on focus and no growth: the selection reads from
## contrast and the ring. The focus color still comes from the shared palette.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Border width of buttons, panels and tracks, in pixels.
const BORDER := 2

## Neutral surfaces: dark cards on a near-black screen, with one light primary
## action. These are neutrals, not new accents, so the short palette still holds.
const CARD := Color(0.094, 0.102, 0.121, 0.96)          # 181A1F
const CARD_HOVER := Color(0.19, 0.205, 0.235, 0.99)     # 30343C, selected card
const CARD_PRESSED := Color(0.216, 0.231, 0.267, 1.0)   # 373B44
const CARD_BORDER := Color(0.267, 0.286, 0.333, 1.0)    # 444951
const CARD_BORDER_HOVER := Color(0.72, 0.75, 0.8, 1.0)  # B8BFC9, selected edge
const PRIMARY := Color(0.933, 0.941, 0.953, 1.0)        # EEF0F3
const PRIMARY_HOVER := Color(1.0, 1.0, 1.0, 1.0)
const PRIMARY_PRESSED := Color(0.839, 0.855, 0.882, 1.0)
const PRIMARY_TEXT := Color(0.043, 0.047, 0.055, 1.0)   # 0B0C0E
const CARD_RADIUS := 16
const CARD_MARGIN_X := 24
const CARD_MARGIN_Y := 14
const PRIMARY_RADIUS := 18


## Thin light ring drawn around the selected control. Kept at 2 px and without a
## shadow: the focus must read as a crisp edge, not as a glow.
static func focus_ring(radius: int = 16, expand: float = 4.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Palette.TEXT_MUTED
	box.set_border_width_all(BORDER)
	box.set_corner_radius_all(radius)
	box.set_expand_margin_all(expand)
	return box


## Copy of [param box] with a thin border a shade darker than its fill. Kept for
## callers that start from a theme stylebox.
static func thin(box: StyleBox) -> StyleBox:
	var flat := box as StyleBoxFlat
	if flat == null:
		return box
	var copy := flat.duplicate() as StyleBoxFlat
	copy.set_border_width_all(BORDER)
	copy.border_color = flat.bg_color.darkened(0.25)
	return copy


## Flat rounded card used by the menu buttons.
static func card(bg: Color, border: Color, radius: int = CARD_RADIUS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = CARD_MARGIN_X
	box.content_margin_right = CARD_MARGIN_X
	box.content_margin_top = CARD_MARGIN_Y
	box.content_margin_bottom = CARD_MARGIN_Y
	return box


## Gives [param button] the neutral card look and the shared focus ring. Returns
## the normal and selected boxes, in that order, so callers can swap them.
static func soften_button(button: Button) -> Array[StyleBox]:
	var normal := card(CARD, CARD_BORDER)
	var selected := card(CARD_HOVER, CARD_BORDER_HOVER)
	var pressed := card(CARD_PRESSED, CARD_BORDER_HOVER)
	var disabled := card(CARD.darkened(0.2), CARD_BORDER.darkened(0.2))
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", normal)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"disabled", disabled)
	button.add_theme_stylebox_override(&"focus", focus_ring(CARD_RADIUS))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(state, Palette.TEXT)
	button.add_theme_color_override(&"font_disabled_color", Palette.TEXT_MUTED)
	button.add_theme_constant_override(&"outline_size", 0)
	return [normal, selected]


## The single light action of a screen (the start entry). Dark text on a near
## white card, with the same crisp focus ring.
static func primary_button(button: Button) -> void:
	var normal := card(PRIMARY, PRIMARY, PRIMARY_RADIUS)
	normal.set_border_width_all(0)
	var hover := card(PRIMARY_HOVER, PRIMARY_HOVER, PRIMARY_RADIUS)
	hover.set_border_width_all(0)
	var pressed := card(PRIMARY_PRESSED, PRIMARY_PRESSED, PRIMARY_RADIUS)
	pressed.set_border_width_all(0)
	var disabled := card(PRIMARY.darkened(0.35), PRIMARY.darkened(0.35), PRIMARY_RADIUS)
	disabled.set_border_width_all(0)
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"disabled", disabled)
	button.add_theme_stylebox_override(&"focus", focus_ring(PRIMARY_RADIUS))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		button.add_theme_color_override(state, PRIMARY_TEXT)
	button.add_theme_color_override(&"font_disabled_color", Palette.TEXT_MUTED)
	button.add_theme_constant_override(&"outline_size", 0)
