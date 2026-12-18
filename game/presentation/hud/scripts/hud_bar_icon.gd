extends Control
## Well-being icons drawn in code, reactive to the level of their bar.
## Redesign of 7/12 (user): "no silly icons, and figures like ours, not circles". The
## HUD badge is a glass figure of the quick access slots (hud_quick_shape.gd: rounded
## heptagon, hexagon, pentagon or rhombus, tinted with the bar's colour, a light rim
## and a soft sheen) holding one bold, plain glyph:
## - dopamine (reward): a trophy;
## - rumination (overthinking): a head in profile with a spiral looping inside it;
## - sleep (tiredness): a crescent moon;
## - stress (pressure): a pressure gauge whose dial fills and whose needle turns with
##   the level.
## Kind keeps its old names and order (hud.tscn stores the numbers and the employee
## panel the names): BRAIN is now the head, SPARK the trophy, THERMOMETER the gauge.
## All four glyphs share one style (user, 7/12): the same light ink tinted by the bar,
## fitted to the same margin inside the figure and drawn whole at full brightness: the
## bar already shows the level, so the glyph never acts as a second gauge (user, 8/12).
## Near 100 % it glows. Two
## debuff badges, on a small round glass chip: [member debuff] (a down arrow: something is
## draining the bar) and [member capped] (a padlock: the bar's capacity is limited).
## With [member reduce_motion] the look follows the level but nothing moves.
## No icon moves on its own: the row pushes its live state every frame ([member beat],
## [member gradient_phase] and the live [member color]) and the
## icon throbs, shines and reddens with its bar; the head throws sparks while the
## rumination bar shines at 100 %.
## Everything is drawn in screen space (not under a scaled canvas transform) so the
## antialiased edges stay one pixel wide at any ui scale.

enum Kind { BRAIN, SLEEP, THERMOMETER, CLOUD, STAR, SPARK }  # STAR: employee experience (#189)

const Palette = preload("res://game/presentation/theme/scripts/palette.gd")
const QuickShape = preload("res://game/presentation/hud/scripts/hud_quick_shape.gd")
const CIRCLE_POINTS: int = 40
## Colour of the debuff badges (a red-purple, apart from every stat colour).
const DEBUFF_COLOR := Color(0.89, 0.24, 0.52)
## Level above which the glyph glows and pulses.
const GLOW_FROM: float = 0.8
## Badge figure of each glyph (the quick access figures, never the circle). The HUD
## softens them into pebbles ([constant SOFTEN]): every side bulges into a curve, so the
## badge keeps its identity without a single straight edge (user, 8/12).
const FIGURES: Dictionary = {
	Kind.SPARK: QuickShape.Kind.HEPTAGON,
	Kind.BRAIN: QuickShape.Kind.HEXAGON,
	Kind.SLEEP: QuickShape.Kind.RHOMBUS,
	Kind.THERMOMETER: QuickShape.Kind.PENTAGON,
	Kind.CLOUD: QuickShape.Kind.HEXAGON,
	Kind.STAR: QuickShape.Kind.PENTAGON,
}
## Longest side of the glyph's own bounds over the badge side, per figure: every glyph
## is fitted to its real outline and centred, so all four keep the same margin to the
## rim (the rhombus and the pentagon hold a smaller square than the heptagon).
const GLYPH_SIDE: Dictionary = {
	QuickShape.Kind.HEPTAGON: 0.5,
	QuickShape.Kind.HEXAGON: 0.5,
	QuickShape.Kind.PENTAGON: 0.46,
	QuickShape.Kind.RHOMBUS: 0.42,
}
## Optical centre of each figure below its geometric centre, as a share of the side
## (the pentagon's mass sits low).
const GLYPH_DROP: Dictionary = {QuickShape.Kind.PENTAGON: 0.03}
## One ink for every glyph: the light text colour with a touch of the bar's colour; the
## empty part is the same ink, faint.
const INK_TINT: float = 0.3
## How far each figure's sides bulge toward its circumscribed circle (0 = the quick
## access polygon, 1 = a circle).
const SOFTEN: float = 0.65
## Pressure gauge: hub, dial radius, dial thickness and the dial's sweep (y down).
const GAUGE_HUB := Vector2(0.5, 0.6)
const GAUGE_RADIUS: float = 0.36
const GAUGE_THICK: float = 0.24
const GAUGE_FROM: float = PI * 0.82
const GAUGE_SWEEP: float = PI * 1.36
## Smallest change of [member beat] (1/256) and of [member gradient_phase] (1/1024 of a
## turn of the gradient) worth a redraw: below it no colour or size changes by a whole
## 8-bit step or a hundredth of a pixel.
const VISIBLE_STEP: float = 1.0 / 256.0
const PHASE_STEP: float = 1.0 / 1024.0

