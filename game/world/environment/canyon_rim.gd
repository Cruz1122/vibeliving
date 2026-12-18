class_name CanyonRim
extends Node3D
## Deterministic, closed terrain ring around the model playground.

const ANGLE_SEGMENTS := 192
## The rendered ring matches the collision ring: with meadow relief, a coarser render mesh would
## float or sink the player by the difference between the two.
const VISUAL_ANGLE_SEGMENTS := 192
## The flat-looking meadow quad is cut into this many radial rows to carry the relief.
const MEADOW_ROWS := 8
## Share of the meadow, measured from the content edge, over which the relief fades out before the apron.
const MEADOW_RELIEF_FADE_START := 0.5
const CENTER := Vector2(0.1, -21.75)
const CONTENT_HALF_SIZE := Vector2(63.5, 68.0)
const MEADOW_WIDTH := 24.0
const MEADOW_NOISE_LIMIT := 3.0
const MEADOW_GRASS_PATCH_DEPTH := 47.0
const RIDGE_CONTROL_COUNT := 40
## Share of the neighbour-averaged normal mixed into the rendered ring; collision keeps flat faces.
const VISUAL_NORMAL_SMOOTHING := 0.6
const MESA_NORMAL_SMOOTHING := 0.5
const SADDLE_ANGLES := [-PI * 0.5, PI * 0.5]
const SADDLE_WIDTH := 0.34
const SADDLE_DEPTH := 100.0
const MESA_COUNT := 8
const MESA_SIDES := 6
const PROFILE_CLIFF_TOE_INDEX := 6
## Vertical scale of the rim summits and the distant mesas. Only rock above the
## cliff base is compressed, so the walkable grass apron and the unclimbable
## cliff step keep their slopes; the peak itself ends at this share of its height.
const MOUNTAIN_HEIGHT_SCALE := 0.8
const MESA_LAYERS := [
	{
		"seed": 20261208,
		"phase": 0.0,
		"distance": 176.0,
		"distance_jitter": 7.0,
		"side_jitter": 8.0,
		"half_width": Vector2(22.0, 30.0),
		"half_depth": Vector2(15.0, 23.0),
		"height": Vector2(72.0, 88.0),
		"vertex_alpha": 0.20,
		"rock_shadow": Color(0.42, 0.35, 0.27),
		"rock_light": Color(0.68, 0.56, 0.42),
		"grass": Color(0.20, 0.39, 0.14),
	},
	{
		"seed": 20261209,
		"phase": 0.24,
		"distance": 300.0,
		"distance_jitter": 12.0,
		"side_jitter": 14.0,
		"half_width": Vector2(28.0, 42.0),
		"half_depth": Vector2(18.0, 32.0),
		"height": Vector2(96.0, 116.0),
		"vertex_alpha": 0.35,
		"rock_shadow": Color(0.55, 0.63, 0.75),
		"rock_light": Color(0.76, 0.83, 0.94),
		"grass": Color(0.45, 0.56, 0.55),
	},
]
const KILL_PLANE_Y := -15.0
const KILL_PLANE_SIZE := Vector3(600.0, 1.0, 600.0)
const TREE_SEED := 20261207
const TREE_RING_STEP := 2
## Hill tree sites below this height or south of this z are not drawn (lawn and street side).
const HILL_TREE_MIN_Y := 1.0
const HILL_TREE_MAX_Z := -36.0
const CANYON_GRASS_DENSITY := 0.9
const CANYON_GRASS_MAX_SLOPE := 42.0
const GrassFieldScript: GDScript = preload("res://game/world/visuals/grass_field.gd")
const GROUND_SHADER: Shader = preload("res://game/world/visuals/canyon_ground.gdshader")

const MEADOW_DARK := Color(0.11, 0.29, 0.08)
const MEADOW_LIGHT := Color(0.30, 0.52, 0.17)
const ROCK_BASE := Color(0.42, 0.35, 0.27)
const ROCK_LIGHT := Color(0.68, 0.56, 0.42)
const BARK_DARK := Color(0.24, 0.12, 0.06, 0.0)
const BARK_LIGHT := Color(0.42, 0.25, 0.11, 0.0)
const PINE_DARK := Color(0.04, 0.20, 0.06, 0.0)
const PINE_LIGHT := Color(0.14, 0.39, 0.10, 0.0)
const LEAF_DARK := Color(0.08, 0.27, 0.07, 0.0)
const LEAF_LIGHT := Color(0.24, 0.50, 0.11, 0.0)

var _ring_mesh: ArrayMesh
var _ring_triangles: TriangleMesh
var _landscape_mesh: ArrayMesh
var _forest_mesh: ArrayMesh
var _hill_tree_sites := PackedVector3Array()
## Drawn hill trees as Vector4(x, y, z, scale) plus their variant, for trunk colliders.
var _hill_trees: Array[Vector4] = []
## A paced build reached [param share] (0-1).
signal build_advanced(share: float)

