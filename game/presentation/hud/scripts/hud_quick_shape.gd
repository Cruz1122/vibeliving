extends Control
## The glass silhouette of one quick access slot (redesign of the team, 12/12), drawn in
## code so it stays crisp at any resolution, ui scale and selection growth.
## The figure depends on the distance to the selected slot: the selected slot is a
## circle ("esfera"), its neighbours (±1) heptagons, ±2 hexagons, ±3 pentagons and ±4
## rhombi (see [method kind_for_distance]). When the selection moves, the figure morphs
## into its new type: every figure is stored as its radius at SAMPLES angles, so a morph
## is a blend of two radius lists. The figure is a see-through glass tinted with the
## colour of the item inside (fill, rim and a soft top sheen) and it turns extremely
## slowly (about one turn per SPIN_PERIOD seconds; off with reduce_motion). The content
## (icon or 3D model) never turns. Internal to hud_quick_slot.tscn and the inventory
## hotbar (inventory_hotbar_slot.gd).
## The turning part of the glass (fill, rim, glow) is drawn once on a child Node2D
## ("Glass") whose rotation is spin_angle, so the idle spin is a transform change and not
## a redraw (T-202). The sheen stays still on this control, like a fixed light.

enum Kind { CIRCLE, HEPTAGON, HEXAGON, PENTAGON, RHOMBUS }

## Sides of each figure; 0 is the circle.
const SIDES: Dictionary = {Kind.CIRCLE: 0, Kind.HEPTAGON: 7, Kind.HEXAGON: 6, Kind.PENTAGON: 5, Kind.RHOMBUS: 4}
const SAMPLES: int = 144
## Corner rounding, as a share of the radius.
const CORNER: float = 0.14
const CORNER_STEPS: int = 6
const MORPH_TIME: float = 0.32
## Seconds per full turn of the figure (very slow on purpose).
const SPIN_PERIOD: float = 75.0
## Square that holds the icon or the model, as a share of the side, centered: the same
## for every figure, so the content never jumps while the figure morphs.
const CONTENT_SIDE: float = 0.6
## Glass: share of the tint in the fill, the rim and the sheen.
const FILL_ALPHA: float = 0.2
const FILL_ALPHA_SELECTED: float = 0.3
const RIM_ALPHA: float = 0.7
const RIM_ALPHA_SELECTED: float = 1.0
const SHEEN_ALPHA: float = 0.11
const GLOW_ALPHA: float = 0.22
## Tint of an empty slot.
const NEUTRAL := Color(0.792, 0.765, 0.851)  # Palette.TEXT_MUTED

static var _radius_cache: Dictionary = {}

var kind: Kind = Kind.HEXAGON
## Colour of the item inside: fill, rim and glow derive from it.
var tint: Color = NEUTRAL:
	set(value):
		tint = value
		queue_redraw()
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()
## Outline width in screen pixels: it does not grow with the selection scale.
var border_width: float = 2.0:
	set(value):
		border_width = value
		queue_redraw()
## +1 or -1: neighbouring slots turn in opposite directions.
var spin_direction: float = 1.0
var reduce_motion: bool = false
## Style whose reduce_motion is read every frame here, so the options can toggle it live
## without the slot that owns this figure having to run its own _process.
var motion_source: HudStyle = null
## Maps the figure onto the whole control instead of the inscribed circle, so a wide
## button keeps this same hexagon with long sides. The home button leaves it off.
var elongate: bool = false:
	set(value):
		elongate = value
		queue_redraw()
## Current turn of the outline, in radians.
var spin_angle: float = 0.0:
	set(value):
		spin_angle = value
		if _glass != null:
			_glass.rotation = value

var _from: PackedFloat32Array
var _to: PackedFloat32Array
var _morph: float = 1.0
var _tween: Tween = null
## The turning glass, a child drawn once per change and rotated every frame.
var _glass: Node2D = null