class _BadgeMeshBundle extends RefCounted:
	var fill: ArrayMesh
	var sheen: ArrayMesh
	var inner: ArrayMesh
	var rim: ArrayMesh

static var _badge_cache: Dictionary = {}

@export var kind: Kind = Kind.BRAIN:
	set(value):
		if value == kind:
			return
		kind = value
		_glyph.clear()
		queue_redraw()
@export var color: Color = Color.WHITE:
	set(value):
		if value.is_equal_approx(color):
			return
		color = value
		queue_redraw()
## Optional bar gradient: the badge and the ink take its colour at [member
## gradient_phase] (the dopamine trophy follows the bar's iridescence). Null: [member color].
var gradient: Gradient = null:
	set(value):
		if value == gradient:
			return
		gradient = value
		queue_redraw()
## Level of the bar, 0-1.
var level: float = 1.0:
	set(value):
		var clamped: float = clampf(value, 0.0, 1.0)
		if clamped == level:
			return
		level = clamped
		queue_redraw()
## Draws the glass figure behind the glyph (HUD rows).
var badge: bool = false:
	set(value):
		if value == badge:
			return
		badge = value
		queue_redraw()
## 0-1 strength of a draining debuff (0 = none): down-arrow badge.
var debuff: float = 0.0:
	set(value):
		var clamped: float = clampf(value, 0.0, 1.0)
		if clamped == debuff:
			return
		debuff = clamped
		_sync_process()
		queue_redraw()
## The bar's capacity is limited: padlock badge (the arrow wins if both are on).
var capped: bool = false:
	set(value):
		if value == capped:
			return
		capped = value
		_sync_process()
		queue_redraw()
var reduce_motion: bool = false:
	set(value):
		if reduce_motion == value:
			return
		reduce_motion = value
		_sync_process()
		queue_redraw()
## Live beat of the bar's effect (0-1): stress pulse, rumination shine, dopamine shimmer.
## The row pushes it every frame; the icon redraws only when the change can be seen.
var beat: float = 0.0:
	set(value):
		beat = clampf(value, 0.0, 1.0)
		# Reaching or leaving exactly 0 always redraws: the rumination sparks only exist
		# while the beat is above 0, however small.
		if absf(beat - _beat_drawn) >= VISIBLE_STEP or (beat == 0.0) != (_beat_drawn == 0.0):
			_beat_drawn = beat
			queue_redraw()
## Phase of the bar's gradient drift, so the icon's colours slide with the bar's.
var gradient_phase: float = 0.0:
	set(value):
		gradient_phase = value
		if absf(gradient_phase - _phase_drawn) >= PHASE_STEP:
			_phase_drawn = gradient_phase
			queue_redraw()
var _time: float = 0.0
## Values the icon was last drawn with, to skip redraws of changes below what shows.
var _beat_drawn: float = 0.0
var _phase_drawn: float = 0.0
var _glyph: Array[PackedVector2Array] = []
## Glyph box (0-1) to screen, set at the start of every draw.
var _xf := Transform2D.IDENTITY
var _side: float = 1.0
var _badge_key: String = ""
var _badge_bundle: _BadgeMeshBundle = null
var _badge_composite_key: String = ""
var _badge_composite: ArrayMesh = null
var _redraw_count: int = 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_process()


func _sync_process() -> void:
	var needs_blink: bool = is_visible_in_tree() and not reduce_motion and (debuff > 0.0 or capped)
	set_process(needs_blink)


func _process(delta: float) -> void:
	# Only the blinking debuff and capacity chip moves on its own; everything else is
	# pushed by the row and redraws through the setters.
	if reduce_motion or (debuff <= 0.0 and not capped) or not is_visible_in_tree():
		return
	_time += delta
	queue_redraw()


## Number of _draw() executions performed by this icon (tests).
func get_redraw_count() -> int:
	return _redraw_count


