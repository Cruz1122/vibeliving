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

class _ShapeMeshBundle extends RefCounted:
	var fill: ArrayMesh
	var rim: ArrayMesh
	var inner: ArrayMesh
	var glow: ArrayMesh
	var sheen: ArrayMesh

static var _radius_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}

var kind: Kind = Kind.HEXAGON
## Colour of the item inside: fill, rim and glow derive from it.
var tint: Color = NEUTRAL:
	set(value):
		if tint == value:
			return
		tint = value
		queue_redraw()
var selected: bool = false:
	set(value):
		if selected == value:
			return
		selected = value
		queue_redraw()
## Outline width in screen pixels: it does not grow with the selection scale.
var border_width: float = 2.0:
	set(value):
		if is_equal_approx(border_width, value):
			return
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
		if elongate == value:
			return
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
var _bundle_key: String = ""
var _bundle: _ShapeMeshBundle = null
var _layered_key: String = ""
var _layered_mesh: ArrayMesh = null
var _morph_ribbons: Array[ArrayMesh] = []
var _geometry_build_count: int = 0
var _redraw_count: int = 0
var _polyline_draw_count: int = 0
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
	# A slot can receive its initial size before entering the tree.
	if _glass != null and (what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_RESIZED):
		_glass.position = size * 0.5


func _process(delta: float) -> void:
	if motion_source != null:
		reduce_motion = motion_source.reduce_motion
	# The glass is another node: it does not inherit self_modulate (the item wheel hides
	# its cells' own figure that way).
	if _glass.self_modulate != self_modulate:
		_glass.self_modulate = self_modulate
	if reduce_motion or elongate or not is_visible_in_tree():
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


## The sheen stays fixed while the cached glass meshes turn on the child node.
func _draw() -> void:
	_redraw_count += 1
	if size.x < 2.0 or size.y < 2.0:
		return
	if _morph >= 1.0:
		var bundle: _ShapeMeshBundle = _get_or_build_bundle()
		if bundle == null or bundle.sheen == null:
			return
		var fill_alpha: float = FILL_ALPHA_SELECTED if selected else FILL_ALPHA
		draw_mesh(bundle.sheen, null, Transform2D(0.0, size * 0.5), Color(1, 1, 1, SHEEN_ALPHA / (1.0 - fill_alpha)))
		return
	var outline: PackedVector2Array = _outline_at(0.0)
	if not _drawable(outline):
		return
	var morph_fill_alpha: float = FILL_ALPHA_SELECTED if selected else FILL_ALPHA
	var sheen: Array[PackedVector2Array] = Geometry2D.intersect_polygons(_sheen_clip(outline), _sheen_ellipse())
	for part in sheen:
		if part.size() >= 3:
			draw_colored_polygon(part, Color(1, 1, 1, SHEEN_ALPHA / (1.0 - morph_fill_alpha)))


## Draws cached geometry on the turning child. Morph frames still use the uncached outline.
func _draw_glass() -> void:
	# Canvas draw commands only hold the mesh RID. Keep the morph ribbons alive until redraw.
	_morph_ribbons.clear()
	_glass.self_modulate = self_modulate
	if size.x < 2.0 or size.y < 2.0:
		return
	if _morph >= 1.0:
		_glass.draw_set_transform(Vector2.ZERO)
		var bundle: _ShapeMeshBundle = _get_or_build_bundle()
		var layered: ArrayMesh = _get_or_build_layered_mesh(bundle) if bundle != null else null
		if layered == null:
			return
		_glass.draw_mesh(layered, null)
		return
	_glass.draw_set_transform(-size * 0.5)
	var outline: PackedVector2Array = _outline_at(0.0)
	if not _drawable(outline):
		return
	_geometry_build_count += 1
	var fill := Color(tint, FILL_ALPHA_SELECTED if selected else FILL_ALPHA)
	var inv_scale: float = 1.0 / maxf(scale.x, 0.01)
	var width: float = border_width * inv_scale
	if selected and not elongate:
		var glow_pts: PackedVector2Array = _scaled(outline, 1.0 + 5.0 / maxf(size.x, 1.0))
		var glow_mesh: ArrayMesh = build_aa_ribbon_mesh(glow_pts, 6.0 * inv_scale, 2.0 * inv_scale)
		if glow_mesh != null:
			_morph_ribbons.append(glow_mesh)
			_glass.draw_mesh(glow_mesh, null, Transform2D.IDENTITY, Color(tint.lightened(0.2), GLOW_ALPHA))
	_glass.draw_colored_polygon(outline, fill)
	if not elongate:
		_glass.draw_colored_polygon(_scaled(outline, 0.78), Color(tint.darkened(0.5), 0.12))
		var inner_pts: PackedVector2Array = _scaled(outline, 1.0 - 4.0 / maxf(size.x, 1.0))
		var inner_mesh: ArrayMesh = build_aa_ribbon_mesh(inner_pts, width * 0.6, inv_scale)
		if inner_mesh != null:
			_morph_ribbons.append(inner_mesh)
			_glass.draw_mesh(inner_mesh, null, Transform2D.IDENTITY, Color(1, 1, 1, 0.1))
	var rim_mesh: ArrayMesh = build_aa_ribbon_mesh(outline, width, inv_scale)
	if rim_mesh != null:
		_morph_ribbons.append(rim_mesh)
		_glass.draw_mesh(rim_mesh, null, Transform2D.IDENTITY, get_border_color())


