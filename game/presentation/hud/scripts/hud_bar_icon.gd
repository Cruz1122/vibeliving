extends Control
## Well-being icons drawn in code, reactive to the level of their bar (team redesign,
## 12/12): brain (dopamine), moon with "z" (sleep), lightning (stress), thought cloud
## (rumination), star (employee experience, #189). Each stat keeps its approved colour.
## The glyph fills up from the bottom in sync with the bar ([member level]): the empty
## part is a dark shade of the colour, the filled part the colour itself. Low levels dim
## the glyph; near 100 % it glows and pulses. Per stat: the dopamine brain throws sparks
## near full, the sleep moon (with its "z") droops when low, the
## stress bolt gets agitated (shakes, sparks) near 100 %, the rumination bubbles swirl
## faster as it fills. A thin arc inside the disc rim also follows the level. With [member badge] (the HUD) the glyph sits on a dark disc with a
## rim of its colour, at the left end of the bar. [member debuff] adds a small down-arrow
## badge. With [member reduce_motion] the look follows the level but nothing moves.

enum Kind { BRAIN, SLEEP, LIGHTNING, CLOUD, STAR }  # STAR: employee experience (#189)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CIRCLE_POINTS: int = 22
## Colour of the debuff badge and pulse (a red-purple, apart from every stat colour).
const DEBUFF_COLOR := Color(0.89, 0.24, 0.52)
## Level under which the glyph dims, and above which it glows and pulses.
const DIM_BELOW: float = 0.3
const GLOW_FROM: float = 0.8

@export var kind: Kind = Kind.BRAIN:
	set(value):
		kind = value
		_glyph.clear()
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Level of the bar, 0-1.
var level: float = 1.0:
	set(value):
		level = clampf(value, 0.0, 1.0)
		queue_redraw()
## Draws the dark disc and the coloured rim behind the glyph (HUD rows).
var badge: bool = false:
	set(value):
		badge = value
		queue_redraw()
## 0-1 strength of an active debuff (0 = none).
var debuff: float = 0.0:
	set(value):
		debuff = clampf(value, 0.0, 1.0)
		queue_redraw()
var reduce_motion: bool = false

var _time: float = 0.0
var _glyph: Array[PackedVector2Array] = []


func _process(delta: float) -> void:
	if reduce_motion or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


## How bright the glyph is drawn (0.55 when empty, 1 from DIM_BELOW; tests).
func get_brightness() -> float:
	return lerpf(0.55, 1.0, smoothstep(0.0, DIM_BELOW, level))


## Strength of the glow (0 below GLOW_FROM, 1 at 100 %; tests).
func get_glow() -> float:
	return smoothstep(GLOW_FROM, 1.0, level)


## Stress agitation (0-1; tests).
func get_agitation() -> float:
	return smoothstep(0.7, 1.0, level) if kind == Kind.LIGHTNING else 0.0


## Sleep droop (0-1, 1 when the bar is empty; tests).
func get_droop() -> float:
	return 1.0 - smoothstep(0.1, 0.6, level) if kind == Kind.SLEEP else 0.0


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var center: Vector2 = size * 0.5
	var glow: float = get_glow()
	var pulse: float = 0.0 if reduce_motion else 0.5 + 0.5 * sin(_time * lerpf(2.0, 5.5, glow) * TAU * 0.5)
	if badge:
		var r: float = s * 0.5
		if glow > 0.0:
			for i in 3:
				var k: float = float(i + 1) / 3.0
				draw_circle(center, r * (1.0 + 0.1 * k + 0.06 * pulse * glow), Color(color, 0.16 * glow * (1.0 - k * 0.6)), true, -1.0, true)
		draw_circle(center, r - 1.0, Color(Palette.TRACK, 0.94), true, -1.0, true)
		var ring: Color = color.lerp(Color.WHITE, 0.25 * glow * pulse)
		ring.a = lerpf(0.45, 1.0, smoothstep(0.0, 0.6, level))
		draw_arc(center, r - 2.0, 0.0, TAU, 48, ring, 2.5, true)
		# A thin arc on the rim shows the level too, starting at the bottom.
		if level > 0.0:
			draw_arc(center, r - 5.5, PI * 0.5, PI * 0.5 + TAU * level, 40, Color(color, 0.55), 2.0, true)
	var glyph_side: float = s * (0.58 if badge else 1.0)
	var xf: Transform2D = _glyph_transform(center, glyph_side)
	draw_set_transform_matrix(xf)
	var polys: Array[PackedVector2Array] = _glyph_polygons()
	var bright: float = get_brightness()
	var empty_color: Color = color.darkened(0.5)
	var fill_color: Color = color.darkened(1.0 - bright).lerp(Color.WHITE, 0.18 * glow * pulse)
	for poly in polys:
		draw_colored_polygon(poly, empty_color)
	var bounds: Rect2 = _bounds(polys)
	var line_y: float = bounds.end.y - level * bounds.size.y
	var below := PackedVector2Array([Vector2(-1, line_y), Vector2(2, line_y), Vector2(2, 2), Vector2(-1, 2)])
	if level >= 0.999:
		for poly in polys:
			draw_colored_polygon(poly, fill_color)
	elif level > 0.0:
		for poly in polys:
			for part in Geometry2D.intersect_polygons(poly, below):
				if part.size() >= 3:
					draw_colored_polygon(part, fill_color)
	_draw_details(fill_color, glow, pulse)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if debuff > 0.0:
		_draw_debuff_badge(s, center)


