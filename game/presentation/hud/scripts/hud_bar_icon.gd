extends Control
## Well-being icons drawn in code, reactive to the level of their bar.
## Redesign of 7/12 (user): a side-view brain with folds (dopamine) painted with the
## bar's own iridescent gradient, a moon with "z" in a lighter blue (sleep), a
## thermometer (stress, it used to be a bolt) and a thought cloud with its trailing
## bubbles (rumination); star for employee experience (#189).
## The glyph fills up from the bottom in sync with the bar ([member level]): the empty
## part is a dark shade of the colour, the filled part the colour itself (the
## thermometer reads like mercury). Low levels dim the glyph; near 100 % it glows.
## With [member badge] (the HUD) the glyph sits on a dark disc with a
## plain rim of its colour (no level arc on the rim since 7/12). Two debuff badges:
## [member debuff] (a down arrow: something is draining the bar) and [member capped]
## (a padlock: the bar's capacity is limited). With [member reduce_motion] the look
## follows the level but nothing moves.
## Team feedback of 7/12: the icons spoke another visual language than the bars. Since
## then the brain is rumination's (it fills like the bar's liquid, with the same waves),
## dopamine has a sparkle in the bar's iridescent gradient, and no icon moves on its own
## (no shaking thermometer, drooping moon or bobbing bubbles; the brain's sparks at 100 %
## stay, beating with the bar's shine): the row pushes its
## live state every frame ([member beat], [member gradient_phase], [member liquid_time]
## and the live [member color]) and the icon throbs, shines and reddens with its bar.

enum Kind { BRAIN, SLEEP, THERMOMETER, CLOUD, STAR, SPARK }  # STAR: employee experience (#189)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const CIRCLE_POINTS: int = 24
## Colour of the debuff badges (a red-purple, apart from every stat colour).
const DEBUFF_COLOR := Color(0.89, 0.24, 0.52)
## Level under which the glyph dims, and above which it glows and pulses.
const DIM_BELOW: float = 0.3
const GLOW_FROM: float = 0.8
## Vertical strips used to paint a gradient across the glyph.
const GRADIENT_STRIPS: int = 10

@export var kind: Kind = Kind.BRAIN:
	set(value):
		kind = value
		_glyph.clear()
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		color = value
		queue_redraw()
## Optional gradient painted across the filled glyph, left to right, drifting slowly
## (the dopamine brain takes the bar's iridescence). Null: plain [member color].
var gradient: Gradient = null:
	set(value):
		gradient = value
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
## 0-1 strength of a draining debuff (0 = none): down-arrow badge.
var debuff: float = 0.0:
	set(value):
		debuff = clampf(value, 0.0, 1.0)
		queue_redraw()
## The bar's capacity is limited: padlock badge (the arrow wins if both are on).
var capped: bool = false:
	set(value):
		capped = value
		queue_redraw()
var reduce_motion: bool = false
## Live beat of the bar's effect (0-1): stress pulse, rumination shine, dopamine shimmer.
var beat: float = 0.0:
	set(value):
		beat = clampf(value, 0.0, 1.0)
		queue_redraw()
## Phase of the bar's gradient drift, so the icon's colours slide with the bar's.
var gradient_phase: float = 0.0:
	set(value):
		gradient_phase = value
		queue_redraw()
## Time of the bar's liquid surface; >= 0 makes the fill line wave like the bar's.
var liquid_time: float = -1.0:
	set(value):
		liquid_time = value
		queue_redraw()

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


## Size of the glyph over its rest size: it grows with the bar's beat (tests).
func get_grow() -> float:
	return 1.0 + 0.08 * (0.0 if reduce_motion else beat)