var _hill_tree_variants := PackedInt32Array()
var _tree_variant_counts := PackedInt32Array([0, 0, 0, 0])


func _ready() -> void:
	build()


## Builds the rim once. Await it before adding the rim to the tree when the build is paced
## (BuildPacer); otherwise _ready() builds it in one go.
func build() -> void:
	if _ring_mesh != null:
		return
	_ring_mesh = _generate_ring_mesh()
	await BuildPacer.breathe()
	_landscape_mesh = _generate_landscape_mesh()
	await BuildPacer.breathe()
	var visual := MeshInstance3D.new()
	visual.name = "RimVisual"
	visual.mesh = _landscape_mesh
	visual.material_override = _ground_material()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)
	_build_forest_visual()
	await BuildPacer.breathe()
	_build_hill_tree_collision()
	await BuildPacer.breathe()
	await _build_meadow_grass()
	await BuildPacer.breathe()

	var collision_shape := _ring_mesh.create_trimesh_shape() as ConcavePolygonShape3D
	collision_shape.backface_collision = true
	var shape_node := CollisionShape3D.new()
	shape_node.shape = collision_shape
	var body := StaticBody3D.new()
	body.name = "RimCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(shape_node)
	add_child(body)
	_build_kill_plane()


func _build_kill_plane() -> void:
	var area := Area3D.new()
	area.name = "InvisibleKillPlane"
	area.collision_layer = 0
	area.collision_mask = 1
	area.position.y = KILL_PLANE_Y
	var shape := BoxShape3D.new()
	shape.size = KILL_PLANE_SIZE
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	area.body_entered.connect(_on_kill_plane_body_entered)
	add_child(area)


## Only the player is recovered: a fallen client or pedestrian is left alone.
func _on_kill_plane_body_entered(body: Node3D) -> void:
	if not body is CharacterBody3D or not body.is_in_group(WorldInteractable.PLAYER_GROUP):
		return
	var spawn := _world_spawn()
	if spawn == null:
		push_error("CanyonRim requires a Spawn marker in the world that mounts it to recover the player")
		return
	body.global_transform = spawn.global_transform
	(body as CharacterBody3D).velocity = Vector3.ZERO
	body.reset_physics_interpolation()


## The Spawn of the nearest world above the rim. Offices carry their own Spawn markers in
## the same group, so a global name search could pick the wrong one.
func _world_spawn() -> Node3D:
	var node := get_parent()
	while node != null:
		var spawn := node.get_node_or_null(^"Spawn") as Node3D
		if spawn != null and spawn.is_in_group(&"world_spawn"):
			return spawn
		node = node.get_parent()
	return null


func get_ring_mesh() -> ArrayMesh:
	if _ring_mesh == null:
		_ring_mesh = _generate_ring_mesh()
	return _ring_mesh


func set_hill_tree_sites(sites: PackedVector3Array) -> void:
	_hill_tree_sites = sites.duplicate()


func get_hill_tree_sites() -> PackedVector3Array:
	return _hill_tree_sites.duplicate()


func get_forest_mesh() -> ArrayMesh:
	if _forest_mesh == null:
		_forest_mesh = _generate_forest_mesh()
	return _forest_mesh


func get_tree_variant_counts() -> PackedInt32Array:
	return _tree_variant_counts.duplicate()


func get_cliff_toe_distance(angle: float) -> float:
	return _content_edge_distance(angle) + _meadow_width(angle)


## Returns the radial distance where the walkable apron meets the rock face.
func get_cliff_face_distance(angle: float) -> float:
	return _content_edge_distance(angle) + _profile(angle)[PROFILE_CLIFF_TOE_INDEX].x


func get_content_edge_distance(angle: float) -> float:
	return _content_edge_distance(angle)


func sample_surface_height(xz: Vector2) -> float:
	var delta := xz - CENTER
	if delta.length_squared() < 0.0001:
		return NAN
	var angle := atan2(delta.y, delta.x)
	var distance := delta.length() - _content_edge_distance(angle)
	var profile := _profile(angle)
	if distance >= 0.0 and distance <= profile[1].x:
		return _sample_meadow_height(xz, distance / profile[1].x)
	for index in range(profile.size() - 1):
		var start := profile[index]
		var finish := profile[index + 1]
		if distance >= start.x and distance <= finish.x:
			return lerpf(start.y, finish.y, inverse_lerp(start.x, finish.x, distance))
	return NAN


## The meadow is the only part with relief, so it is read from the ring mesh itself: the exact
## triangle the player stands on, not the smooth function the triangles approximate.
func _sample_meadow_height(xz: Vector2, along: float) -> float:
	if _ring_triangles == null:
		_ring_triangles = get_ring_mesh().generate_triangle_mesh()
	var hit := _ring_triangles.intersect_ray(Vector3(xz.x, 1000.0, xz.y), Vector3.DOWN)
	return float(hit["position"].y) if not hit.is_empty() else _meadow_relief(xz, along)