func _glyph_transform(center: Vector2, side: float) -> Transform2D:
	var offset := Vector2.ZERO
	var angle: float = 0.0
	var agitation: float = get_agitation()
	if agitation > 0.0 and not reduce_motion:
		offset = Vector2(sin(_time * 41.0), cos(_time * 33.0)) * side * 0.05 * agitation
		angle = sin(_time * 27.0) * 0.14 * agitation
	var droop: float = get_droop()
	if droop > 0.0:
		angle += 0.45 * droop
		offset.y += side * 0.06 * droop
	return Transform2D().translated(-Vector2(0.5, 0.5)).scaled(Vector2.ONE * side).rotated(angle).translated(center + offset)


func _draw_details(fill_color: Color, glow: float, pulse: float) -> void:
	var ink: Color = Color(Palette.TRACK, 0.85)
	match kind:
		Kind.BRAIN:
			draw_line(Vector2(0.5, 0.2), Vector2(0.5, 0.8), ink, 0.05, true)
			draw_arc(Vector2(0.32, 0.46), 0.1, PI * 0.2, PI * 1.2, 8, ink, 0.04, true)
			draw_arc(Vector2(0.68, 0.46), 0.1, -PI * 0.2, PI * 0.8, 8, ink, 0.04, true)
			if glow > 0.0:
				for i in 6:
					var a: float = -PI * 0.5 + i * TAU / 6.0 + (0.0 if reduce_motion else _time * 0.6)
					var from: Vector2 = Vector2(0.5, 0.5) + Vector2.from_angle(a) * 0.5
					var to: Vector2 = Vector2(0.5, 0.5) + Vector2.from_angle(a) * (0.58 + 0.08 * pulse)
					draw_line(from, to, Color(fill_color, glow), 0.05, true)
		Kind.LIGHTNING:
			var agitation: float = get_agitation()
			if agitation > 0.0:
				for i in 4:
					var phase: float = 0.0 if reduce_motion else _time * 9.0 + i * 1.7
					var a: float = i * TAU / 4.0 + 0.6 + sin(phase) * 0.3
					var from: Vector2 = Vector2(0.5, 0.5) + Vector2.from_angle(a) * 0.46
					var to: Vector2 = from + Vector2.from_angle(a) * 0.12 * (0.5 + 0.5 * sin(phase * 1.3))
					draw_line(from, to, Color(fill_color, agitation), 0.05, true)
		Kind.CLOUD:
			var swirl: float = 0.0 if reduce_motion else _time * lerpf(0.4, 2.4, level)
			for i in 2:
				var a: float = swirl + i * PI
				var p: Vector2 = Vector2(0.2, 0.86) + Vector2(cos(a), sin(a) * 0.5) * 0.06
				draw_circle(p, 0.05 - i * 0.015, fill_color if level > 0.15 else color.darkened(0.5), true, -1.0, true)


