class_name MeadowForest
extends Node3D
## Deterministic woodland for the open meadow around the playtest street.
##
## Trees share the canyon forest's styles ([method CanyonRim.append_tree]) and are baked into
## one mesh per [constant CELL_SIZE] cell, so the whole forest costs a handful of draw calls.
## Every trunk gets a cylinder collider in one static body. The caller supplies the exclusion
## zones (roads, buildings, spawn, interaction targets and the paths to their doors) and a
## ground sampler, so this node knows nothing about the street layout.

const SEED := 20261212
const CELL_SIZE := 64.0
## Default sun shadow cutoff (matches medium preset shadow_distance); outer cells
## whose entire AABB sits beyond this radius skip directional shadow casting.
const DEFAULT_SHADOW_DISTANCE := 60.0
## Far forest cells cull once beyond this distance from the camera.
const CELL_VISIBILITY_RANGE_END := 160.0
## Candidate area: the content rectangle plus the flat canyon meadow ring, minus the north hillside.
const PLANT_MIN := Vector2(-82.0, -34.0)
const PLANT_MAX := Vector2(82.0, 66.0)
const CLUSTER_COUNT := 84
const CLUSTER_ATTEMPTS := 16
const CLUSTER_RADIUS := Vector2(3.0, 8.5)
const SCATTER_ATTEMPTS := 900
## Minimum distance between two trunks.
const SPACING := 2.4
## Probe distance for the flatness check; it also keeps trees 3 m clear of the apron's toe.
const FLAT_PROBE := 3.0
## Relief slopes up to about 20 degrees, which rises 1.4 m over the probe; the apron is far steeper.
const FLAT_TOLERANCE := 1.5
const GROUND_MIN := -1.4
const GROUND_MAX := 3.2
## Variant weights (pine, round, bush, dead) and trunk collider shape per variant.
const VARIANT_WEIGHTS := [0.40, 0.35, 0.15, 0.10]
const SCALE_RANGES := [Vector2(1.15, 1.75), Vector2(1.10, 1.65), Vector2(1.40, 2.20), Vector2(1.10, 1.60)]
## Collider radius, per unit scale, and height in metres per variant.
const COLLIDER_RADIUS := [0.30, 0.30, 0.55, 0.28]
const COLLIDER_HEIGHT := [3.5, 3.0, 1.3, 3.0]

var _sites := PackedVector3Array()
var _variants := PackedInt32Array()
var _scales := PackedFloat32Array()
var _yaws := PackedFloat32Array()
var _cells: Array[MeshInstance3D] = []
var _shadow_distance: float = DEFAULT_SHADOW_DISTANCE


func _ready() -> void:
	add_to_group(PlayerPreferences.SHADOW_DISTANCE_RECEIVER_GROUP)


## Plants the forest. [param excluded_rects] and [param excluded_discs] (x, z, radius) are world
## xz zones kept free of trunks; [param ground] maps a [Vector2] to the ground height or NAN.
func plant(excluded_rects: Array[Rect2], excluded_discs: PackedVector3Array, ground: Callable) -> void:
	_clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var taken := {}
	for _cluster in CLUSTER_COUNT:
		var center := Vector2(rng.randf_range(PLANT_MIN.x, PLANT_MAX.x), rng.randf_range(PLANT_MIN.y, PLANT_MAX.y))
		var radius := rng.randf_range(CLUSTER_RADIUS.x, CLUSTER_RADIUS.y)
		var wanted := rng.randi_range(6, 14)
		var placed := 0
		for _attempt in CLUSTER_ATTEMPTS:
			if placed >= wanted:
				break
			await BuildPacer.breathe()
			var offset := Vector2.from_angle(rng.randf() * TAU) * radius * sqrt(rng.randf())
			if _try_plant(center + offset, rng, taken, excluded_rects, excluded_discs, ground):
				placed += 1
	for _attempt in SCATTER_ATTEMPTS:
		await BuildPacer.breathe()
		var point := Vector2(rng.randf_range(PLANT_MIN.x, PLANT_MAX.x), rng.randf_range(PLANT_MIN.y, PLANT_MAX.y))
		_try_plant(point, rng, taken, excluded_rects, excluded_discs, ground)
	await BuildPacer.breathe()
	_build_visuals()
	await BuildPacer.breathe()
	_build_collision()


func get_tree_sites() -> PackedVector3Array:
	return _sites.duplicate()


func get_tree_variants() -> PackedInt32Array:
	return _variants.duplicate()


func get_cell_meshes() -> Array[MeshInstance3D]:
	return _cells.duplicate()


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_sites.clear()
	_variants.clear()
	_scales.clear()
	_yaws.clear()
	_cells.clear()


func _try_plant(
	point: Vector2, rng: RandomNumberGenerator, taken: Dictionary,
	excluded_rects: Array[Rect2], excluded_discs: PackedVector3Array, ground: Callable
) -> bool:
	# Draw the tree's traits first so the sequence, and therefore every later tree, does not
	# depend on which candidates were rejected.
	var roll := rng.randf()
	var scale_roll := rng.randf()
	var yaw := rng.randf() * TAU
	if _is_excluded(point, excluded_rects, excluded_discs) or _is_crowded(point, taken):
		return false
	var height := _flat_ground(point, ground)
	if is_nan(height):
		return false
	var variant := _pick_variant(roll)
	var scale_range: Vector2 = SCALE_RANGES[variant]
	taken[_key(point)] = point
	_sites.append(Vector3(point.x, height, point.y))
	_variants.append(variant)
	_scales.append(lerpf(scale_range.x, scale_range.y, scale_roll))
	_yaws.append(yaw)
	return true


