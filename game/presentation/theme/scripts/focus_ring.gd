extends RefCounted
## The one selection / focus look of VibeLiving (#178): the theme's `Button/focus`
## of vibeliving_theme.tres, a thin 2 px ring just outside the control, no fill, no
## glow and no growth. Use it for controls that draw their own boxes, so every screen
## selects the same way:
##   const FocusRing = preload("res://game/presentation/theme/scripts/focus_ring.gd")
##   button.add_theme_stylebox_override(&"focus", FocusRing.ring(16))
## Light (`Palette.FOCUS`) on dark surfaces. On light surfaces (the white cards of
## Crews) the light ring would not show, so it uses the ink (`Palette.OUTLINE`) and
## sits 2 px further out, apart from the card's own dark border. Rows that clip what
## they draw use `inside(card_box)`: the same ring, 2 px inside the card's border.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const THEME: Theme = preload("res://game/presentation/theme/vibeliving_theme.tres")

## Corner detail of a ring around a rounded control (the theme ring itself is cut, for
## the glass buttons).
const ROUND_DETAIL := 8
## Extra gap of the ring on light surfaces, in pixels.
const LIGHT_SURFACE_GAP := 2.0


## The theme ring around a control whose corners have [param radius] pixels.
## [param on_light]: the control sits on a light surface.
## [param cut]: the control has straight cut corners (glass buttons), so the ring cuts
## its corners too and follows the octagon or chevron instead of rounding them.
static func ring(radius: int, on_light: bool = false, cut: bool = false) -> StyleBoxFlat:
	var box := (THEME.get_stylebox(&"focus", &"Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
	box.corner_detail = 1 if cut else ROUND_DETAIL
	var expand: float = box.expand_margin_left + (LIGHT_SURFACE_GAP if on_light else 0.0)
	box.set_expand_margin_all(expand)
	box.set_corner_radius_all(radius + int(expand))
	if on_light:
		box.border_color = Palette.OUTLINE
	return box


## The same ring drawn just inside [param card] (its own box: corners and borders),
## for list rows that clip what they draw (`clip_contents`), where a ring outside
## would be cut off. It keeps a 2 px gap from the card's border.
static func inside(card: StyleBoxFlat, on_light: bool = true) -> StyleBoxFlat:
	var box := ring(0, on_light)
	var gap: float = LIGHT_SURFACE_GAP
	box.expand_margin_left = -(card.border_width_left + gap)
	box.expand_margin_top = -(card.border_width_top + gap)
	box.expand_margin_right = -(card.border_width_right + gap)
	box.expand_margin_bottom = -(card.border_width_bottom + gap)
	box.set_corner_radius_all(maxi(card.corner_radius_top_left - card.border_width_top - int(gap), 0))
	return box
