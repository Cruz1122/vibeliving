extends Control
## Small sign drawn by code (check, warning, padlock, the caret that points from the
## label to its object, or the "$" badge before a price), so no state of the shop is told by
## color alone. Decorative only: it never takes the mouse or the focus.

const KINDS: Array[StringName] = [&"check", &"warning", &"lock", &"caret_down", &"caret_up", &"dollar"]

@export var kind: StringName = &"lock":
	set(value):
		kind = value
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Color of the "$" inside the `dollar` badge; [member color] fills the badge.
@export var glyph_color: Color = Color.BLACK:
	set(value):
		glyph_color = value
		queue_redraw()
## Soft shadow under the `dollar` badge, like the one of the text around it. Transparent: none.
@export var shadow_color: Color = Color(0, 0, 0, 0):
	set(value):
		shadow_color = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if kind == &"dollar":
		_draw_dollar(side)
		return
	var unit: float = side / 24.0
	draw_set_transform((size - Vector2(side, side)) / 2.0, 0.0, Vector2(unit, unit))
	match kind:
		&"check":
			draw_polyline(PackedVector2Array([Vector2(3, 13), Vector2(9, 19), Vector2(21, 5)]), color, 4.0, true)
		&"warning":
			draw_polyline(PackedVector2Array([Vector2(12, 2), Vector2(23, 21), Vector2(1, 21), Vector2(12, 2), Vector2(23, 21)]), color, 2.6, true)
			draw_line(Vector2(12, 8), Vector2(12, 14), color, 2.8, true)
			draw_circle(Vector2(12, 17.6), 1.6, color)
		&"lock":
			draw_arc(Vector2(12, 10), 5.5, PI, TAU, 16, color, 3.0, true)
			draw_rect(Rect2(4, 10, 16, 12), color)
		&"caret_down":
			draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(24, 0), Vector2(12, 24)]), color)
		&"caret_up":
			draw_colored_polygon(PackedVector2Array([Vector2(0, 24), Vector2(24, 24), Vector2(12, 0)]), color)


## Rounded badge filled with [member color] and a "$" in [member glyph_color], drawn
## without scaling so the glyph stays sharp. Uses the bold font of the label around it.
func _draw_dollar(side: float) -> void:
	var origin: Vector2 = (size - Vector2(side, side)) / 2.0
	var badge := StyleBoxFlat.new()
	badge.bg_color = color
	badge.set_corner_radius_all(roundi(side * 0.27))
	badge.anti_aliasing = true
	if shadow_color.a > 0.0:
		badge.shadow_color = shadow_color
		badge.shadow_size = 3
		badge.shadow_offset = Vector2(0, 2)
	draw_style_box(badge, Rect2(origin, Vector2(side, side)))
	var font: Font = get_theme_font(&"font", &"BoldLabel")
	var font_size: int = roundi(side * 0.88)
	var ascent: float = font.get_ascent(font_size)
	var height: float = ascent + font.get_descent(font_size)
	var baseline := Vector2(origin.x, origin.y + (side - height) / 2.0 + ascent)
	draw_string(font, baseline, "$", HORIZONTAL_ALIGNMENT_CENTER, side, font_size, glyph_color)