## Relief at [param xz], which is [param along] (0..1) of the way across the meadow.
func _meadow_relief(xz: Vector2, along: float) -> float:
	return MeadowRelief.height(xz) * (1.0 - smoothstep(MEADOW_RELIEF_FADE_START, 1.0, along))


func get_profile(angle: float) -> Array[Vector2]:
	return _profile(angle)


func _build_forest_visual() -> void:
	var mesh := get_forest_mesh()
	if mesh.get_surface_count() == 0:
		return
	var forest := MeshInstance3D.new()
	forest.name = "ForestVisual"
	forest.mesh = mesh
	forest.material_override = _ground_material()
	forest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(forest)


## One trunk cylinder per drawn hill tree, sized like the meadow forest's colliders.
## Ridge-summit trees stand on the unreachable rim and stay without colliders.
func _build_hill_tree_collision() -> void:
	if _hill_trees.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "HillTreeCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for index in _hill_trees.size():
		var tree := _hill_trees[index]
		var variant := _hill_tree_variants[index]
		var shape := CylinderShape3D.new()
		shape.radius = float(MeadowForest.COLLIDER_RADIUS[variant]) * tree.w
		shape.height = float(MeadowForest.COLLIDER_HEIGHT[variant])
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = Vector3(tree.x, tree.y + shape.height * 0.5, tree.z)
		body.add_child(collision)
	add_child(body)


static func is_drawn_hill_site(site: Vector3) -> bool:
	return site.y >= HILL_TREE_MIN_Y and site.z <= HILL_TREE_MAX_Z


func _build_meadow_grass() -> void:
	var grass: Variant = GrassFieldScript.new()
	grass.name = "CanyonGrass"
	grass.build_advanced.connect(build_advanced.emit)  # almost all of the build
	grass.tuft_seed = 6120704
	var sampler := Callable(self, "sample_surface_height")
	var content_left := CENTER.x - CONTENT_HALF_SIZE.x
	var content_top := CENTER.y - CONTENT_HALF_SIZE.y
	var content_width := CONTENT_HALF_SIZE.x * 2.0
	var content_depth := CONTENT_HALF_SIZE.y * 2.0
	for patch in [
		Rect2(content_left, content_top - MEADOW_GRASS_PATCH_DEPTH, content_width, MEADOW_GRASS_PATCH_DEPTH),
		Rect2(content_left, content_top + content_depth, content_width, MEADOW_GRASS_PATCH_DEPTH),
		Rect2(content_left - MEADOW_GRASS_PATCH_DEPTH, content_top, MEADOW_GRASS_PATCH_DEPTH, content_depth),
		Rect2(content_left + content_width, content_top, MEADOW_GRASS_PATCH_DEPTH, content_depth),
	]:
		grass.add_height_patch(patch, sampler, CANYON_GRASS_MAX_SLOPE, CANYON_GRASS_DENSITY)
	await grass.build()
	add_child(grass)


func _generate_forest_mesh() -> ArrayMesh:
	_tree_variant_counts = PackedInt32Array([0, 0, 0, 0])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var tree_index := 0
	for segment in range(0, ANGLE_SEGMENTS, TREE_RING_STEP):
		var angle := TAU * float(segment) / float(ANGLE_SEGMENTS)
		var profile := _profile(angle)
		var summit_offset := profile[_profile_peak_index(profile)].x
		var point := _ring_point(angle, Vector2(summit_offset, 0.0))
		var height := sample_surface_height(Vector2(point.x, point.z))
		if is_nan(height):
			continue
		var variant := tree_index % 4
		tree_index += 1
		var position := Vector3(point.x, height + 0.03, point.z)
		_append_tree(
			surface,
			variant,
			position,
			rng.randf_range(3.2, 4.0),
			rng.randf_range(0.0, TAU)
		)
		_tree_variant_counts[variant] += 1

	_hill_trees.clear()
	_hill_tree_variants.clear()
	for site in _hill_tree_sites:
		if not is_drawn_hill_site(site):
			continue
		var variant := tree_index % 4
		tree_index += 1
		var scale := rng.randf_range(1.30, 1.65)
		_append_tree(
			surface,
			variant,
			Vector3(site.x, site.y + 0.03, site.z),
			scale,
			rng.randf_range(0.0, TAU)
		)
		_tree_variant_counts[variant] += 1
		_hill_trees.append(Vector4(site.x, site.y + 0.03, site.z, scale))
		_hill_tree_variants.append(variant)

	var mesh := surface.commit() as ArrayMesh
	mesh.resource_name = "canyon_forest"
	return mesh


## Public entry to the forest's tree styles (0 pine, 1 round, 2 bush, 3 dead), shared with
## the meadow forest so both read as one woodland.
static func append_tree(surface: SurfaceTool, variant: int, origin: Vector3, scale: float, yaw: float) -> void:
	_append_tree(surface, variant, origin, scale, yaw)


## Material the tree meshes expect: the canyon ground shader reads tree colours from vertex alpha 0.
static func create_forest_material() -> ShaderMaterial:
	return _ground_material()


