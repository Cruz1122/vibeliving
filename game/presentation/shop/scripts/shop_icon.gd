extends Control
## Small sign drawn by code (check, warning, padlock, or the caret that points from the
## label to its object), so no state of the shop is told by color alone. Decorative only: it never takes the mouse or the focus.

const KINDS: Array[StringName] = [&"check", &"warning", &"lock", &"caret_down", &"caret_up"]

@export var kind: StringName = &"lock":
	set(value):
		kind = value
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side: float = minf(size.x, size.y)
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