## How bright the glyph is drawn: always full, so the figure stays readable at any
## level (tests).
func get_brightness() -> float:
	return 1.0


## Strength of the glow (0 below GLOW_FROM, 1 at 100 %; tests).
func get_glow() -> float:
	return smoothstep(GLOW_FROM, 1.0, level)


## Size of the glyph over its rest size: it grows with the bar's beat (tests).
func get_grow() -> float:
	return 1.0 + 0.08 * (0.0 if reduce_motion else beat)


## The glyph polygons in its 0-1 box (tests).
func get_glyph_polygons() -> Array[PackedVector2Array]:
	return _glyph_polygons()


## Quick access figure of the badge (a hud_quick_shape.gd Kind; tests).
func get_figure() -> int:
	return FIGURES[kind]


## Outline of the badge figure in local coordinates (tests).
func get_badge_outline() -> PackedVector2Array:
	return _figure_outline(size * 0.5, minf(size.x, size.y) * 0.5 - 1.0, get_figure())


func _draw() -> void:
	_redraw_count += 1
	var s: float = minf(size.x, size.y)
	if s < 2.0:
		return
	var center: Vector2 = size * 0.5
	var glow: float = get_glow()
	var pulse: float = 0.0 if reduce_motion else beat
	if badge:
		_draw_badge(s, center, glow, pulse)
	var polys: Array[PackedVector2Array] = _glyph_polygons()
	var bounds: Rect2 = _bounds(polys)
	var figure: int = get_figure()
	var fit: float = (s * GLYPH_SIDE[figure] if badge else s) * get_grow()
	_side = fit / maxf(maxf(bounds.size.x, bounds.size.y), 0.001)
	var middle: Vector2 = center + Vector2(0.0, s * GLYPH_DROP.get(figure, 0.0) if badge else 0.0)
	_xf = Transform2D().translated(-bounds.get_center()).scaled(Vector2.ONE * _side).translated(middle)
	var bright: float = get_brightness()
	var lift: float = 0.25 * pulse
	var ink: Color = _ink()
	for poly in polys:
		_fill(poly, _shade(ink, bright, lift))
	_draw_details(bright)
	if debuff > 0.0:
		_draw_arrow_badge(s, center)
	elif capped:
		_draw_lock_badge(s, center)


## The glass figure: halo near 100 %, a dark body (it sits over the bar's left cap, so
## the tint alone would show the bar through it), the tinted glass, a darker core, a
## sheen on the upper part and the rim in the bar's colour.
func _draw_badge(s: float, center: Vector2, glow: float, pulse: float) -> void:
	var base: Color = gradient.sample(fposmod(gradient_phase, 1.0)) if gradient != null else color
	var rim_width: float = 2.5 + 1.5 * pulse
	var bundle: _BadgeMeshBundle = _get_or_build_badge(s, rim_width)
	if bundle == null or bundle.fill == null:
		return
	var xform := Transform2D(0.0, center)
	var meshes: Array[ArrayMesh] = []
	var transforms: Array[Transform2D] = []
	var colors: Array[Color] = []
	if glow > 0.0:
		for i in 3:
			var k: float = float(i + 1) / 3.0
			var halo_scale: float = 1.0 + 0.1 * k + 0.06 * pulse * glow
			meshes.append(bundle.fill)
			transforms.append(xform.scaled_local(Vector2(halo_scale, halo_scale)))
			colors.append(Color(base, 0.16 * glow * (1.0 - k * 0.6)))
	meshes.append(bundle.fill)
	transforms.append(xform)
	colors.append(Color(Palette.TRACK, 0.72))
	meshes.append(bundle.fill)
	transforms.append(xform)
	colors.append(Color(base, QuickShape.FILL_ALPHA))
	meshes.append(bundle.fill)
	transforms.append(xform.scaled_local(Vector2(0.78, 0.78)))
	colors.append(Color(base.darkened(0.5), 0.12))
	if bundle.sheen != null:
		meshes.append(bundle.sheen)
		transforms.append(xform)
		colors.append(Color(1, 1, 1, QuickShape.SHEEN_ALPHA))
	if bundle.inner != null:
		meshes.append(bundle.inner)
		transforms.append(xform)
		colors.append(Color(1, 1, 1, 0.1))
	var ring: Color = base.lightened(0.15).lerp(Color.WHITE, 0.25 * glow * pulse)
	ring.a = lerpf(0.55, 1.0, smoothstep(0.0, 0.6, level))
	if bundle.rim != null:
		meshes.append(bundle.rim)
		transforms.append(xform)
		colors.append(ring)
	var composite_key: String = "%s:%s:%s:%s:%s" % [
		_badge_key,
		base.to_html(true),
		("%.4f" % glow),
		("%.4f" % pulse),
		("%.4f" % ring.a),
	]
	if composite_key != _badge_composite_key or _badge_composite == null:
		_badge_composite = QuickShape.build_composite_mesh(meshes, transforms, colors)
		_badge_composite_key = composite_key
	if _badge_composite != null:
		draw_mesh(_badge_composite, null)


