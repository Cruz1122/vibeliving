extends Control
## Icon of the tool in the title bar, drawn with lines and polygons (no external art).
## The tools are fictional and so are the icons: none copies a real logo.
## 0 Optical Studio con Copassanger: a lens with a small companion on its orbit.
## 1 OpenVibe: a terminal window with a prompt and a wave.
## 2 Vibex: a hexagon with a V.
## 3 Pointer con Clawd: an arrow pointer with three claw scratches.

const SIZE := Vector2(44, 44)

## Tool level 0-3.
@export_range(0, 3) var level: int = 0:
	set(value):
		level = clampi(value, 0, 3)
		queue_redraw()


func _ready() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var s: float = minf(size.x, size.y) / SIZE.x  # scale against the 44 px design
	match level:
		0:
			_draw_lens(c, s)
		1:
			_draw_terminal(c, s)
		2:
			_draw_hexagon(c, s)
		_:
			_draw_pointer(c, s)


func _draw_lens(c: Vector2, s: float) -> void:
	draw_circle(c, 17.0 * s, Color(1, 1, 1, 0.16), true, -1.0, true)
	draw_arc(c, 13.0 * s, 0.0, TAU, 40, Color.WHITE, 4.0 * s, true)
	draw_circle(c, 6.0 * s, Color(0.62, 0.83, 1.0), true, -1.0, true)
	draw_arc(c, 9.0 * s, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.9), 2.0 * s, true)
	# The companion ("passenger") rides on the orbit of the lens.
	var orbit: Vector2 = c + Vector2.from_angle(-PI * 0.25) * 17.0 * s
	draw_circle(orbit, 5.0 * s, Color(1.0, 0.776, 0.161), true, -1.0, true)
	draw_arc(orbit, 5.0 * s, 0.0, TAU, 16, Color(0.08, 0.16, 0.35), 1.5 * s, true)


func _draw_terminal(c: Vector2, s: float) -> void:
	var green := Color(0.29, 0.871, 0.502)
	var box := Rect2(c - Vector2(19, 16) * s, Vector2(38, 32) * s)
	draw_rect(box, Color(0.0, 0.03, 0.01))
	draw_rect(box, green, false, 2.0 * s)
	draw_line(box.position + Vector2(0, 7) * s, Vector2(box.end.x, box.position.y + 7.0 * s), green, 2.0 * s)
	var chevron := PackedVector2Array([c + Vector2(-12, -2) * s, c + Vector2(-5, 4) * s, c + Vector2(-12, 10) * s])
	draw_polyline(chevron, green, 3.0 * s, true)
	var wave := PackedVector2Array()
	for i in 9:
		var t: float = float(i) / 8.0
		wave.append(c + Vector2(-1.0 + 13.0 * t, 8.0 + sin(t * TAU) * 2.5) * s)
	draw_polyline(wave, green, 2.5 * s, true)


func _draw_hexagon(c: Vector2, s: float) -> void:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 6:
		var angle: float = PI / 6.0 + TAU * float(i) / 6.0
		var point: Vector2 = c + Vector2.from_angle(angle) * 19.0 * s
		points.append(point)
		colors.append(Color(1.0, 0.55, 0.85).lerp(Color(0.55, 0.42, 1.0), (point.x - c.x + 19.0 * s) / (38.0 * s)))
	draw_polygon(points, colors)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, Color.WHITE, 2.0 * s, true)
	var v := PackedVector2Array([c + Vector2(-9, -8) * s, c + Vector2(0, 9) * s, c + Vector2(9, -8) * s])
	draw_polyline(v, Color(0.17, 0.05, 0.3), 7.0 * s, true)
	draw_polyline(v, Color.WHITE, 4.0 * s, true)


func _draw_pointer(c: Vector2, s: float) -> void:
	var o: Vector2 = c + Vector2(-15, -17) * s
	var arrow := PackedVector2Array([
		o, o + Vector2(0, 28) * s, o + Vector2(7, 21) * s, o + Vector2(12, 31) * s,
		o + Vector2(17, 29) * s, o + Vector2(12, 19) * s, o + Vector2(21, 19) * s,
	])
	draw_colored_polygon(arrow, Color.WHITE)
	var closed := arrow.duplicate()
	closed.append(arrow[0])
	draw_polyline(closed, Color(0.165, 0.043, 0.29), 2.0 * s, true)
	# Three claw slashes, warm to cool: thick at the top, thin at the end.
	var scratch_colors: Array[Color] = [Color(1.0, 0.894, 0.361), Color(1.0, 0.31, 0.847), Color(0.361, 0.949, 1.0)]
	for i in 3:
		var top: Vector2 = c + Vector2(10 + i * 5, -15 + i * 3) * s
		var bottom: Vector2 = top + Vector2(-7, 19) * s
		var side: Vector2 = Vector2(2.2, 0.8) * s
		draw_colored_polygon(PackedVector2Array([top - side, top + side, bottom]), scratch_colors[i])