static func _append_tree(surface: SurfaceTool, variant: int, origin: Vector3, scale: float, yaw: float) -> void:
	var transform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), origin)
	match variant:
		0:
			_append_limb(surface, transform, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 4.2, 0.0), 0.17, BARK_DARK)
			_append_cone(surface, transform, 0.8, 2.0, 1.05, PINE_DARK, 6)
			_append_cone(surface, transform, 1.8, 2.1, 0.88, PINE_LIGHT, 6)
			_append_cone(surface, transform, 2.9, 1.7, 0.68, PINE_DARK, 6)
		1:
			_append_limb(surface, transform, Vector3.ZERO, Vector3(0.0, 2.7, 0.0), 0.16, BARK_LIGHT)
			_append_octahedron(surface, transform, Vector3(0.0, 3.1, 0.0), Vector3(0.86, 1.0, 0.80), LEAF_DARK, LEAF_LIGHT)
			_append_octahedron(surface, transform, Vector3(-0.48, 3.5, 0.04), Vector3(0.53, 0.66, 0.56), LEAF_LIGHT, LEAF_DARK)
			_append_octahedron(surface, transform, Vector3(0.45, 3.45, -0.08), Vector3(0.55, 0.62, 0.54), LEAF_DARK, LEAF_LIGHT)
		2:
			_append_limb(surface, transform, Vector3.ZERO, Vector3(0.0, 0.55, 0.0), 0.10, BARK_DARK)
			_append_octahedron(surface, transform, Vector3(0.0, 0.78, 0.0), Vector3(0.56, 0.62, 0.54), LEAF_LIGHT, LEAF_DARK)
			_append_octahedron(surface, transform, Vector3(-0.42, 0.58, 0.05), Vector3(0.42, 0.47, 0.42), LEAF_DARK, LEAF_LIGHT)
			_append_octahedron(surface, transform, Vector3(0.39, 0.63, -0.10), Vector3(0.45, 0.52, 0.43), LEAF_LIGHT, LEAF_DARK)
		_:
			_append_limb(surface, transform, Vector3.ZERO, Vector3(0.0, 3.8, 0.0), 0.16, BARK_DARK)
			_append_limb(surface, transform, Vector3(0.0, 1.6, 0.0), Vector3(-0.75, 2.55, 0.12), 0.095, BARK_LIGHT)
			_append_limb(surface, transform, Vector3(0.0, 2.15, 0.0), Vector3(0.56, 2.92, -0.08), 0.085, BARK_DARK)


static func _append_limb(
	surface: SurfaceTool,
	transform: Transform3D,
	start: Vector3,
	finish: Vector3,
	radius: float,
	color: Color
) -> void:
	var axis := (finish - start).normalized()
	var tangent := axis.cross(Vector3.UP)
	if tangent.length_squared() < 0.001:
		tangent = axis.cross(Vector3.RIGHT)
	tangent = tangent.normalized()
	var bitangent := axis.cross(tangent).normalized()
	var segments := 5
	for side in segments:
		var angle_a := TAU * float(side) / float(segments)
		var angle_b := TAU * float(side + 1) / float(segments)
		var radial_a := tangent * cos(angle_a) + bitangent * sin(angle_a)
		var radial_b := tangent * cos(angle_b) + bitangent * sin(angle_b)
		var bottom_a := start + radial_a * radius
		var bottom_b := start + radial_b * radius
		var top_a := finish + radial_a * radius * 0.66
		var top_b := finish + radial_b * radius * 0.66
		_append_tree_triangle(surface, transform, bottom_a, bottom_b, top_b, color)
		_append_tree_triangle(surface, transform, bottom_a, top_b, top_a, color.lightened(0.06))


static func _append_cone(
	surface: SurfaceTool,
	transform: Transform3D,
	base_y: float,
	height: float,
	radius: float,
	color: Color,
	sides: int
) -> void:
	var apex := Vector3(0.0, base_y + height, 0.0)
	for side in sides:
		var angle_a := TAU * float(side) / float(sides)
		var angle_b := TAU * float(side + 1) / float(sides)
		var a := Vector3(cos(angle_a) * radius, base_y, sin(angle_a) * radius)
		var b := Vector3(cos(angle_b) * radius, base_y, sin(angle_b) * radius)
		_append_tree_triangle(surface, transform, a, b, apex, color.lightened(0.04 * float(side % 3)))


static func _append_octahedron(
	surface: SurfaceTool,
	transform: Transform3D,
	center: Vector3,
	size: Vector3,
	color_a: Color,
	color_b: Color
) -> void:
	var top := center + Vector3(0.0, size.y, 0.0)
	var bottom := center - Vector3(0.0, size.y, 0.0)
	var ring := [
		center + Vector3(size.x, 0.0, 0.0),
		center + Vector3(0.0, 0.0, size.z),
		center + Vector3(-size.x, 0.0, 0.0),
		center + Vector3(0.0, 0.0, -size.z),
	]
	for side in ring.size():
		var next := (side + 1) % ring.size()
		var color := color_a if side % 2 == 0 else color_b
		_append_tree_triangle(surface, transform, top, ring[side], ring[next], color)
		_append_tree_triangle(surface, transform, bottom, ring[next], ring[side], color.lightened(0.08))