## Number of mesh surfaces used by the glass medallion (tests).
func get_badge_surface_count() -> int:
	return _badge_composite.get_surface_count() if _badge_composite != null else 0


func _get_or_build_badge(s: float, rim_width: float) -> _BadgeMeshBundle:
	var figure: int = get_figure()
	var rim_q: float = snappedf(rim_width, 0.25)
	var key: String = "%d:%d:%d" % [figure, roundi(s * 2.0), roundi(rim_q * 4.0)]
	if key == _badge_key and _badge_bundle != null:
		return _badge_bundle
	var ref: WeakRef = _badge_cache.get(key) as WeakRef
	var cached: _BadgeMeshBundle = ref.get_ref() as _BadgeMeshBundle if ref != null else null
	if cached != null:
		_badge_key = key
		_badge_bundle = cached
		return cached
	var radius: float = s * 0.5 - 1.0 - rim_q * 0.5
	if radius <= 1.0:
		return null
	var outline: PackedVector2Array = _figure_outline(Vector2.ZERO, radius, figure)
	var fill_mesh: ArrayMesh = QuickShape.build_polygon_mesh(outline)
	if fill_mesh == null:
		return null
	var sheen := PackedVector2Array()
	sheen.resize(32)
	for i in 32:
		var a: float = TAU * i / 32.0
		sheen[i] = Vector2(-0.08 * s, -0.34 * s) + Vector2(cos(a) * 0.46 * s, sin(a) * 0.3 * s)
	var bundle := _BadgeMeshBundle.new()
	bundle.fill = fill_mesh
	bundle.sheen = QuickShape.build_polygons_mesh(Geometry2D.intersect_polygons(outline, sheen))
	bundle.inner = QuickShape.build_aa_ribbon_mesh(_scaled(outline, Vector2.ZERO, 1.0 - 4.0 / s), 1.2, 0.8)
	bundle.rim = QuickShape.build_aa_ribbon_mesh(outline, rim_q, 1.0)
	if _badge_cache.size() > 64:
		for k in _badge_cache.keys():
			var r: WeakRef = _badge_cache[k] as WeakRef
			if r == null or r.get_ref() == null:
				_badge_cache.erase(k)
	_badge_cache[key] = weakref(bundle)
	_badge_key = key
	_badge_bundle = bundle
	return bundle


## The glyph ink: light text with a touch of the bar's colour (its gradient's for dopamine).
func _ink() -> Color:
	var base: Color = gradient.sample(fposmod(gradient_phase, 1.0)) if gradient != null else color
	return Palette.TEXT.lerp(base, INK_TINT)


## Fills a glyph-space polygon and traces its edge with a one-pixel antialiased line.
func _fill(poly: PackedVector2Array, fill: Color) -> void:
	var points: PackedVector2Array = _xf * poly
	# A level just above 0 clips a sliver that collapses to zero area once scaled to
	# pixels; the renderer cannot triangulate it and it would draw nothing anyway.
	if Geometry2D.triangulate_polygon(points).is_empty():
		return
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, fill, 1.0, true)


static func _shade(base: Color, bright: float, lift: float) -> Color:
	return base.darkened(1.0 - bright).lerp(Color.WHITE, lift)


## A glyph-space polyline drawn antialiased, [param width] in glyph units.
func _line(points: PackedVector2Array, ink: Color, width: float) -> void:
	draw_polyline(_xf * points, ink, maxf(width * _side, 1.0), true)


