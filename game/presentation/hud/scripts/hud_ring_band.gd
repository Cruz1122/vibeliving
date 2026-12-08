extends RefCounted
## Segmented glass ring (user, 7/12: "joined like a ribbon"): a radial menu is one
## band split into adjacent segments, with no disc behind it. Each segment is the same
## see-through glass as the quick access figures (hud_quick_shape.gd): a tinted fill
## that is darker toward the middle, a soft light sheen on the outer part, a faint inner
## line and a light rim. A segment's "hot" amount (0-1) brightens the glass, adds a glow
## and pops it outward. Shared by the menu ring (menus/scripts/menu_ring.gd) and the
## item wheel (hud_item_wheel.gd); static helpers only, the caller owns the animation.
## Angles are in radians, 0 = right, clockwise on screen.

## Width in pixels of the gap between two segments; the gap edges are parallel.
const GAP: float = 8.0
## Glass alpha of the fill when idle and when hot.
const FILL_ALPHA: float = 0.24
const FILL_ALPHA_HOT: float = 0.42
const RIM_ALPHA: float = 0.55
const RIM_ALPHA_HOT: float = 1.0
const SHEEN_ALPHA: float = 0.1
const GLOW_ALPHA: float = 0.3
## Dark glass under the tint, so the text and icons read on a bright scene. Kept low:
## the band must stay see-through.
const BACKING_ALPHA: float = 0.34
const BACKING := Color(0.106, 0.090, 0.149)  # Palette.HUD_PANEL
## A hot segment moves out by this share of the band thickness and its outer edge
## grows by POP_GROW of it.
const POP_SHIFT: float = 0.06
const POP_GROW: float = 0.07
## Degrees per arc step: smooth at any radius without too many points.
const STEP_DEGREES: float = 3.0


## Index of the segment that [param direction] points at, for [param count] segments
## where segment 0 is centred on [param start_angle] (radians).
static func segment_at(direction: Vector2, count: int, start_angle: float) -> int:
	if count <= 0:
		return -1
	var step: float = TAU / count
	return int(fposmod(direction.angle() - start_angle + step * 0.5, TAU) / step) % count


## Middle angle of segment [param index].
static func mid_angle(index: int, count: int, start_angle: float) -> float:
	return start_angle + TAU * index / maxi(count, 1)


## Where the content of a segment goes (its middle), after the pop of [param hot].
static func segment_center(center: Vector2, inner: float, outer: float, angle: float, hot: float) -> Vector2:
	var thickness: float = outer - inner
	var shift: float = POP_SHIFT * thickness * hot
	return center + Vector2.from_angle(angle) * ((inner + outer + POP_GROW * thickness * hot) * 0.5 + shift)


## Closed outline (outer arc, then inner arc back) of a segment centred on [param angle]
## spanning [param span] radians, without the pop.
static func outline(center: Vector2, inner: float, outer: float, angle: float, span: float, gap: float = GAP) -> PackedVector2Array:
	var points := PackedVector2Array()
	var outer_arc: PackedVector2Array = _arc(center, outer, angle, span, gap)
	var inner_arc: PackedVector2Array = _arc(center, inner, angle, span, gap)
	points.append_array(outer_arc)
	inner_arc.reverse()
	points.append_array(inner_arc)
	return points