static func _append_tree_triangle(
	surface: SurfaceTool,
	transform: Transform3D,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color
) -> void:
	var world_a := transform * a
	var world_b := transform * b
	var world_c := transform * c
	var normal := (world_b - world_a).cross(world_c - world_a).normalized()
	var outward := (world_a + world_b + world_c) / 3.0 - transform.origin
	if normal.dot(outward) < 0.0:
		var swapped := world_b
		world_b = world_c
		world_c = swapped
		normal = -normal
	# Godot treats clockwise triangles as front faces; emit against the outward normal.
	for point in [world_a, world_c, world_b]:
		surface.set_color(color)
		surface.set_normal(normal)
		surface.add_vertex(point)


static func _ground_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter(&"deep_color", Color(0.08, 0.25, 0.06))
	material.set_shader_parameter(&"mid_color", Color(0.22, 0.46, 0.13))
	material.set_shader_parameter(&"tip_color", Color(0.38, 0.64, 0.22))
	material.set_shader_parameter(&"rock_shadow_color", ROCK_BASE)
	material.set_shader_parameter(&"rock_light_color", ROCK_LIGHT)
	material.set_shader_parameter(&"pattern_scale", 0.38)
	material.set_shader_parameter(&"dry_amount", 0.10)
	return material


func _generate_ring_mesh(angle_segments: int = ANGLE_SEGMENTS, smoothing: float = 0.0) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normals := _ring_vertex_normals(angle_segments) if smoothing > 0.0 else PackedVector3Array()
	for segment in angle_segments:
		var next_segment := (segment + 1) % angle_segments
		var angle_a := TAU * float(segment) / float(angle_segments)
		var angle_b := TAU * float(segment + 1) / float(angle_segments)
		var profile_a := _mesh_profile(angle_a)
		var profile_b := _mesh_profile(angle_b)
		var rows := profile_a.size()
		for row in range(rows - 1):
			var a := _ring_point(angle_a, profile_a[row])
			var b := _ring_point(angle_a, profile_a[row + 1])
			var c := _ring_point(angle_b, profile_b[row + 1])
			var d := _ring_point(angle_b, profile_b[row])
			var vertex_normals := PackedVector3Array()
			if smoothing > 0.0:
				vertex_normals = PackedVector3Array([
					normals[segment * rows + row], normals[segment * rows + row + 1],
					normals[next_segment * rows + row + 1], normals[next_segment * rows + row],
				])
			_add_triangle(surface, a, c, b, _facet_color(segment, _source_row(row), 0), _pick_normals(vertex_normals, [0, 2, 1]), smoothing)
			_add_triangle(surface, a, d, c, _facet_color(segment, _source_row(row), 1), _pick_normals(vertex_normals, [0, 3, 2]), smoothing)
	var mesh := surface.commit() as ArrayMesh
	mesh.resource_name = "canyon_rim_ring"
	return mesh


func _pick_normals(vertex_normals: PackedVector3Array, order: Array) -> PackedVector3Array:
	var picked := PackedVector3Array()
	if vertex_normals.is_empty():
		return picked
	for index: int in order:
		picked.append(vertex_normals[index])
	return picked


## Per-vertex normals from the grid neighbours of the ring (angle wraps, profile rows clamp).
func _ring_vertex_normals(angle_segments: int) -> PackedVector3Array:
	var grid: Array[Array] = []
	for segment in angle_segments:
		var angle := TAU * float(segment) / float(angle_segments)
		var points: Array[Vector3] = []
		for profile_point in _mesh_profile(angle):
			points.append(_ring_point(angle, profile_point))
		grid.append(points)
	var rows := grid[0].size()
	var normals := PackedVector3Array()
	for segment in angle_segments:
		var before: Array = grid[(segment - 1 + angle_segments) % angle_segments]
		var after: Array = grid[(segment + 1) % angle_segments]
		for row in rows:
			var along_ring: Vector3 = after[row] - before[row]
			var along_profile: Vector3 = grid[segment][mini(row + 1, rows - 1)] - grid[segment][maxi(row - 1, 0)]
			var normal := along_profile.cross(along_ring).normalized()
			normals.append(-normal if normal.y < 0.0 else normal)
	return normals


func _generate_landscape_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.append_from(_generate_ring_mesh(VISUAL_ANGLE_SEGMENTS, VISUAL_NORMAL_SMOOTHING), 0, Transform3D.IDENTITY)
	for layer: Dictionary in MESA_LAYERS:
		_append_mesa_layer(surface, layer)
	var mesh := surface.commit() as ArrayMesh
	mesh.resource_name = "canyon_landscape_with_mesas"
	return mesh