func _get_or_build_layered_mesh(bundle: _ShapeMeshBundle) -> ArrayMesh:
	var key: String = "%s:%s:%s" % [
		_bundle_key,
		tint.to_html(true),
		"selected" if selected else "rest",
	]
	if key == _layered_key and _layered_mesh != null:
		return _layered_mesh
	var meshes: Array[ArrayMesh] = []
	var transforms: Array[Transform2D] = []
	var colors: Array[Color] = []
	if selected and not elongate and bundle.glow != null:
		meshes.append(bundle.glow)
		transforms.append(Transform2D.IDENTITY)
		colors.append(Color(tint.lightened(0.2), GLOW_ALPHA))
	meshes.append(bundle.fill)
	transforms.append(Transform2D.IDENTITY)
	colors.append(Color(tint, FILL_ALPHA_SELECTED if selected else FILL_ALPHA))
	if not elongate:
		meshes.append(bundle.fill)
		transforms.append(Transform2D.IDENTITY.scaled_local(Vector2(0.78, 0.78)))
		colors.append(Color(tint.darkened(0.5), 0.12))
		if bundle.inner != null:
			meshes.append(bundle.inner)
			transforms.append(Transform2D.IDENTITY)
			colors.append(Color(1, 1, 1, 0.1))
	if bundle.rim != null:
		meshes.append(bundle.rim)
		transforms.append(Transform2D.IDENTITY)
		colors.append(get_border_color())
	_layered_mesh = build_composite_mesh(meshes, transforms, colors)
	_layered_key = key
	return _layered_mesh

## Number of geometry mesh builds performed by this shape (tests).
func get_geometry_build_count() -> int:
	return _geometry_build_count


## Number of mesh surfaces used by the settled glass draw (tests).
func get_glass_surface_count() -> int:
	var bundle: _ShapeMeshBundle = _get_or_build_bundle()
	var layered: ArrayMesh = _get_or_build_layered_mesh(bundle) if bundle != null else null
	return layered.get_surface_count() if layered != null else 0


## Number of `_draw()` calls performed by this shape (tests).
func get_redraw_count() -> int:
	return _redraw_count


## Number of `draw_polyline()` calls emitted by this shape (tests).
func get_polyline_draw_count() -> int:
	return _polyline_draw_count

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


func _get_or_build_bundle() -> _ShapeMeshBundle:
	var scale_key: int = roundi(maxf(scale.x, 0.01) * 100.0)
	var key: String = "%d:%d:%d:%d:%d:%d" % [
		int(kind),
		roundi(size.x * 4.0),
		roundi(size.y * 4.0),
		roundi(border_width * 10.0),
		scale_key,
		1 if elongate else 0,
	]
	if key == _bundle_key and _bundle != null:
		return _bundle
	var ref: WeakRef = _mesh_cache.get(key) as WeakRef
	var cached: _ShapeMeshBundle = ref.get_ref() as _ShapeMeshBundle if ref != null else null
	if cached != null:
		_bundle_key = key
		_bundle = cached
		return cached
	var local_outline: PackedVector2Array = _local_unrotated_outline()
	if local_outline.size() < 3:
		return null
	var fill_mesh: ArrayMesh = build_polygon_mesh(local_outline)
	if fill_mesh == null:
		return null
	var inv_scale: float = 1.0 / maxf(scale.x, 0.01)
	var width: float = border_width * inv_scale
	var bundle := _ShapeMeshBundle.new()
	bundle.fill = fill_mesh
	bundle.rim = build_aa_ribbon_mesh(local_outline, width, inv_scale)
	if not elongate:
		bundle.inner = build_aa_ribbon_mesh(_scaled_local(local_outline, 1.0 - 4.0 / maxf(size.x, 1.0)), width * 0.6, inv_scale)
		bundle.glow = build_aa_ribbon_mesh(_scaled_local(local_outline, 1.0 + 5.0 / maxf(size.x, 1.0)), 6.0 * inv_scale, 2.0 * inv_scale)
	bundle.sheen = _build_sheen_mesh(local_outline)
	if _mesh_cache.size() > 128:
		_prune_mesh_cache()
	_mesh_cache[key] = weakref(bundle)
	_bundle_key = key
	_bundle = bundle
	_geometry_build_count += 1
	return bundle