## Draws one glass segment on [param canvas].
static func draw_segment(canvas: CanvasItem, center: Vector2, inner: float, outer: float, angle: float, span: float, tint: Color, hot: float, gap: float = GAP) -> void:
	if outer <= inner + 2.0 or span <= 0.0:
		return
	var thickness: float = outer - inner
	var origin: Vector2 = center + Vector2.from_angle(angle) * POP_SHIFT * thickness * hot
	var top: float = outer + POP_GROW * thickness * hot
	var outer_arc: PackedVector2Array = _arc(origin, top, angle, span, gap)
	var inner_arc: PackedVector2Array = _arc(origin, inner, angle, span, gap)
	if outer_arc.size() < 2 or inner_arc.size() != outer_arc.size():
		return
	# The pop may overshoot (spring); the glass brightness stays within 0-1.
	var lit: float = clampf(hot, 0.0, 1.0)
	if lit > 0.01:
		# Soft glow: two wide, faint strokes along the whole outline.
		var halo: PackedVector2Array = _closed(outer_arc, inner_arc)
		for k: int in 2:
			canvas.draw_polyline(halo, Color(tint.lightened(0.3), GLOW_ALPHA * lit * (0.5 if k == 0 else 0.35)), 6.0 + 6.0 * k, true)
	var fill_alpha: float = lerpf(FILL_ALPHA, FILL_ALPHA_HOT, lit)
	var light := Color(tint.lightened(0.22 + 0.12 * lit), fill_alpha + 0.06)
	var deep := Color(tint.darkened(0.35), fill_alpha * 0.8)
	var backing := Color(BACKING, BACKING_ALPHA)
	var sheen_from: float = 0.62  # share of the thickness where the sheen starts
	for k in outer_arc.size() - 1:
		var quad := PackedVector2Array([inner_arc[k], outer_arc[k], outer_arc[k + 1], inner_arc[k + 1]])
		canvas.draw_colored_polygon(quad, backing)
		canvas.draw_polygon(quad, PackedColorArray([deep, light, light, deep]))
		var s0: Vector2 = inner_arc[k].lerp(outer_arc[k], sheen_from)
		var s1: Vector2 = inner_arc[k + 1].lerp(outer_arc[k + 1], sheen_from)
		var sheen := Color(1, 1, 1, SHEEN_ALPHA * (1.0 + 0.6 * lit))
		var clear := Color(1, 1, 1, 0)
		canvas.draw_polygon(PackedVector2Array([s0, outer_arc[k], outer_arc[k + 1], s1]), PackedColorArray([clear, sheen, sheen, clear]))
	# Faint inner line just inside the rim, then the rim itself.
	var inset: float = 3.5
	var line_outer: PackedVector2Array = _arc(origin, top - inset, angle, span, gap + inset * 2.0)
	var line_inner: PackedVector2Array = _arc(origin, inner + inset, angle, span, gap + inset * 2.0)
	if line_outer.size() >= 2 and line_inner.size() >= 2:
		var line := line_outer.duplicate()
		line_inner.reverse()
		line.append_array(line_inner)
		line.append(line[0])
		canvas.draw_polyline(line, Color(1, 1, 1, 0.08 + 0.06 * lit), 1.0, true)
	var rim: PackedVector2Array = _closed(outer_arc, inner_arc)
	var rim_color: Color = tint.lightened(lerpf(0.15, 0.4, lit))
	rim_color.a = lerpf(RIM_ALPHA, RIM_ALPHA_HOT, lit)
	canvas.draw_polyline(rim, rim_color, lerpf(1.5, 2.5, lit), true)


## Outer arc, inner arc back, and the first point again (a closed polyline).
static func _closed(outer_arc: PackedVector2Array, inner_arc: PackedVector2Array) -> PackedVector2Array:
	var points := outer_arc.duplicate()
	var back := inner_arc.duplicate()
	back.reverse()
	points.append_array(back)
	points.append(points[0])
	return points


## Same count for every arc of a segment, so the inner and outer points pair up.
static func _steps(span: float) -> int:
	return maxi(2, ceili(rad_to_deg(span) / STEP_DEGREES))


## Points of an arc of radius [param radius] centred on [param angle], trimmed at both
## ends so the gap to the next segment is [param gap] pixels wide at every radius;
## [param steps] + 1 points (0 = from the span), or none when the gap eats the arc.
static func _arc(center: Vector2, radius: float, angle: float, span: float, gap: float, steps: int = 0) -> PackedVector2Array:
	var points := PackedVector2Array()
	if radius <= 0.0:
		return points
	var trim: float = asin(clampf(gap * 0.5 / radius, 0.0, 1.0))
	var from: float = angle - span * 0.5 + trim
	var to: float = angle + span * 0.5 - trim
	if to <= from:
		return points
	if steps <= 0:
		steps = _steps(span)
	points.resize(steps + 1)
	for k in steps + 1:
		points[k] = center + Vector2.from_angle(lerpf(from, to, float(k) / steps)) * radius
	return points