func _init() -> void:
	_to = radii_of(kind)
	_from = _to
	_glass = Node2D.new()
	_glass.name = "Glass"
	_glass.draw.connect(_draw_glass)
	add_child(_glass)
	move_child(_glass, 0)  # under the content (the model preview) that a scene adds later
	# One trigger for both layers: whoever queues this control's redraw redraws the glass.
	draw.connect(_glass.queue_redraw)


func _notification(what: int) -> void:
	# A hidden control still gets _process every frame, and READY turns it back on:
	# only run it while it can be seen.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY or what == NOTIFICATION_VISIBILITY_CHANGED:
		set_process(is_visible_in_tree())
	elif what == NOTIFICATION_RESIZED and _glass != null:
		_glass.position = size * 0.5


func _process(delta: float) -> void:
	if motion_source != null:
		reduce_motion = motion_source.reduce_motion
	# The glass is another node: it does not inherit self_modulate (the item wheel hides
	# its cells' own figure that way).
	if _glass.self_modulate != self_modulate:
		_glass.self_modulate = self_modulate
	if reduce_motion or not is_visible_in_tree():
		return
	spin_angle = wrapf(spin_angle + delta * spin_direction * TAU / SPIN_PERIOD, 0.0, TAU)


## Figure for a slot [param distance] slots away from the selected one; a negative
## distance (no selection) gives the neutral hexagon.
static func kind_for_distance(distance: int) -> Kind:
	match distance:
		0:
			return Kind.CIRCLE
		1:
			return Kind.HEPTAGON
		2:
			return Kind.HEXAGON
		3:
			return Kind.PENTAGON
		-1:
			return Kind.HEXAGON
	return Kind.RHOMBUS


## Figure of each of [param count] slots when slot [param selected_index] is selected
## (-1 = none: all neutral hexagons).
static func kinds_for_selection(selected_index: int, count: int) -> Array[int]:
	var kinds: Array[int] = []
	for i in count:
		kinds.append(kind_for_distance(absi(i - selected_index) if selected_index >= 0 else -1))
	return kinds


## Changes the figure; with [param animate] it morphs over MORPH_TIME (instant with
## reduce_motion or outside the tree).
func set_kind(value: Kind, animate: bool = true) -> void:
	if value == kind and _morph >= 1.0:
		return
	var current: PackedFloat32Array = _current_radii()
	kind = value
	_to = radii_of(kind)
	if _tween != null:
		_tween.kill()
		_tween = null
	if animate and not reduce_motion and is_inside_tree():
		_from = current
		_morph = 0.0
		_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_method(_set_morph, 0.0, 1.0, MORPH_TIME)
	else:
		_from = _to
		_morph = 1.0
	queue_redraw()


## 0-1 progress of the current morph (1 when settled; tests).
func get_morph() -> float:
	return _morph


func _set_morph(value: float) -> void:
	_morph = value
	queue_redraw()


## Only the sheen lives here: the rest turns with the glass (see [method _draw_glass]).
## It is drawn first, under the glass, so its alpha is raised by what the fill covers.
func _draw() -> void:
	var outline: PackedVector2Array = _outline_at(0.0)
	if not _drawable(outline):
		return
	var fill_alpha: float = FILL_ALPHA_SELECTED if selected else FILL_ALPHA
	var sheen: Array[PackedVector2Array] = Geometry2D.intersect_polygons(_sheen_clip(outline), _sheen_ellipse())
	for part in sheen:
		if part.size() >= 3:
			draw_colored_polygon(part, Color(1, 1, 1, SHEEN_ALPHA / (1.0 - fill_alpha)))


