extends RefCounted
## Low-contrast look shared by the menu controls (team feedback of 2/12): thin
## borders and one focus style, a thin light ring (TEXT_MUTED, 2 px) without
## yellow, glow or growth. The colors come from the shared palette.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")

## Border width of buttons, panels and tracks, in pixels.
const BORDER := 2
const SECONDARY_FILL: Dictionary[StringName, Color] = {
	&"normal": Palette.PANEL_BORDER,
	&"hover": Color(0.327, 0.300, 0.386),
	&"pressed": Palette.OUTLINE,
}


## Thin light ring drawn around the selected control.
static func focus_ring(radius: int = 20, expand: float = 4.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Palette.TEXT_MUTED
	box.set_border_width_all(BORDER)
	box.set_corner_radius_all(radius)
	box.set_expand_margin_all(expand)
	return box


## Copy of [param box] with a thin border a shade darker than its fill.
static func thin(box: StyleBox) -> StyleBox:
	var flat := box as StyleBoxFlat
	if flat == null:
		return box
	var copy := flat.duplicate() as StyleBoxFlat
	copy.set_border_width_all(BORDER)
	copy.border_color = flat.bg_color.darkened(0.25)
	return copy


## Gives [param button] thin borders and the light focus ring. Returns the
## thinned "normal" and "hover" boxes, in that order.
static func soften_button(button: Button, secondary: bool = false) -> Array[StyleBox]:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var style := thin(button.get_theme_stylebox(state))
		if secondary and style is StyleBoxFlat and SECONDARY_FILL.has(state):
			var box := style as StyleBoxFlat
			box.bg_color = SECONDARY_FILL[state]
			box.border_color = Palette.PANEL_BORDER.lightened(0.22)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_stylebox_override(&"focus", focus_ring())
	return [button.get_theme_stylebox(&"normal"), button.get_theme_stylebox(&"hover")]
