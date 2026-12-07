extends SceneTree
## Headless check that no invisible wall stands in the playtest map.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_world_colliders.gd
##
## Every box or cylinder the player can bump into must be backed by visible geometry:
## sampled on a grid, nearly every column of its footprint has to contain a rendered
## triangle between the walking height and the top of the shape. The canyon ring and the
## base slab are the only intended boundary and are exempt; trimesh colliders are built from
## the visible meshes themselves.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const CELL := 0.5
## Triangles below this height over the ground are part of the floor, not an obstacle.
const WALK_HEIGHT := 0.3
## A wall counts as visible when geometry lies within this reach of it: the walker's radius.
const VISIBLE_REACH := 0.3
const MIN_COVERAGE := 0.85
## Trunks and bushes are thinner than a grid cell; one backed cell proves the mesh is there.
const MIN_ROUND_COVERAGE := 0.01
const EXEMPT_PREFIXES: Array[String] = ["CanyonRim", "PlaytestGround"]

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	for _frame in 6:
		await physics_frame
	var candidates: Array[Dictionary] = []
	for body: CollisionObject3D in map.find_children("*", "CollisionObject3D", true, false):
		if body is Area3D or not (body.collision_layer & 1):
			continue
		var path := String(map.get_path_to(body))
		if EXEMPT_PREFIXES.any(func(prefix: String) -> bool: return path.begins_with(prefix)):
			continue
		for node in body.get_children():
			var shape_node := node as CollisionShape3D
			if shape_node == null or shape_node.disabled or shape_node.shape == null:
				continue
			# Floor decks and roofs are thinner than the walker's step height: they hold
			# the player up but cannot stand in the way as an invisible wall.
			if shape_node.shape is BoxShape3D and (shape_node.shape as BoxShape3D).size.y <= WALK_HEIGHT:
				continue
			var bounds := _local_bounds(shape_node.shape)
			if bounds.size == Vector3.ZERO:
				continue
			candidates.append({
				"path": path,
				"bounds": shape_node.global_transform * bounds,
				"minimum": MIN_COVERAGE if shape_node.shape is BoxShape3D else MIN_ROUND_COVERAGE,
			})
	_check(candidates.size() > 20, "the probe found the map's box and cylinder colliders (%d)" % candidates.size())
	var bins := _bin_visible_triangles(map, candidates)
	for candidate in candidates:
		var coverage := _coverage(candidate["bounds"], bins)
		_check(coverage >= float(candidate["minimum"]), "%s only %.0f%% backed by visible geometry (invisible wall)" % [candidate["path"], coverage * 100.0])
	map.free()
	if _failures.is_empty():
		print("[test_world_colliders] PASS: %d blocking boxes and cylinders are all backed by visible geometry." % candidates.size())
		quit(0)
		return
	for failure in _failures:
		print("[test_world_colliders] FAIL: %s" % failure)
	quit(1)


func _local_bounds(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		return AABB(-shape.size * 0.5, shape.size)
	if shape is CylinderShape3D:
		return AABB(Vector3(-shape.radius, -shape.height * 0.5, -shape.radius), Vector3(shape.radius * 2.0, shape.height, shape.radius * 2.0))
	return AABB()


## Maps each grid cell to the vertical ranges of rendered triangles standing in it.
func _bin_visible_triangles(map: Node3D, candidates: Array[Dictionary]) -> Dictionary:
	var region := AABB()
	for index in candidates.size():
		var bounds: AABB = candidates[index]["bounds"]
		region = bounds if index == 0 else region.merge(bounds)
	var bins := {}
	for mesh: MeshInstance3D in map.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var mesh_bounds := mesh.global_transform * mesh.get_aabb()
		if not mesh_bounds.intersects(region.grow(1.0)):
			continue
		var wanted: Array[AABB] = []
		for candidate in candidates:
			if mesh_bounds.intersects((candidate["bounds"] as AABB).grow(1.0)):
				wanted.append((candidate["bounds"] as AABB).grow(1.0))
		if wanted.is_empty():
			continue
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: Variant = arrays[Mesh.ARRAY_INDEX]
			var count: int = (indices as PackedInt32Array).size() if indices != null else vertices.size()
			for corner in range(0, count, 3):
				var points: Array[Vector3] = []
				for offset in 3:
					points.append(mesh.global_transform * vertices[(indices as PackedInt32Array)[corner + offset] if indices != null else corner + offset])
				_bin_triangle(bins, points, wanted)
	return bins


func _bin_triangle(bins: Dictionary, points: Array[Vector3], wanted: Array[AABB]) -> void:
	var low := points[0].min(points[1]).min(points[2]) - Vector3(VISIBLE_REACH, 0.0, VISIBLE_REACH)
	var high := points[0].max(points[1]).max(points[2]) + Vector3(VISIBLE_REACH, 0.0, VISIBLE_REACH)
	var triangle_bounds := AABB(low, high - low)
	if not wanted.any(func(box: AABB) -> bool: return box.intersects(triangle_bounds)):
		return
	for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
		for z in range(floori(low.z / CELL), floori(high.z / CELL) + 1):
			var key := Vector2i(x, z)
			if not bins.has(key):
				bins[key] = []
			bins[key].append(Vector2(low.y, high.y))


func _coverage(bounds: AABB, bins: Dictionary) -> float:
	var covered := 0
	var total := 0
	var x_start := floori(bounds.position.x / CELL)
	var x_end := floori((bounds.end.x - 0.001) / CELL)
	var z_start := floori(bounds.position.z / CELL)
	var z_end := floori((bounds.end.z - 0.001) / CELL)
	for x in range(x_start, x_end + 1):
		for z in range(z_start, z_end + 1):
			total += 1
			for span: Vector2 in bins.get(Vector2i(x, z), []):
				# A triangle backs the cell when it rises above the floor inside the shape's height.
				if span.y > bounds.position.y + WALK_HEIGHT and span.x < bounds.end.y + CELL:
					covered += 1
					break
	return float(covered) / float(maxi(total, 1))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