## The glass, in this control's coordinates (the node sits at the center of the control
## and turns with spin_angle).
func _draw_glass() -> void:
	var outline: PackedVector2Array = _outline_at(0.0)
	if not _drawable(outline):
		return
	_glass.self_modulate = self_modulate
	_glass.draw_set_transform(-size * 0.5)
	var fill := Color(tint, FILL_ALPHA_SELECTED if selected else FILL_ALPHA)
	if selected and not elongate:
		var glow: PackedVector2Array = _scaled(outline, 1.0 + 5.0 / maxf(size.x, 1.0))
		glow.append(glow[0])
		_glass.draw_polyline(glow, Color(tint.lightened(0.2), GLOW_ALPHA), 6.0 / maxf(scale.x, 0.01), true)
	_glass.draw_colored_polygon(outline, fill)
	# The inset core and the inner line read as a second box on a wide answer.
	if not elongate:
		_glass.draw_colored_polygon(_scaled(outline, 0.78), Color(tint.darkened(0.5), 0.12))
	var width: float = border_width / maxf(scale.x, 0.01)
	if not elongate:
		var inner: PackedVector2Array = _scaled(outline, 1.0 - 4.0 / maxf(size.x, 1.0))
		inner.append(inner[0])
		_glass.draw_polyline(inner, Color(1, 1, 1, 0.1), width * 0.6, true)
	var closed := outline.duplicate()
	closed.append(outline[0])
	_glass.draw_polyline(closed, get_border_color(), width, true)


## Before layout (size 0) or mid-morph the points can collapse; drawing them would log
## "triangulation failed", so skip the frame.
func _drawable(outline: PackedVector2Array) -> bool:
	return outline.size() >= 3 and size.x >= 2.0 and not Geometry2D.triangulate_polygon(outline).is_empty()


## Where the sheen may show: the figure itself when it does not turn, else the circle
## that fits inside every turn of it, so the still sheen never leaves the turning glass.
func _sheen_clip(outline: PackedVector2Array) -> PackedVector2Array:
	if elongate:
		return outline
	var reach: float = 1.0
	for r in _current_radii():
		reach = minf(reach, r)
	var center: Vector2 = size * 0.5
	var radius: float = (minf(size.x, size.y) * 0.5 - border_width * 0.5 - 0.5) * reach
	var points := PackedVector2Array()
	for i in SAMPLES:
		points.append(center + Vector2.from_angle(TAU * i / SAMPLES) * radius)
	return points


## Rim colour: the tint, lighter and stronger when selected.
func get_border_color() -> Color:
	var rim: Color = tint.lightened(0.35 if selected else 0.15)
	rim.a = RIM_ALPHA_SELECTED if selected else RIM_ALPHA
	return rim


## Fill colour of the glass (tests).
func get_fill_color() -> Color:
	return Color(tint, FILL_ALPHA_SELECTED if selected else FILL_ALPHA)


## Outline of the figure in local coordinates (turned by spin_angle), inset by half the
## border so the line stays inside the control.
func get_outline() -> PackedVector2Array:
	return _outline_at(spin_angle)


## The outline with the figure turned by [param turn] radians.
func _outline_at(turn: float) -> PackedVector2Array:
	var inset: float = border_width * 0.5 + 0.5
	if elongate:
		# Home's glass, as an octagon: long top and bottom, short vertical ends, corners
		# cut. It does not turn.
		# The end sides (the short verticals) take about half the height.
		var cut: float = minf(size.y * 0.25, size.x * 0.14)
		if cut <= inset:
			return PackedVector2Array()
		var corners := PackedVector2Array([
			Vector2(inset + cut, inset),
			Vector2(size.x - inset - cut, inset),
			Vector2(size.x - inset, inset + cut),
			Vector2(size.x - inset, size.y - inset - cut),
			Vector2(size.x - inset - cut, size.y - inset),
			Vector2(inset + cut, size.y - inset),
			Vector2(inset, size.y - inset - cut),
			Vector2(inset, inset + cut),
		])
		# A short join only. The home figure's corner radius would turn this cut into a pill.
		return _rounded(corners, 3.0)
	var radius: float = minf(size.x, size.y) * 0.5 - inset
	if radius <= 0.0:
		return PackedVector2Array()
	var center: Vector2 = size * 0.5
	var radii: PackedFloat32Array = _current_radii()
	var points := PackedVector2Array()
	points.resize(SAMPLES)
	for i in SAMPLES:
		var angle: float = TAU * i / SAMPLES + turn
		points[i] = center + Vector2(cos(angle), sin(angle)) * radii[i] * radius
	return points


