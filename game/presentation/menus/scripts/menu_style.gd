extends RefCounted
## Low-contrast look shared by the menu controls (team feedback of 2/12): thin
## borders and one focus style, a thin light ring (TEXT_MUTED, 2 px) without
## yellow, glow or growth. The colors come from the shared palette.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Border width of buttons, panels and tracks, in pixels.
const BORDER := 2
const UiTokens = preload("res://game/presentation/theme/scripts/ui_tokens.gd")
## Secondary actions (navigation, Volver) are purple glass chevrons, so they read apart
## from the green octagons of the main actions.
const SECONDARY_TINT := Color(0.42, 0.37, 0.53)
const FOCUS_EXPAND := 4.0


## Thin light ring drawn around the selected control; [param cut] follows the straight
## cut corners of the glass buttons.
static func focus_ring(radius: int = 20, expand: float = FOCUS_EXPAND, cut: bool = false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Palette.TEXT_MUTED
	box.set_border_width_all(BORDER)
	box.set_corner_radius_all(radius)
	box.set_expand_margin_all(expand)
	if cut:
		box.corner_detail = UiTokens.BUTTON_CUT_DETAIL
	box.anti_aliasing = true
	return box


## Copy of [param box] with a thin border: a glass box (it already has its light rim)
## is kept as it is; a plain fill gets a border a shade darker than itself.
static func thin(box: StyleBox) -> StyleBox:
	var flat := box as StyleBoxFlat
	if flat == null:
		return box
	var copy := flat.duplicate() as StyleBoxFlat
	if flat.border_width_left > 0:
		return copy
	copy.set_border_width_all(BORDER)
	copy.border_color = flat.bg_color.darkened(0.25)
	return copy


## Gives [param button] the glass look and the light focus ring that follows its shape.
## Secondary buttons are purple glass chevrons. Returns the "normal" and "hover" boxes,
## in that order.
static func soften_button(button: Button, secondary: bool = false) -> Array[StyleBox]:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var style: StyleBox = thin(button.get_theme_stylebox(state))
		if secondary and style is StyleBoxFlat:
			var base := style as StyleBoxFlat
			var glass := UiTokens.glass_button(SECONDARY_TINT, state, UiTokens.CHEVRON_RADIUS,
				int(base.content_margin_left), int(base.content_margin_top))
			glass.content_margin_right = base.content_margin_right
			glass.content_margin_bottom = base.content_margin_bottom
			style = glass
		button.add_theme_stylebox_override(state, style)
	var normal := button.get_theme_stylebox(&"normal") as StyleBoxFlat
	var radius: int = normal.corner_radius_top_left if normal != null else 18
	var cut: bool = normal != null and normal.corner_detail == UiTokens.BUTTON_CUT_DETAIL
	button.add_theme_stylebox_override(&"focus", focus_ring(radius + int(FOCUS_EXPAND * 0.5), FOCUS_EXPAND, cut))
	return [button.get_theme_stylebox(&"normal"), button.get_theme_stylebox(&"hover")]