func _draw_details(bright: float) -> void:
	match kind:
		Kind.BRAIN:
			# The thought looping inside the head: a spiral in dark ink.
			var spiral := PackedVector2Array()
			for k in 41:
				var t: float = float(k) / 40.0
				var a: float = -PI * 0.5 + t * TAU * 1.75
				spiral.append(Vector2(0.47, 0.42) + Vector2.from_angle(a) * lerpf(0.03, 0.19, t))
			_line(spiral, Color(Palette.TRACK, 0.8), 0.065)
			# Sparks around the head while its bar shines at 100 %, beating with the shine.
			var glow: float = get_glow()
			if glow > 0.0 and beat > 0.0:
				var spark: Color = color.lerp(Color.WHITE, 0.35)
				for i in 6:
					var a: float = -PI * 0.5 + i * TAU / 6.0 + gradient_phase
					var from: Vector2 = Vector2(0.5, 0.48) + Vector2.from_angle(a) * 0.66
					var to: Vector2 = Vector2(0.5, 0.48) + Vector2.from_angle(a) * (0.8 + 0.18 * beat)
					_line(PackedVector2Array([from, to]), Color(spark, glow * (0.5 + 0.5 * beat)), 0.075)
		Kind.THERMOMETER:
			# The needle points at the level and crosses the thick dial, so a dark outline
			# keeps it readable over the lit dial and over the dark badge alike.
			var a: float = GAUGE_FROM + GAUGE_SWEEP * level
			var dir: Vector2 = Vector2.from_angle(a)
			var normal: Vector2 = Vector2.from_angle(a + PI * 0.5)
			var needle: Color = _shade(_ink(), bright, 0.0)
			var reach: float = GAUGE_RADIUS + GAUGE_THICK * 0.3
			for layer: Array in [[0.03, Palette.TRACK], [0.0, needle]]:
				var pad: float = layer[0]
				var tip: Vector2 = GAUGE_HUB + dir * (reach + pad)
				var side: Vector2 = normal * (0.055 + pad)
				_fill(PackedVector2Array([GAUGE_HUB + side, tip, GAUGE_HUB - side]), layer[1])
				_fill(_circle(GAUGE_HUB, 0.085 + pad), layer[1])
			_fill(_circle(GAUGE_HUB, 0.035), Palette.TRACK)


func _draw_arrow_badge(s: float, center: Vector2) -> void:
	var r: float = s * 0.17
	var p: Vector2 = _badge_rhombus(s, center, r)
	var w: float = r * 0.42
	var arrow := PackedVector2Array([
		p + Vector2(-w * 0.45, -r * 0.6), p + Vector2(w * 0.45, -r * 0.6), p + Vector2(w * 0.45, 0.0),
		p + Vector2(w * 1.2, 0.0), p + Vector2(0.0, r * 0.7), p + Vector2(-w * 1.2, 0.0), p + Vector2(-w * 0.45, 0.0),
	])
	draw_colored_polygon(arrow, Palette.TEXT)


func _draw_lock_badge(s: float, center: Vector2) -> void:
	var r: float = s * 0.17
	var p: Vector2 = _badge_rhombus(s, center, r)
	var body := StyleBoxFlat.new()
	body.bg_color = Palette.TEXT
	body.set_corner_radius_all(int(maxf(r * 0.16, 1.0)))
	body.anti_aliasing = true
	draw_arc(p + Vector2(0, -r * 0.08), r * 0.27, PI, TAU, 10, Palette.TEXT, maxf(r * 0.15, 1.5), true)
	draw_style_box(body, Rect2(p + Vector2(-r * 0.42, -r * 0.05), Vector2(r * 0.84, r * 0.58)))


## The small debuff chip at the lower right of the icon: a round glass bead with a dark
## rim, so it never adds a straight edge.
func _badge_rhombus(s: float, center: Vector2, r: float) -> Vector2:
	var p: Vector2 = center + Vector2(s * 0.34, s * 0.32)
	var blink: float = 0.0 if reduce_motion else 0.5 + 0.5 * sin(_time * TAU * 1.2)
	var fill: Color = DEBUFF_COLOR.lerp(Color.WHITE, 0.2 * blink)
	draw_circle(p, r * 1.25 + 1.5, Color(Palette.OUTLINE, 0.9), true, -1.0, true)
	draw_circle(p, r * 1.25, fill, true, -1.0, true)
	draw_circle(p + Vector2(-r * 0.3, -r * 0.45), r * 0.55, Color(1, 1, 1, 0.18), true, -1.0, true)
	return p