func _draw_debuff_badge(s: float, center: Vector2) -> void:
	var r: float = s * 0.19
	var p: Vector2 = center + Vector2(s * 0.34, s * 0.32)
	var beat: float = 0.0 if reduce_motion else 0.5 + 0.5 * sin(_time * TAU * 1.2)
	draw_circle(p, r + 1.5, Color(Palette.OUTLINE, 0.9), true, -1.0, true)
	draw_circle(p, r, DEBUFF_COLOR.lerp(Color.WHITE, 0.2 * beat), true, -1.0, true)
	var w: float = r * 0.42
	var arrow := PackedVector2Array([
		p + Vector2(-w * 0.45, -r * 0.6), p + Vector2(w * 0.45, -r * 0.6), p + Vector2(w * 0.45, 0.0),
		p + Vector2(w * 1.2, 0.0), p + Vector2(0.0, r * 0.7), p + Vector2(-w * 1.2, 0.0), p + Vector2(-w * 0.45, 0.0),
	])
	draw_colored_polygon(arrow, Palette.TEXT)


## The glyph as filled polygons in a 0-1 box (cached per kind).
func _glyph_polygons() -> Array[PackedVector2Array]:
	if not _glyph.is_empty():
		return _glyph
	match kind:
		Kind.BRAIN:
			for lobe: Vector3 in [Vector3(0.3, 0.42, 0.21), Vector3(0.5, 0.31, 0.22), Vector3(0.7, 0.42, 0.21),
					Vector3(0.34, 0.63, 0.2), Vector3(0.66, 0.63, 0.2), Vector3(0.5, 0.56, 0.22), Vector3(0.5, 0.76, 0.12)]:
				_glyph.append(_circle(Vector2(lobe.x, lobe.y), lobe.z))
		Kind.SLEEP:
			var moon: Array[PackedVector2Array] = Geometry2D.clip_polygons(_circle(Vector2(0.44, 0.56), 0.38), _circle(Vector2(0.64, 0.42), 0.32))
			_glyph.append_array(moon)
			_glyph.append_array(_z_shape(Vector2(0.6, 0.1), 0.2, 0.06))
			_glyph.append_array(_z_shape(Vector2(0.8, 0.34), 0.12, 0.045))
		Kind.LIGHTNING:
			_glyph.append(PackedVector2Array([
				Vector2(0.6, 0.02), Vector2(0.18, 0.56), Vector2(0.45, 0.56), Vector2(0.34, 0.98),
				Vector2(0.82, 0.4), Vector2(0.55, 0.4), Vector2(0.7, 0.02),
			]))
		Kind.CLOUD:
			for puff: Vector3 in [Vector3(0.3, 0.46, 0.2), Vector3(0.5, 0.34, 0.25), Vector3(0.72, 0.44, 0.2),
					Vector3(0.48, 0.56, 0.22), Vector3(0.68, 0.58, 0.17), Vector3(0.3, 0.6, 0.15)]:
				_glyph.append(_circle(Vector2(puff.x, puff.y), puff.z))
		Kind.STAR:
			var points := PackedVector2Array()
			for i in 10:
				var r: float = 0.48 if i % 2 == 0 else 0.2
				var a: float = -PI * 0.5 + i * PI / 5.0
				points.append(Vector2(0.5, 0.52) + Vector2(cos(a), sin(a)) * r)
			_glyph.append(points)
	return _glyph


static func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_POINTS:
		var a: float = TAU * i / CIRCLE_POINTS
		points.append(c + Vector2(cos(a), sin(a)) * r)
	return points


static func _z_shape(top_left: Vector2, w: float, thickness: float) -> Array[PackedVector2Array]:
	var line := PackedVector2Array([top_left, top_left + Vector2(w, 0), top_left + Vector2(0, w), top_left + Vector2(w, w)])
	return Geometry2D.offset_polyline(line, thickness * 0.5, Geometry2D.JOIN_MITER, Geometry2D.END_SQUARE)


static func _bounds(polys: Array[PackedVector2Array]) -> Rect2:
	var rect := Rect2()
	var first: bool = true
	for poly in polys:
		for p in poly:
			if first:
				rect = Rect2(p, Vector2.ZERO)
				first = false
			else:
				rect = rect.expand(p)
	return rect