## Square, in local coordinates, where the icon or the model goes.
func get_content_rect() -> Rect2:
	var side: float = CONTENT_SIDE * minf(size.x, size.y)
	return Rect2(size * 0.5 - Vector2.ONE * side * 0.5, Vector2.ONE * side)


## Radius (share of the outer radius) of [param figure] at SAMPLES angles from +X,
## clockwise on screen. Cached.
static func radii_of(figure: Kind) -> PackedFloat32Array:
	if _radius_cache.has(figure):
		return _radius_cache[figure]
	var radii := PackedFloat32Array()
	radii.resize(SAMPLES)
	var sides: int = SIDES[figure]
	if sides == 0:
		radii.fill(1.0)
	else:
		var corners := PackedVector2Array()
		for k in sides:
			var a: float = -PI * 0.5 + TAU * k / sides
			corners.append(Vector2(cos(a), sin(a)))
		var outline: PackedVector2Array = _rounded(corners, CORNER)
		for i in SAMPLES:
			var dir := Vector2.from_angle(TAU * i / SAMPLES)
			var best: float = 1.0
			for j in outline.size():
				var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, dir * 2.0, outline[j], outline[(j + 1) % outline.size()])
				if hit != null:
					best = minf(best, (hit as Vector2).length())
			radii[i] = best
	_radius_cache[figure] = radii
	return radii


## Outline of a figure morphing from [param from] to [param to] by [param t] (0-1),
## centred on [param center] with outer [param radius], for controls that draw a quick
## bar figure without being a slot (the options slider knob and switch, 8/12).
static func morph_outline(from: Kind, to: Kind, t: float, center: Vector2, radius: float) -> PackedVector2Array:
	var a: PackedFloat32Array = radii_of(from)
	var b: PackedFloat32Array = radii_of(to)
	var k: float = clampf(t, 0.0, 1.0)
	var points := PackedVector2Array()
	points.resize(SAMPLES)
	for i in SAMPLES:
		var angle: float = TAU * i / SAMPLES
		points[i] = center + Vector2(cos(angle), sin(angle)) * lerpf(a[i], b[i], k) * radius
	return points


func _current_radii() -> PackedFloat32Array:
	if _morph >= 1.0 or _from.size() != SAMPLES:
		return _to
	var t: float = clampf(_morph, 0.0, 1.0)
	var out := PackedFloat32Array()
	out.resize(SAMPLES)
	for i in SAMPLES:
		out[i] = lerpf(_from[i], _to[i], t)
	return out


func _scaled(points: PackedVector2Array, factor: float) -> PackedVector2Array:
	var center: Vector2 = size * 0.5
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = center + (points[i] - center) * factor
	return out


func _sheen_ellipse() -> PackedVector2Array:
	var center: Vector2 = size * Vector2(0.42, 0.16)
	var radius: Vector2 = size * Vector2(0.46, 0.3)
	var points := PackedVector2Array()
	for i in 32:
		var a: float = TAU * i / 32.0
		points.append(center + Vector2(cos(a), sin(a)) * radius)
	return points


## Replaces each corner with a short curve tangent to both edges.
static func _rounded(corners: PackedVector2Array, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var count: int = corners.size()
	for i in count:
		var corner: Vector2 = corners[i]
		var prev: Vector2 = corners[(i - 1 + count) % count]
		var next: Vector2 = corners[(i + 1) % count]
		var cut_in: float = minf(radius, corner.distance_to(prev) * 0.45)
		var cut_out: float = minf(radius, corner.distance_to(next) * 0.45)
		var start: Vector2 = corner + (prev - corner).normalized() * cut_in
		var end: Vector2 = corner + (next - corner).normalized() * cut_out
		for step in CORNER_STEPS + 1:
			var t: float = float(step) / CORNER_STEPS
			points.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
	return points