## A quick access figure softened into a pebble ([constant SOFTEN]) of [param radius]
## around [param center] (screen space).
static func _figure_outline(center: Vector2, radius: float, figure: int) -> PackedVector2Array:
	var radii: PackedFloat32Array = QuickShape.radii_of(figure)
	var points := PackedVector2Array()
	points.resize(radii.size())
	for i in radii.size():
		points[i] = center + Vector2.from_angle(TAU * i / radii.size()) * lerpf(radii[i], 1.0, SOFTEN) * radius
	return points


static func _scaled(points: PackedVector2Array, center: Vector2, factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = center + (points[i] - center) * factor
	return out


## The glyph as filled polygons in a 0-1 box (cached per kind). Its pieces are drawn
## whole: no holes and no level clipping.
func _glyph_polygons() -> Array[PackedVector2Array]:
	if not _glyph.is_empty():
		return _glyph
	match kind:
		Kind.BRAIN:
			# A head in profile looking right: round skull, brow, nose, lips, chin, neck.
			var head := PackedVector2Array()
			for k in 25:
				var a: float = lerpf(PI * 0.82, PI * 2.06, float(k) / 24.0)
				head.append(Vector2(0.47, 0.42) + Vector2.from_angle(a) * 0.33)
			for p: Vector2 in [Vector2(0.8, 0.5), Vector2(0.88, 0.6), Vector2(0.84, 0.63), Vector2(0.81, 0.65),
					Vector2(0.83, 0.7), Vector2(0.8, 0.73), Vector2(0.8, 0.78), Vector2(0.72, 0.82),
					Vector2(0.62, 0.82), Vector2(0.62, 0.96), Vector2(0.3, 0.96), Vector2(0.3, 0.78),
					Vector2(0.2, 0.66)]:
				head.append(p)
			_glyph.append(head)
		Kind.SLEEP:
			# A crescent moon opening to the upper right.
			_glyph.append_array(Geometry2D.clip_polygons(_circle(Vector2(0.47, 0.53), 0.4), _circle(Vector2(0.68, 0.37), 0.33)))
		Kind.THERMOMETER:
			# The dial of a pressure gauge; the needle and hub are details.
			var arc := PackedVector2Array()
			for k in 33:
				arc.append(GAUGE_HUB + Vector2.from_angle(GAUGE_FROM + GAUGE_SWEEP * k / 32.0) * GAUGE_RADIUS)
			_glyph.append_array(Geometry2D.offset_polyline(arc, GAUGE_THICK * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND))
		Kind.SPARK:
			# A trophy: cup, stem and foot in one piece; the handles apart (merged, they
			# would close holes against the cup).
			var cup := PackedVector2Array([Vector2(0.27, 0.15), Vector2(0.73, 0.15)])
			for k in 17:
				var a: float = PI * k / 16.0
				cup.append(Vector2(0.5, 0.15) + Vector2(cos(a) * 0.23, sin(a) * 0.4))
			_glyph.append(_merge([cup, _round_rect(Rect2(0.445, 0.5, 0.11, 0.26), 0.02), _round_rect(Rect2(0.29, 0.73, 0.42, 0.12), 0.035)]))
			for dir: float in [-1.0, 1.0]:
				var handle := PackedVector2Array()
				for k in 13:
					var a: float = -PI * 0.5 + dir * PI * k / 12.0
					handle.append(Vector2(0.5 + dir * 0.24, 0.3) + Vector2.from_angle(a) * 0.11)
				_glyph.append_array(Geometry2D.offset_polyline(handle, 0.04, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND))
		Kind.CLOUD:
			var puffs: Array[PackedVector2Array] = []
			for puff: Vector3 in [Vector3(0.32, 0.58, 0.16), Vector3(0.5, 0.45, 0.22), Vector3(0.7, 0.56, 0.18)]:
				puffs.append(_circle(Vector2(puff.x, puff.y), puff.z))
			puffs.append(_round_rect(Rect2(0.18, 0.56, 0.68, 0.18), 0.09))
			_glyph.append(_merge(puffs))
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