func _append_mesa_layer(surface: SurfaceTool, layer: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(layer["seed"])
	var phase := float(layer["phase"])
	var center_distance := float(layer["distance"])
	var distance_jitter := float(layer["distance_jitter"])
	var side_jitter := float(layer["side_jitter"])
	var width_range: Vector2 = layer["half_width"]
	var depth_range: Vector2 = layer["half_depth"]
	var height_range: Vector2 = layer["height"]
	var vertex_alpha := float(layer["vertex_alpha"])
	var shadow_color: Color = layer["rock_shadow"]
	var light_color: Color = layer["rock_light"]
	var grass_color: Color = layer["grass"]

	for mesa_index in MESA_COUNT:
		var angle := TAU * float(mesa_index) / float(MESA_COUNT) + phase + rng.randf_range(-0.035, 0.035)
		var radial := Vector2(cos(angle), sin(angle))
		var tangent := Vector2(-radial.y, radial.x)
		var center := CENTER + radial * (center_distance + rng.randf_range(-distance_jitter, distance_jitter))
		center += tangent * rng.randf_range(-side_jitter, side_jitter)
		var half_width := rng.randf_range(width_range.x, width_range.y)
		var half_depth := rng.randf_range(depth_range.x, depth_range.y)
		var height := rng.randf_range(height_range.x, height_range.y) * MOUNTAIN_HEIGHT_SCALE
		var orientation := rng.randf_range(0.0, TAU)
		var ring_scales := [1.32, 1.12, 0.96, 0.80, 0.67, 0.61, 0.60, 0.59]
		var ring_heights := [0.0, 0.07, 0.20, 0.46, 0.68, 0.82, 0.92, 1.0]
		var corner_angles := PackedFloat32Array()
		var corner_scales := PackedFloat32Array()
		for side in MESA_SIDES:
			corner_angles.append(TAU * float(side) / float(MESA_SIDES) + orientation)
			corner_scales.append(rng.randf_range(0.88, 1.12))

		var rings: Array[PackedVector3Array] = []
		for ring_index in ring_scales.size():
			var ring := PackedVector3Array()
			for side in MESA_SIDES:
				var corner := float(corner_angles[side])
				var scale := float(ring_scales[ring_index]) * float(corner_scales[side])
				var offset := tangent * (cos(corner) * half_width * scale)
				offset += radial * (sin(corner) * half_depth * scale)
				ring.append(Vector3(center.x + offset.x, height * float(ring_heights[ring_index]), center.y + offset.y))
			rings.append(ring)

		var ring_normals := _mesa_vertex_normals(rings, Vector3(center.x, 0.0, center.y))
		for band in range(rings.size() - 1):
			var lower := rings[band]
			var upper := rings[band + 1]
			var strata_strength := 0.24 if band in [1, 3, 5] else 0.0
			var strata_color := Color(shadow_color.r * 0.72, shadow_color.g * 0.72, shadow_color.b * 0.72, vertex_alpha)
			for side in MESA_SIDES:
				var next := (side + 1) % MESA_SIDES
				var a := lower[side]
				var b := lower[next]
				var c := upper[next]
				var d := upper[side]
				var outward := Vector3((a.x + b.x + c.x) / 3.0 - center.x, 0.0, (a.z + b.z + c.z) / 3.0 - center.y)
				var color_a := _mesa_side_color(shadow_color, light_color, vertex_alpha, rng)
				var color_b := _mesa_side_color(shadow_color, light_color, vertex_alpha, rng)
				color_a = color_a.lerp(strata_color, strata_strength)
				color_b = color_b.lerp(strata_color, strata_strength)
				_append_mesa_triangle(surface, a, b, c, color_a, outward,
					PackedVector3Array([ring_normals[band][side], ring_normals[band][next], ring_normals[band + 1][next]]))
				_append_mesa_triangle(surface, a, c, d, color_b, outward,
					PackedVector3Array([ring_normals[band][side], ring_normals[band + 1][next], ring_normals[band + 1][side]]))

		var top := rings[rings.size() - 1]
		var top_center := Vector3(center.x, height, center.y)
		for side in MESA_SIDES:
			var next := (side + 1) % MESA_SIDES
			var color := grass_color * rng.randf_range(0.86, 1.12)
			color.a = vertex_alpha
			_append_mesa_triangle(surface, top_center, top[side], top[next], color, Vector3.UP)


func _mesa_side_color(shadow: Color, light: Color, alpha: float, rng: RandomNumberGenerator) -> Color:
	var color := shadow.lerp(light, rng.randf_range(0.18, 0.86)) * rng.randf_range(0.84, 1.12)
	color.a = alpha
	return color


## Outward vertex normals of a stacked-ring mesa, from each vertex's ring and band neighbours.
func _mesa_vertex_normals(rings: Array[PackedVector3Array], axis: Vector3) -> Array:
	var normals := []
	for ring_index in rings.size():
		var ring := rings[ring_index]
		var row := PackedVector3Array()
		for side in ring.size():
			var around := ring[(side + 1) % ring.size()] - ring[(side - 1 + ring.size()) % ring.size()]
			var up := rings[mini(ring_index + 1, rings.size() - 1)][side] - rings[maxi(ring_index - 1, 0)][side]
			var normal := around.cross(up).normalized()
			var outward := Vector3(ring[side].x - axis.x, 0.0, ring[side].z - axis.z)
			row.append(-normal if normal.dot(outward) < 0.0 else normal)
		normals.append(row)
	return normals


func _append_mesa_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color,
	normal_hint: Vector3,
	smooth_normals := PackedVector3Array()
) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var normal_a := normal
	var normal_b := normal
	var normal_c := normal
	if smooth_normals.size() == 3:
		normal_a = smooth_normals[0]
		normal_b = smooth_normals[1]
		normal_c = smooth_normals[2]
	if normal.dot(normal_hint) < 0.0:
		var swapped := b
		b = c
		c = swapped
		var swapped_normal := normal_b
		normal_b = normal_c
		normal_c = swapped_normal
		normal = -normal
	if smooth_normals.size() == 3:
		normal_a = normal.lerp(normal_a, MESA_NORMAL_SMOOTHING).normalized()
		normal_b = normal.lerp(normal_b, MESA_NORMAL_SMOOTHING).normalized()
		normal_c = normal.lerp(normal_c, MESA_NORMAL_SMOOTHING).normalized()
	else:
		normal_a = normal
		normal_b = normal
		normal_c = normal
	# Godot treats clockwise triangles as front faces; emit against the outward normal.
	var emitted := [[a, normal_a], [c, normal_c], [b, normal_b]]
	for vertex: Array in emitted:
		surface.set_color(color)
		surface.set_normal(vertex[1])
		surface.add_vertex(vertex[0])