## The glyph polygons in its 0-1 box (tests).
func get_glyph_polygons() -> Array[PackedVector2Array]:
	return _glyph_polygons()


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var center: Vector2 = size * 0.5
	var glow: float = get_glow()
	var pulse: float = 0.0 if reduce_motion else beat
	if badge:
		var r: float = s * 0.5
		if glow > 0.0:
			for i in 3:
				var k: float = float(i + 1) / 3.0
				draw_circle(center, r * (1.0 + 0.1 * k + 0.06 * pulse * glow), Color(color, 0.16 * glow * (1.0 - k * 0.6)), true, -1.0, true)
		draw_circle(center, r - 1.0, Color(Palette.TRACK, 0.94), true, -1.0, true)
		var base: Color = gradient.sample(fposmod(gradient_phase, 1.0)) if gradient != null else color
		var ring: Color = base.lerp(Color.WHITE, 0.25 * glow * pulse)
		ring.a = lerpf(0.55, 1.0, smoothstep(0.0, 0.6, level))
		draw_arc(center, r - 2.0, 0.0, TAU, 48, ring, 2.5 + 1.5 * pulse, true)
	var glyph_side: float = s * (0.7 if badge else 1.0)
	draw_set_transform_matrix(_glyph_transform(center, glyph_side))
	var polys: Array[PackedVector2Array] = _glyph_polygons()
	var bright: float = get_brightness()
	var lift: float = 0.25 * pulse
	var empty_color: Color = color.darkened(0.45)
	for poly in polys:
		if gradient != null:
			_fill_part(poly, _bounds(polys), 0.42, 0.0)
		else:
			draw_colored_polygon(poly, empty_color)
	var bounds: Rect2 = _bounds(polys)
	var line_y: float = bounds.end.y - level * bounds.size.y
	if level > 0.0:
		var below := PackedVector2Array([Vector2(-1, line_y), Vector2(2, line_y), Vector2(2, 2), Vector2(-1, 2)])
		if liquid_time >= 0.0 and level < 0.999:
			# The same wavy surface as the rumination bar's liquid.
			below = PackedVector2Array([Vector2(-1, 2)])
			for k in 13:
				var x: float = -1.0 + 3.0 * k / 12.0
				below.append(Vector2(x, line_y + sin(x * 14.0 + liquid_time * 2.0) * 0.025))
			below.append(Vector2(2, 2))
		for poly in polys:
			var parts: Array[PackedVector2Array] = [poly]
			if level < 0.999:
				parts = Geometry2D.intersect_polygons(poly, below)
			for part in parts:
				if part.size() >= 3:
					_fill_part(part, bounds, bright, lift)
	_draw_details()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if debuff > 0.0:
		_draw_arrow_badge(s, center)
	elif capped:
		_draw_lock_badge(s, center)


## Paints one filled piece: the plain colour, or the drifting gradient in strips.
func _fill_part(part: PackedVector2Array, bounds: Rect2, bright: float, lift: float) -> void:
	if gradient == null:
		draw_colored_polygon(part, _shade(color, bright, lift))
		return
	var drift: float = gradient_phase
	var step: float = bounds.size.x / GRADIENT_STRIPS
	for i in GRADIENT_STRIPS:
		var x0: float = bounds.position.x + i * step
		var strip := PackedVector2Array([Vector2(x0, -1), Vector2(x0 + step + 0.002, -1), Vector2(x0 + step + 0.002, 2), Vector2(x0, 2)])
		for piece in Geometry2D.intersect_polygons(part, strip):
			if piece.size() < 3:
				continue
			var colors := PackedColorArray()
			for p in piece:
				var u: float = fposmod((p.x - bounds.position.x) / maxf(bounds.size.x, 0.001) * 0.6 + drift, 1.0)
				colors.append(_shade(gradient.sample(u), bright, lift))
			draw_polygon(piece, colors)


static func _shade(base: Color, bright: float, lift: float) -> Color:
	return base.darkened(1.0 - bright).lerp(Color.WHITE, lift)


func _glyph_transform(center: Vector2, side: float) -> Transform2D:
	var offset := Vector2.ZERO
	var angle: float = 0.0
	# The glyph grows with the beat, as the bar does.
	var grow: float = get_grow()
	return Transform2D().translated(-Vector2(0.5, 0.5)).scaled(Vector2.ONE * side * grow).rotated(angle).translated(center + offset)


