extends Control
## Icon of a vibecoding tool level (#138, UIX-012), drawn with Godot (no external art).
## Each level has its own shape, so it is recognized without its color or its name:
## I Optical Studio con Copassanger = an eye, II OpenVibe = a terminal prompt,
## III Vibex = a sparkle, IV Pointer con Clawd = a pointer with claw marks.
## -1 (no paid tool) = an unplugged cable. The backgrounds follow GDD p. 14: light,
## dark, gradient, intense gradient. The shapes are generic, not real logos.

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const SHAPES: Dictionary[int, StringName] = {-1: &"plug", 0: &"eye", 1: &"terminal", 2: &"sparkle", 3: &"pointer"}

## `tool_level` as in presentation_computer (0-3); -1 = no paid tool.
@export var level: int = 0:
	set(value):
		level = value
		queue_redraw()


func _init() -> void:
	name = "ToolIcon"
	custom_minimum_size = Vector2(46, 46)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shape drawn for the current level (tests, accessibility notes).
func get_shape() -> StringName:
	return SHAPES.get(level, &"plug")


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	var rect := Rect2((size - Vector2(side, side)) * 0.5, Vector2(side, side))
	var s: float = side / 46.0   # drawn on a 46 px grid, scaled
	var o: Vector2 = rect.position
	match get_shape():
		&"eye":
			_plate(rect, [Color(0.88, 0.94, 1.0), Color(0.88, 0.94, 1.0)])
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in 13:
				var t: float = float(i) / 12.0
				var x: float = lerpf(8, 38, t)
				var y: float = sin(t * PI) * 10.0
				top.append(o + Vector2(x, 23 - y) * s)
				bottom.append(o + Vector2(x, 23 + y) * s)
			var almond := PackedVector2Array(top)
			for i in range(bottom.size() - 2, 0, -1):
				almond.append(bottom[i])
			draw_colored_polygon(almond, Color.WHITE)
			draw_polyline(top, Palette.OUTLINE, 2.8 * s, true)
			draw_polyline(bottom, Palette.OUTLINE, 2.8 * s, true)
			draw_circle(o + Vector2(23, 23) * s, 6.5 * s, Color(0.184, 0.502, 0.929), true, -1.0, true)
			draw_circle(o + Vector2(23, 23) * s, 3.0 * s, Palette.OUTLINE, true, -1.0, true)
			draw_circle(o + Vector2(25, 21) * s, 1.4 * s, Color.WHITE, true, -1.0, true)
		&"terminal":
			_plate(rect, [Color(0.09, 0.1, 0.14), Color(0.09, 0.1, 0.14)])
			draw_rect(Rect2(o + Vector2(4, 4) * s, Vector2(38, 7) * s), Color(1, 1, 1, 0.12))
			for k in 3:
				draw_circle(o + Vector2(9 + k * 6, 7.5) * s, 1.6 * s, [Color(1, 0.42, 0.4), Color(1, 0.8, 0.3), Color(0.4, 0.85, 0.45)][k], true, -1.0, true)
			var green := Color(0.42, 0.95, 0.52)
			draw_polyline(PackedVector2Array([o + Vector2(11, 18) * s, o + Vector2(19, 25) * s, o + Vector2(11, 32) * s]), green, 3.6 * s, true)
			draw_line(o + Vector2(22, 33) * s, o + Vector2(34, 33) * s, green, 3.6 * s, true)
		&"sparkle":
			_plate(rect, [Color(0.635, 0.349, 0.969), Color(0.133, 0.827, 0.933)])
			_star(o + Vector2(21, 24) * s, 15.0 * s, 4.0 * s, Color.WHITE)
			_star(o + Vector2(34, 12) * s, 6.5 * s, 1.8 * s, Color(1, 1, 1, 0.9))
		&"pointer":
			_plate(rect, [Color(1.0, 0.55, 0.1), Color(0.95, 0.15, 0.6), Color(0.45, 0.1, 0.95)])
			var arrow := PackedVector2Array([Vector2(10, 7), Vector2(10, 33), Vector2(16, 27), Vector2(21, 38), Vector2(26, 36), Vector2(21, 25), Vector2(29, 25)])
			for i in arrow.size():
				arrow[i] = o + arrow[i] * s
			draw_colored_polygon(arrow, Color.WHITE)
			var outline := PackedVector2Array(arrow)
			outline.append(arrow[0])
			draw_polyline(outline, Palette.OUTLINE, 2.4 * s, true)
			for k in 3:   # claw marks
				draw_line(o + Vector2(30 + k * 4, 30) * s, o + Vector2(35 + k * 4, 41) * s, Palette.OUTLINE, 2.6 * s, true)
				draw_line(o + Vector2(30 + k * 4, 30) * s, o + Vector2(35 + k * 4, 41) * s, Color.WHITE, 1.2 * s, true)
		_:
			_plate(rect, [Color(0.86, 0.85, 0.9), Color(0.86, 0.85, 0.9)])
			var ink := Color(0.36, 0.34, 0.46)
			draw_line(o + Vector2(8, 30) * s, o + Vector2(17, 25) * s, ink, 3.0 * s, true)   # cable
			draw_rect(Rect2(o + Vector2(15, 18) * s, Vector2(9, 12) * s), ink)                # plug
			draw_line(o + Vector2(24, 21) * s, o + Vector2(28, 21) * s, ink, 2.4 * s)
			draw_line(o + Vector2(24, 27) * s, o + Vector2(28, 27) * s, ink, 2.4 * s)
			draw_rect(Rect2(o + Vector2(32, 16) * s, Vector2(6, 16) * s), Color(ink, 0.55))  # socket, apart


## Rounded plate with a diagonal gradient through [param colors] and the dark outline.
func _plate(rect: Rect2, colors: Array) -> void:
	var radius: float = rect.size.x * 0.24
	var points := PackedVector2Array()
	var tints := PackedColorArray()
	var corners: Array[Vector2] = [
		rect.position + Vector2(rect.size.x - radius, radius), rect.position + Vector2(rect.size.x - radius, rect.size.y - radius),
		rect.position + Vector2(radius, rect.size.y - radius), rect.position + Vector2(radius, radius),
	]
	for c in 4:
		for i in 7:
			var angle: float = -PI * 0.5 + (c + i / 6.0) * PI * 0.5
			var p: Vector2 = corners[c] + Vector2(cos(angle), sin(angle)) * radius
			points.append(p)
			var t: float = clampf(((p.x - rect.position.x) + (p.y - rect.position.y)) / (rect.size.x + rect.size.y), 0.0, 1.0)
			tints.append(_gradient(colors, t))
	draw_polygon(points, tints)
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	draw_polyline(closed, Palette.OUTLINE, maxf(2.0, rect.size.x / 18.0), true)


func _gradient(colors: Array, t: float) -> Color:
	if colors.size() == 1:
		return colors[0]
	var scaled: float = t * (colors.size() - 1)
	var i: int = mini(int(scaled), colors.size() - 2)
	return (colors[i] as Color).lerp(colors[i + 1], scaled - i)


func _star(center: Vector2, outer: float, inner: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var angle: float = -PI * 0.5 + i * PI * 0.25
		points.append(center + Vector2(cos(angle), sin(angle)) * (outer if i % 2 == 0 else inner))
	draw_colored_polygon(points, color)
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	draw_polyline(closed, Palette.OUTLINE, 1.6, true)