## [param smooth_normals] holds the neighbour-averaged normals of a, b, c (empty keeps flat shading);
## [param smoothing] is how much of them replaces the face normal.
func _add_triangle(
	surface: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	color: Color,
	smooth_normals := PackedVector3Array(),
	smoothing: float = 0.0
) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var normal_a := normal
	var normal_b := normal
	var normal_c := normal
	if not smooth_normals.is_empty():
		normal_a = smooth_normals[0]
		normal_b = smooth_normals[1]
		normal_c = smooth_normals[2]
	if normal.y < 0.0:
		var swapped := b
		b = c
		c = swapped
		var swapped_normal := normal_b
		normal_b = normal_c
		normal_c = swapped_normal
		normal = -normal
	if not smooth_normals.is_empty():
		normal_a = normal.lerp(normal_a, smoothing).normalized()
		normal_b = normal.lerp(normal_b, smoothing).normalized()
		normal_c = normal.lerp(normal_c, smoothing).normalized()
	else:
		normal_a = normal
		normal_b = normal
		normal_c = normal
	# Godot treats clockwise triangles as front faces; emit against the outward normal.
	var emitted := [[a, normal_a], [c, normal_c], [b, normal_b]]
	for vertex: Array in emitted:
		surface.set_color(color)
		surface.set_normal(vertex[1])
		surface.add_vertex(vertex[0])


func _ring_point(angle: float, profile: Vector2) -> Vector3:
	var direction := Vector2(cos(angle), sin(angle))
	var radius := _content_edge_distance(angle) + profile.x
	return Vector3(CENTER.x + direction.x * radius, profile.y, CENTER.y + direction.y * radius)


func _profile(angle: float) -> Array[Vector2]:
	var meadow := _meadow_width(angle)
	var peak_height := _peak_height(angle)
	var apron_factor := 1.0 + _ridge_noise(angle + 0.91) * 0.1
	var apron_height := 15.0 * apron_factor
	var cliff_base_height := minf(apron_height + 4.0, peak_height - 1.0)
	var ridge_span := peak_height - cliff_base_height
	var lower_ledge_height := cliff_base_height + ridge_span * 0.55
	var upper_ledge_height := lower_ledge_height + minf(2.2, ridge_span * 0.09)
	var upper_cliff_height := cliff_base_height + ridge_span * 0.84
	# The face above the apron must stay steeper than the controller's 45-degree floor limit,
	# so a short rise (low saddles) shortens the run instead of leaning back.
	var cliff_run := minf(1.8 + _ridge_noise(angle + 1.83) * 1.0, (cliff_base_height - apron_height) * 0.8)
	var ledge_offset := _ridge_noise(angle + 3.07) * 2.5
	var crest_offset := _ridge_noise(angle + 4.41) * 3.0
	var points: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(meadow, 0.0),
		Vector2(meadow + 4.5, 2.1 * apron_factor),
		Vector2(meadow + 9.5, 5.2 * apron_factor),
		Vector2(meadow + 14.5, 8.7 * apron_factor),
		Vector2(meadow + 19.5, 12.3 * apron_factor),
		Vector2(meadow + 23.0, apron_height),
		Vector2(meadow + 23.0 + cliff_run, cliff_base_height),
		Vector2(meadow + 31.0 + ledge_offset, lower_ledge_height),
		Vector2(meadow + 35.5 + ledge_offset, upper_ledge_height),
		Vector2(meadow + 43.5 + crest_offset, upper_cliff_height),
		Vector2(meadow + 50.5 + crest_offset, peak_height),
		Vector2(meadow + 55.0 + crest_offset, peak_height - 1.8),
		Vector2(meadow + 71.0 + crest_offset, 0.0),
	]
	var cliff_base := points[PROFILE_CLIFF_TOE_INDEX + 1].y
	var rock_span := peak_height - cliff_base
	if rock_span > 0.0:
		var target_span := maxf(peak_height * MOUNTAIN_HEIGHT_SCALE - cliff_base, 1.0)
		var rock_scale := minf(target_span / rock_span, 1.0)
		for index in range(PROFILE_CLIFF_TOE_INDEX + 2, points.size() - 1):
			points[index].y = cliff_base + (points[index].y - cliff_base) * rock_scale
	return points