func _draw_details() -> void:
	var ink := Color(Palette.TRACK, 0.75)
	match kind:
		Kind.BRAIN:
			# Folds: soft wavy grooves across the lobes, the lateral fissure and the
			# line between cerebrum and cerebellum.
			for groove: Vector4 in [Vector4(0.22, 0.34, 0.5, 0.0), Vector4(0.2, 0.47, 0.62, 1.3),
					Vector4(0.52, 0.22, 0.32, 2.1), Vector4(0.56, 0.38, 0.3, 0.7)]:
				draw_polyline(_wave(Vector2(groove.x, groove.y), groove.z, groove.w), ink, 0.035, true)
			draw_polyline(PackedVector2Array([Vector2(0.24, 0.6), Vector2(0.38, 0.56), Vector2(0.52, 0.59), Vector2(0.6, 0.64)]), ink, 0.04, true)
			draw_polyline(PackedVector2Array([Vector2(0.6, 0.66), Vector2(0.7, 0.62), Vector2(0.82, 0.62)]), ink, 0.03, true)
			# Sparks around the brain while its bar shines at 100 %, beating with the shine.
			var glow: float = get_glow()
			if glow > 0.0 and beat > 0.0:
				var spark: Color = color.lerp(Color.WHITE, 0.35)
				for i in 6:
					var a: float = -PI * 0.5 + i * TAU / 6.0 + gradient_phase
					var from: Vector2 = Vector2(0.5, 0.48) + Vector2.from_angle(a) * 0.66
					var to: Vector2 = Vector2(0.5, 0.48) + Vector2.from_angle(a) * (0.8 + 0.18 * beat)
					draw_line(from, to, Color(spark, glow * (0.5 + 0.5 * beat)), 0.075, true)
		Kind.THERMOMETER:
			# Scale ticks beside the tube and a shine down the glass.
			var tick := Color(Palette.TEXT, 0.8)
			for i in 4:
				var y: float = 0.2 + i * 0.12
				draw_line(Vector2(0.64, y), Vector2(0.64 + (0.12 if i % 2 == 0 else 0.07), y), tick, 0.04, true)
			draw_line(Vector2(0.455, 0.14), Vector2(0.455, 0.6), Color(1, 1, 1, 0.35), 0.035, true)
		Kind.CLOUD:
			# The trailing bubbles light up as it fills.
			for i in 2:
				var r: float = 0.09 if i == 0 else 0.06
				var p: Vector2 = Vector2(0.28, 0.72) if i == 0 else Vector2(0.14, 0.86)
				var lit: bool = level >= (0.15 if i == 0 else 0.05)
				var tint: Color = _shade(color, get_brightness(), 0.0) if lit else color.darkened(0.45)
				draw_circle(p, r, tint, true, -1.0, false)  # glyph space: no 1-unit AA feather


func _draw_arrow_badge(s: float, center: Vector2) -> void:
	var r: float = s * 0.19
	var p: Vector2 = _badge_disc(s, center, r)
	var w: float = r * 0.42
	var arrow := PackedVector2Array([
		p + Vector2(-w * 0.45, -r * 0.6), p + Vector2(w * 0.45, -r * 0.6), p + Vector2(w * 0.45, 0.0),
		p + Vector2(w * 1.2, 0.0), p + Vector2(0.0, r * 0.7), p + Vector2(-w * 1.2, 0.0), p + Vector2(-w * 0.45, 0.0),
	])
	draw_colored_polygon(arrow, Palette.TEXT)


func _draw_lock_badge(s: float, center: Vector2) -> void:
	var r: float = s * 0.19
	var p: Vector2 = _badge_disc(s, center, r)
	var body := Rect2(p + Vector2(-r * 0.48, -r * 0.08), Vector2(r * 0.96, r * 0.7))
	draw_arc(p + Vector2(0, -r * 0.1), r * 0.3, PI, TAU, 10, Palette.TEXT, maxf(r * 0.16, 1.5), true)
	draw_rect(body, Palette.TEXT)


func _badge_disc(s: float, center: Vector2, r: float) -> Vector2:
	var p: Vector2 = center + Vector2(s * 0.34, s * 0.32)
	var blink: float = 0.0 if reduce_motion else 0.5 + 0.5 * sin(_time * TAU * 1.2)
	draw_circle(p, r + 1.5, Color(Palette.OUTLINE, 0.9), true, -1.0, true)
	draw_circle(p, r, DEBUFF_COLOR.lerp(Color.WHITE, 0.2 * blink), true, -1.0, true)
	return p