static func _prune_mesh_cache() -> void:
	for k in _mesh_cache.keys():
		var ref: WeakRef = _mesh_cache[k] as WeakRef
		if ref == null or ref.get_ref() == null:
			_mesh_cache.erase(k)


func _local_unrotated_outline() -> PackedVector2Array:
	var inset: float = border_width * 0.5 + 0.5
	var center: Vector2 = size * 0.5
	if elongate:
		var cut: float = minf(size.y * 0.25, size.x * 0.14)
		if cut <= inset:
			return PackedVector2Array()
		var corners := PackedVector2Array([
			Vector2(inset + cut, inset) - center,
			Vector2(size.x - inset - cut, inset) - center,
			Vector2(size.x - inset, inset + cut) - center,
			Vector2(size.x - inset, size.y - inset - cut) - center,
			Vector2(size.x - inset - cut, size.y - inset) - center,
			Vector2(inset + cut, size.y - inset) - center,
			Vector2(inset, size.y - inset - cut) - center,
			Vector2(inset, inset + cut) - center,
		])
		return _rounded(corners, 3.0)
	var radius: float = minf(size.x, size.y) * 0.5 - inset
	if radius <= 0.0:
		return PackedVector2Array()
	var radii: PackedFloat32Array = radii_of(kind)
	var points := PackedVector2Array()
	points.resize(SAMPLES)
	for i in SAMPLES:
		var angle: float = TAU * i / SAMPLES
		points[i] = Vector2(cos(angle), sin(angle)) * radii[i] * radius
	return points


func _build_sheen_mesh(local_outline: PackedVector2Array) -> ArrayMesh:
	var clip_shape: PackedVector2Array = local_outline
	if not elongate and kind != Kind.CIRCLE:
		var inset: float = border_width * 0.5 + 0.5
		var radius: float = minf(size.x, size.y) * 0.5 - inset
		var radii: PackedFloat32Array = radii_of(kind)
		var min_share: float = 1.0
		for r: float in radii:
			min_share = minf(min_share, r)
		var sheen_r: float = maxf(radius * min_share - 1.0, 1.0)
		clip_shape = PackedVector2Array()
		clip_shape.resize(48)
		for i in 48:
			var a: float = TAU * i / 48.0
			clip_shape[i] = Vector2(cos(a), sin(a)) * sheen_r
	var ellipse := PackedVector2Array()
	var e_center: Vector2 = size * Vector2(-0.08, -0.34)
	var e_radius: Vector2 = size * Vector2(0.46, 0.3)
	ellipse.resize(32)
	for i in 32:
		var a: float = TAU * i / 32.0
		ellipse[i] = e_center + Vector2(cos(a), sin(a)) * e_radius
	var parts: Array[PackedVector2Array] = Geometry2D.intersect_polygons(clip_shape, ellipse)
	return build_polygons_mesh(parts)