## [method _profile] with the meadow quad cut into [constant MEADOW_ROWS] rows lifted by the relief.
func _mesh_profile(angle: float) -> Array[Vector2]:
	var base := _profile(angle)
	var meadow := base[1].x
	var direction := Vector2(cos(angle), sin(angle))
	var edge := _content_edge_distance(angle)
	var rows: Array[Vector2] = []
	for row in MEADOW_ROWS:
		var along := float(row) / float(MEADOW_ROWS)
		var xz := CENTER + direction * (edge + meadow * along)
		rows.append(Vector2(meadow * along, _meadow_relief(xz, along)))
	rows.append_array(base.slice(1))
	return rows


## Source row of [method _profile] that mesh row [param row] belongs to.
func _source_row(row: int) -> int:
	return maxi(row - MEADOW_ROWS + 1, 0)


func _profile_peak_index(profile: Array[Vector2]) -> int:
	var peak_index := 0
	for index in range(1, profile.size()):
		if profile[index].y > profile[peak_index].y:
			peak_index = index
	return peak_index


func _peak_height(angle: float) -> float:
	var broad := sin(angle * 3.0 + 1.1) * 12.0
	var medium := sin(angle * 7.0 - 0.4) * 7.0
	var crags := sin(angle * 17.0 + 2.3) * 2.6 + sin(angle * 29.0 - 0.8) * 1.0
	var ridge_height := clampf(77.0 + broad + medium + crags + _ridge_noise(angle) * 12.0, 48.0, 116.0)
	return maxf(20.0, ridge_height - _saddle_depth(angle))


func _saddle_depth(angle: float) -> float:
	var influence := 0.0
	for saddle_angle in SADDLE_ANGLES:
		var delta := absf(wrapf(angle - float(saddle_angle), -PI, PI))
		influence = maxf(influence, exp(-pow(delta / SADDLE_WIDTH, 2.0)))
	return influence * SADDLE_DEPTH


## Catmull-Rom through the control values, so the crest bends smoothly instead of zig-zagging.
func _ridge_noise(angle: float) -> float:
	var wrapped := fposmod(angle, TAU)
	var point := wrapped / TAU * RIDGE_CONTROL_COUNT
	var index := floori(point)
	return clampf(cubic_interpolate(
		_ridge_noise_value(index), _ridge_noise_value(index + 1),
		_ridge_noise_value(index - 1), _ridge_noise_value(index + 2), point - float(index)), -1.0, 1.0)


func _ridge_noise_value(index: int) -> float:
	var value := sin(float(posmod(index, RIDGE_CONTROL_COUNT)) * 127.1 + 23.0) * 43758.5453
	return (value - floorf(value)) * 2.0 - 1.0


func _meadow_width(angle: float) -> float:
	var noise := sin(angle * 5.0 + 0.6) * 1.8 + sin(angle * 13.0 - 1.7) * 1.0
	return clampf(MEADOW_WIDTH + noise, MEADOW_WIDTH - MEADOW_NOISE_LIMIT, MEADOW_WIDTH + MEADOW_NOISE_LIMIT)


func _content_edge_distance(angle: float) -> float:
	var direction := Vector2(cos(angle), sin(angle))
	var x_edge := CONTENT_HALF_SIZE.x / absf(direction.x) if absf(direction.x) > 0.0001 else INF
	var z_edge := CONTENT_HALF_SIZE.y / absf(direction.y) if absf(direction.y) > 0.0001 else INF
	return minf(x_edge, z_edge)


func _facet_color(segment: int, row: int, triangle: int) -> Color:
	var seed := float(segment * 17 + row * 31 + triangle * 47)
	var value := sin(seed * 12.9898 + 78.233) * 43758.5453
	var brightness := lerpf(0.78, 1.22, value - floorf(value))
	var summit_grass := 1.0 if row in [10, 11] else 0.0
	return Color(brightness, summit_grass, 0.0, 1.0)
