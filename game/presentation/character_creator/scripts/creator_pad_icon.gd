extends Control
## The creator's controls button icon: a gamepad with its cross and two buttons.

const SIDE := 32.0
## The icon fills this share of its button, inside the button's circle.
const ICON_SHARE := 0.5
const INK := Color(1.0, 1.0, 1.0, 0.95)


func _init() -> void:
	name = "PadIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2.ONE * SIDE


func _draw() -> void:
	var unit := minf(size.x, size.y) * ICON_SHARE / SIDE
	var origin := (size - Vector2.ONE * SIDE * unit) * 0.5
	var at := func(x: float, y: float) -> Vector2: return origin + Vector2(x, y) * unit
	# Body: a rounded bar with two grips hanging from its ends.
	draw_rect(Rect2(at.call(7.0, 10.0), Vector2(18.0, 10.0) * unit), INK)
	for x: float in [7.0, 25.0]:
		draw_circle(at.call(x, 15.0), 5.0 * unit, INK, true, -1.0, true)
		draw_circle(at.call(x + (-1.2 if x < 16.0 else 1.2), 19.5), 4.2 * unit, INK, true, -1.0, true)
	# The cross on the left and two buttons on the right, cut out of the body.
	var hole := Color(0.18, 0.137, 0.251, 0.9)
	draw_rect(Rect2(at.call(5.2, 14.0), Vector2(5.6, 2.0) * unit), hole)
	draw_rect(Rect2(at.call(7.0, 12.2), Vector2(2.0, 5.6) * unit), hole)
	draw_circle(at.call(23.0, 13.5), 1.4 * unit, hole, true, -1.0, true)
	draw_circle(at.call(26.0, 16.5), 1.4 * unit, hole, true, -1.0, true)