static func _scaled_local(points: PackedVector2Array, factor: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = points[i] * factor
	return out


## Pre-triangulates one closed 2D polygon into a white vertex-colored ArrayMesh.
static func build_polygon_mesh(points: PackedVector2Array) -> ArrayMesh:
	if points.size() < 3:
		return null
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(points)
	if indices.is_empty():
		return null
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(Color.WHITE)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Pre-triangulates multiple 2D polygons into one combined white ArrayMesh.
static func build_polygons_mesh(polys: Array[PackedVector2Array]) -> ArrayMesh:
	var verts := PackedVector2Array()
	var indices := PackedInt32Array()
	for poly in polys:
		if poly.size() < 3:
			continue
		var tri: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			continue
		var base: int = verts.size()
		verts.append_array(poly)
		for idx in tri:
			indices.append(base + idx)
	if indices.is_empty():
		return null
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(Color.WHITE)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Combines ordered 2D mesh layers into one vertex-colored surface. This keeps the
## original alpha blend order while submitting the glass as one canvas mesh.
static func build_composite_mesh(meshes: Array[ArrayMesh], transforms: Array[Transform2D], tints: Array[Color]) -> ArrayMesh:
	if meshes.is_empty() or meshes.size() != transforms.size() or meshes.size() != tints.size():
		return null
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for layer_index in meshes.size():
		var source: ArrayMesh = meshes[layer_index]
		if source == null:
			continue
		for surface_index in source.get_surface_count():
			var source_arrays: Array = source.surface_get_arrays(surface_index)
			var source_vertices: PackedVector2Array = source_arrays[Mesh.ARRAY_VERTEX]
			var source_colors: PackedColorArray = source_arrays[Mesh.ARRAY_COLOR]
			var source_indices: PackedInt32Array = source_arrays[Mesh.ARRAY_INDEX]
			var base_index: int = vertices.size()
			for vertex_index in source_vertices.size():
				vertices.append(transforms[layer_index] * source_vertices[vertex_index])
				var vertex_color: Color = source_colors[vertex_index] if source_colors.size() == source_vertices.size() else Color.WHITE
				colors.append(vertex_color * tints[layer_index])
			for index in source_indices:
				indices.append(base_index + index)
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var composite := ArrayMesh.new()
	composite.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return composite


## Builds a closed antialiased stroke ribbon as an ArrayMesh (replaces draw_polyline AA).
static func build_aa_ribbon_mesh(points: PackedVector2Array, width: float, feather: float = 1.0) -> ArrayMesh:
	var n: int = points.size()
	if n < 3 or width <= 0.0:
		return null
	var area2: float = 0.0
	for i in n:
		var p: Vector2 = points[i]
		var q: Vector2 = points[(i + 1) % n]
		area2 += p.x * q.y - q.x * p.y
	var normal_sign: float = 1.0 if area2 >= 0.0 else -1.0
	var aa: float = maxf(feather, 0.5)
	var half_w: float = maxf(width * 0.5 - aa * 0.5, 0.25)
	var outer_d: float = half_w + aa
	var verts := PackedVector2Array()
	verts.resize(n * 4)
	var colors := PackedColorArray()
	colors.resize(n * 4)
	var transparent := Color(1.0, 1.0, 1.0, 0.0)
	for i in n:
		var prev: Vector2 = points[(i - 1 + n) % n]
		var curr: Vector2 = points[i]
		var next: Vector2 = points[(i + 1) % n]
		var e1: Vector2 = (curr - prev).normalized()
		var e2: Vector2 = (next - curr).normalized()
		var n1 := Vector2(e1.y, -e1.x) * normal_sign
		var n2 := Vector2(e2.y, -e2.x) * normal_sign
		var miter: Vector2 = n1 + n2
		if miter.length_squared() < 1e-6:
			miter = n1
		else:
			miter = miter.normalized()
		var denom: float = maxf(miter.dot(n1), 0.5)
		var off: Vector2 = miter / denom
		var base: int = i * 4
		verts[base] = curr + off * outer_d
		verts[base + 1] = curr + off * half_w
		verts[base + 2] = curr - off * half_w
		verts[base + 3] = curr - off * outer_d
		colors[base] = transparent
		colors[base + 1] = Color.WHITE
		colors[base + 2] = Color.WHITE
		colors[base + 3] = transparent
	var indices := PackedInt32Array()
	indices.resize(n * 18)
	var ptr: int = 0
	for i in n:
		var a: int = i * 4
		var b: int = ((i + 1) % n) * 4
		for band in 3:
			var a0: int = a + band
			var a1: int = a + band + 1
			var b0: int = b + band
			var b1: int = b + band + 1
			indices[ptr] = a0
			indices[ptr + 1] = b0
			indices[ptr + 2] = a1
			indices[ptr + 3] = a1
			indices[ptr + 4] = b0
			indices[ptr + 5] = b1
			ptr += 6
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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