## The glyph as filled polygons in a 0-1 box (cached per kind).
func _glyph_polygons() -> Array[PackedVector2Array]:
	if not _glyph.is_empty():
		return _glyph
	match kind:
		Kind.BRAIN:
			# A bumpy oval cerebrum (gyri on its rim), the cerebellum under its back
			# and the brain stem, merged into one silhouette.
			var cerebrum := PackedVector2Array()
			for i in 64:
				var a: float = TAU * i / 64.0
				var bump: float = 1.0 + 0.045 * absf(sin(a * 6.0))
				cerebrum.append(Vector2(0.5, 0.42) + Vector2(cos(a) * 0.42, sin(a) * 0.3) * bump)
			_glyph.append(_merge([cerebrum, _circle(Vector2(0.7, 0.66), 0.13), _round_rect(Rect2(0.49, 0.6, 0.11, 0.3), 0.05)]))
		Kind.SLEEP:
			var moon: Array[PackedVector2Array] = Geometry2D.clip_polygons(_circle(Vector2(0.44, 0.56), 0.38), _circle(Vector2(0.64, 0.42), 0.32))
			_glyph.append_array(moon)
			_glyph.append_array(_z_shape(Vector2(0.6, 0.1), 0.2, 0.06))
			_glyph.append_array(_z_shape(Vector2(0.8, 0.34), 0.12, 0.045))
		Kind.THERMOMETER:
			_glyph.append(_merge([_round_rect(Rect2(0.41, 0.06, 0.18, 0.66), 0.09), _circle(Vector2(0.5, 0.78), 0.17)]))
		Kind.CLOUD:
			var puffs: Array[PackedVector2Array] = []
			for puff: Vector3 in [Vector3(0.44, 0.42, 0.16), Vector3(0.6, 0.31, 0.2), Vector3(0.78, 0.41, 0.16),
					Vector3(0.64, 0.52, 0.15), Vector3(0.47, 0.53, 0.13), Vector3(0.84, 0.52, 0.1)]:
				puffs.append(_circle(Vector2(puff.x, puff.y), puff.z))
			_glyph.append(_merge(puffs))
		Kind.SPARK:
			# A four-point sparkle and a small one beside it (dopamine).
			_glyph.append(_sparkle(Vector2(0.44, 0.56), 0.4, 0.17))
			_glyph.append(_sparkle(Vector2(0.8, 0.2), 0.17, 0.07))
		Kind.STAR:
			var points := PackedVector2Array()
			for i in 10:
				var r: float = 0.48 if i % 2 == 0 else 0.2
				var a: float = -PI * 0.5 + i * PI / 5.0
				points.append(Vector2(0.5, 0.52) + Vector2(cos(a), sin(a)) * r)
			_glyph.append(points)
	return _glyph


## Union of overlapping shapes, keeping the outer outline (no holes in these glyphs).
static func _merge(parts: Array[PackedVector2Array]) -> PackedVector2Array:
	var shape: PackedVector2Array = parts[0]
	for i in range(1, parts.size()):
		var merged: Array[PackedVector2Array] = Geometry2D.merge_polygons(shape, parts[i])
		var best: PackedVector2Array = shape
		for poly in merged:
			if _area(poly) > _area(best):  # the outline; holes are always smaller
				best = poly
		shape = best
	return shape


static func _area(poly: PackedVector2Array) -> float:
	var a: float = 0.0
	for i in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) * 0.5


## A soft wavy groove of [param length] starting at [param from], phase [param phase].
static func _wave(from: Vector2, length: float, phase: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 9:
		var t: float = float(k) / 8.0
		points.append(from + Vector2(t * length, sin(t * TAU * 1.5 + phase) * 0.035))
	return points


static func _sparkle(c: Vector2, r: float, waist: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 16:
		var a: float = -PI * 0.5 + i * TAU / 16.0
		var k: float = r if i % 4 == 0 else (waist * 1.25 if i % 2 == 0 else waist)
		points.append(c + Vector2(cos(a), sin(a)) * k)
	return points


static func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_POINTS:
		var a: float = TAU * i / CIRCLE_POINTS
		points.append(c + Vector2(cos(a), sin(a)) * r)
	return points


static func _round_rect(rect: Rect2, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners: Array[Vector2] = [rect.end - Vector2(r, r), Vector2(rect.position.x + r, rect.end.y - r),
		rect.position + Vector2(r, r), Vector2(rect.end.x - r, rect.position.y + r)]
	for c in 4:
		for k in 7:
			var a: float = c * PI * 0.5 + k * PI / 12.0
			points.append(corners[c] + Vector2(cos(a), sin(a)) * r)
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
