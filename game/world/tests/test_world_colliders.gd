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
const WORLD_LAYER := 1 << 0
const SUN_OCCLUSION_LAYER := 1 << 1
const CHARACTER_LAYER := 1 << 2
const WALL_PREFIXES: Array[String] = ["Cubierta", "Techo", "Fachada", "Muro", "OfficeSideWall", "StartupBackWall"]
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
	_check_collision_hygiene(map)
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


func _check_collision_hygiene(map: Node3D) -> void:
	var building := map.get_node("StartupOffice") as Node3D
	var collision_shapes := building.find_children("*", "CollisionShape3D", true, false).size()
	var wall_mesh_count := 0
	var wall_body_count := 0
	var sun_body_count := 0
	var issues: Array[String] = []
	for body: StaticBody3D in map.find_children("*", "StaticBody3D", true, false):
		if (body.collision_layer & SUN_OCCLUSION_LAYER) == 0:
			continue
		sun_body_count += 1
		if (body.collision_layer & WORLD_LAYER) == 0:
			issues.append("%s has sun occlusion without world collision" % body.name)
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not WALL_PREFIXES.any(func(prefix: String) -> bool: return String(mesh.name).begins_with(prefix)):
			continue
		wall_mesh_count += 1
		var bodies: Array[StaticBody3D] = []
		for child in mesh.get_children():
			if child is StaticBody3D:
				bodies.append(child as StaticBody3D)
		wall_body_count += bodies.size()
		if bodies.size() != 1:
			issues.append("%s has %d static bodies" % [mesh.name, bodies.size()])
			continue
		var body := bodies[0]
		var shell_layers := WORLD_LAYER | SUN_OCCLUSION_LAYER
		if (body.collision_layer & shell_layers) != shell_layers:
			issues.append("%s body is missing physics or sun-occlusion layer" % mesh.name)
		var shapes: Array[CollisionShape3D] = []
		for child in body.get_children():
			if child is CollisionShape3D:
				shapes.append(child as CollisionShape3D)
		if shapes.size() != 1:
			issues.append("%s has %d collision shapes" % [mesh.name, shapes.size()])
		elif shapes[0].shape is ConcavePolygonShape3D and not (shapes[0].shape as ConcavePolygonShape3D).backface_collision:
			issues.append("%s does not keep two-sided trimesh collision" % mesh.name)
		elif shapes[0].shape is not ConcavePolygonShape3D and shapes[0].shape is not BoxShape3D:
			issues.append("%s does not use a wall collision shape" % mesh.name)
	_check(wall_mesh_count > 0, "StartupOffice contains facade or roof meshes")
	_check(issues.is_empty(), "shell collision bodies share physics and sun layers: %s" % "; ".join(issues))
	print("[test_world_colliders] StartupOffice collision census: shapes=%d wall_meshes=%d wall_bodies=%d map_sun_bodies=%d" % [
		collision_shapes, wall_mesh_count, wall_body_count, sun_body_count,
	])
	for body: CharacterBody3D in map.find_children("*", "CharacterBody3D", true, false):
		_check((body.collision_layer & CHARACTER_LAYER) != 0, "%s is on the dedicated character layer" % body.name)

	var rooms := map.get_tree().get_nodes_in_group("world_room")
	_check(not rooms.is_empty(), "office room areas are present")
	for node in rooms:
		var room := node as Area3D
		_check(room.collision_mask == CHARACTER_LAYER, "%s queries the character layer only" % room.name)
	var door := map.find_child("EntranceDoor", true, false) as Node3D
	_check(door != null, "a building entrance door exists")
	if door != null:
		var passage: Area3D
		for area: Area3D in door.find_children("*", "Area3D", true, false):
			if area.collision_mask != 0:
				passage = area
				break
		_check(passage != null, "the entrance door has a passage area")
		if passage != null:
			_check(passage.collision_mask == CHARACTER_LAYER, "door passage areas query the character layer only")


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