func _is_excluded(point: Vector2, rects: Array[Rect2], discs: PackedVector3Array) -> bool:
	for rect in rects:
		if rect.has_point(point):
			return true
	for disc in discs:
		if point.distance_squared_to(Vector2(disc.x, disc.y)) < disc.z * disc.z:
			return true
	return false


func _is_crowded(point: Vector2, taken: Dictionary) -> bool:
	var cell := _key(point)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var other: Variant = taken.get(Vector2i(cell.x + dx, cell.y + dz))
			if other != null and (other as Vector2).distance_to(point) < SPACING:
				return true
	return false


func _key(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / SPACING), floori(point.y / SPACING))


## Ground height at [param point], or NAN when the spot is missing, steep or not meadow.
func _flat_ground(point: Vector2, ground: Callable) -> float:
	var height: float = ground.call(point)
	if is_nan(height) or height < GROUND_MIN or height > GROUND_MAX:
		return NAN
	for probe in [Vector2(FLAT_PROBE, 0.0), Vector2(-FLAT_PROBE, 0.0), Vector2(0.0, FLAT_PROBE), Vector2(0.0, -FLAT_PROBE)]:
		var neighbour: float = ground.call(point + probe)
		if is_nan(neighbour) or absf(neighbour - height) > FLAT_TOLERANCE:
			return NAN
	return height


func _pick_variant(roll: float) -> int:
	var total := 0.0
	for variant in VARIANT_WEIGHTS.size():
		total += float(VARIANT_WEIGHTS[variant])
		if roll < total:
			return variant
	return VARIANT_WEIGHTS.size() - 1


func _build_visuals() -> void:
	var surfaces := {}
	for index in _sites.size():
		var site := _sites[index]
		var cell := Vector2i(floori(site.x / CELL_SIZE), floori(site.z / CELL_SIZE))
		if not surfaces.has(cell):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[cell] = surface
		# Trunks start 3 cm under the surface so no gap shows on uneven turf.
		CanyonRim.append_tree(surfaces[cell], _variants[index], site - Vector3(0.0, 0.03, 0.0), _scales[index], _yaws[index])
	var material := CanyonRim.create_forest_material()
	var cells: Array = surfaces.keys()
	cells.sort()
	for cell: Vector2i in cells:
		var visual := MeshInstance3D.new()
		visual.name = "MeadowForestCell_%d_%d" % [cell.x, cell.y]
		visual.mesh = (surfaces[cell] as SurfaceTool).commit()
		visual.material_override = material
		visual.visibility_range_end = CELL_VISIBILITY_RANGE_END
		add_child(visual)
		_cells.append(visual)
	apply_shadow_distance(_shadow_distance)


## Maps a graphics preset id to its effective forest shadow cutoff (0 when
## shadows are disabled, -1 for custom/unknown presets).
static func shadow_distance_for_preset(preset: StringName) -> float:
	var values := PlayerPreferences.preset_values(preset)
	if values.is_empty():
		return -1.0
	if not bool(values.get(&"shadows_enabled", true)):
		return 0.0
	return float(values.get(&"shadow_distance", DEFAULT_SHADOW_DISTANCE))


## Re-applies the forest shadow cutoff from [param preset]. Returns false for
## unknown or custom presets.
func apply_graphics_preset(preset: StringName) -> bool:
	var distance := shadow_distance_for_preset(preset)
	if distance < 0.0:
		return false
	apply_shadow_distance(distance)
	return true


func get_shadow_distance() -> float:
	return _shadow_distance


func get_shadow_caster_count() -> int:
	var count := 0
	for visual: MeshInstance3D in _cells:
		if is_instance_valid(visual) and visual.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			count += 1
	return count


## Disables directional shadow casting on forest cells whose entire XZ footprint
## lies beyond [param max_distance] metres from the street core.
func apply_shadow_distance(max_distance: float) -> void:
	var cutoff := maxf(max_distance, 0.0)
	_shadow_distance = cutoff
	for visual: MeshInstance3D in _cells:
		if not is_instance_valid(visual) or visual.mesh == null:
			continue
		var aabb := visual.mesh.get_aabb()
		var nearest_x := clampf(0.0, aabb.position.x, aabb.end.x)
		var nearest_z := clampf(0.0, aabb.position.z, aabb.end.z)
		var distance := Vector2(nearest_x, nearest_z).length()
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
			if cutoff > 0.0 and distance <= cutoff \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "MeadowForestCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	for index in _sites.size():
		var variant := _variants[index]
		var shape := CylinderShape3D.new()
		shape.radius = float(COLLIDER_RADIUS[variant]) * _scales[index]
		shape.height = float(COLLIDER_HEIGHT[variant])
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = _sites[index] + Vector3(0.0, shape.height * 0.5, 0.0)
		body.add_child(collision)
	add_child(body)
