extends SceneTree
## Headless behavior checks for the closed playground rim.
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_canyon_rim.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const RIM_SCRIPT: GDScript = preload("res://game/world/environment/canyon_rim.gd")
const RIM_CENTER := Vector2(0.1, -21.75)
const WALKER_RADIUS := 0.35
const WALKER_HEIGHT := 1.8
const WALK_SPEED := 7.0
const JUMP_SPEED := 4.5
const GRAVITY := 9.8
const TEST_FRAME_COUNT := 90
const OCTANTS := 8
const ANGLE_SEGMENTS_FOR_TEST := 192

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate()
	root.add_child(map)
	await process_frame
	await physics_frame
	var rim := map.get_node_or_null("CanyonRim") as Node3D
	_assert(rim != null, "the playground mounts a CanyonRim scene")
	if rim == null:
		_report()
		return
	_check_mount(rim, map)
	_check_geometry(rim)
	_check_saddles(rim)
	_check_determinism(rim)
	_check_mesa_layers(rim)
	_check_forest_and_grass(rim)
	_check_hill_tree_colliders(rim)
	await _check_kill_plane(rim, map)
	await _check_ring_rays(rim)
	await _check_walker(rim)
	map.queue_free()
	await process_frame
	_report()


func _check_mount(rim: Node3D, map: Node) -> void:
	_assert(rim.get_node_or_null("RimCollision") is StaticBody3D, "the rim has a dedicated collision body")
	_assert(rim.get_node_or_null("InvisibleKillPlane") is Area3D, "the rim includes an invisible recovery plane")
	_assert(rim.find_child("StaticBatches", true, false) == null, "the rim stays outside static mesh batching")
	var ground := map.get_node_or_null("PlaytestGround") as StaticBody3D
	var ground_shape := ground.get_child(0) if ground != null and ground.get_child_count() > 0 else null
	var box := ground_shape.shape as BoxShape3D if ground_shape is CollisionShape3D else null
	_assert(box != null and box.size.x >= 280.0 and box.size.z >= 300.0, "the base slab covers the widened landscape")
	var roundabout := map.find_child("roundabout", true, false)
	var old_tree_meshes := 0
	var hill_collisions := 0
	if roundabout != null:
		for mesh: MeshInstance3D in roundabout.find_children("*", "MeshInstance3D", true, false):
			var label := String(mesh.name)
			if label.begins_with("Tronco") or label.begins_with("Copa facetada") or label.begins_with("Mata baja"):
				old_tree_meshes += 1
			if label in ["Ladera norte con acceso vial", "Terreno este", "Terreno oeste"]:
				var has_hill_collision := false
				for child in mesh.get_children():
					if child is StaticBody3D and child.find_child("CollisionShape3D", true, false) != null:
						has_hill_collision = true
				if has_hill_collision:
					hill_collisions += 1
		var north_hill := roundabout.find_child("Ladera norte con acceso vial", true, false) as MeshInstance3D
		if north_hill != null:
			var bounds := north_hill.global_transform * north_hill.get_aabb()
			var north_extent := RIM_CENTER.y - bounds.position.z
			var east_west_extent := maxf(absf(bounds.position.x - RIM_CENTER.x), absf(bounds.end.x - RIM_CENTER.x))
			_assert(float(rim.call("get_content_edge_distance", -PI * 0.5)) >= north_extent - 0.01,
				"the north hill stops at the rim edge instead of overlapping it (edge to edge, no coplanar overlap)")
			_assert(float(rim.call("get_content_edge_distance", 0.0)) >= east_west_extent - 0.01,
				"the north hill's east-west edges stop at the rim edge instead of overlapping it")
		else:
			_assert(false, "the north access hill exists for rim-boundary checks")
	_assert(old_tree_meshes == 0, "the old tree and shrub meshes are removed after hill sites are sampled (%d remain)" % old_tree_meshes)
	_assert(hill_collisions == 3, "the existing north hill meshes receive collision (%d of 3)" % hill_collisions)


func _check_geometry(rim: Node3D) -> void:
	var mesh := rim.call("get_ring_mesh") as ArrayMesh
	_assert(mesh != null and mesh.get_surface_count() == 1, "the rim renders as one combined surface")
	var visual := rim.get_node_or_null("RimVisual") as MeshInstance3D
	_assert(visual != null and visual.mesh is ArrayMesh and (visual.mesh as ArrayMesh).get_surface_count() == 1,
		"the rendered landscape stays in one draw surface")
	if mesh == null:
		return
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_assert(vertices.size() >= 5 * 192 * 6, "the continuous ring contains all angular and slope bands")
	var steep_faces := 0
	var downward_faces := 0
	var mismatched_normals := 0
	var faces := vertices.size() / 3
	var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var lowest_ridge := INF
	var highest_ridge := -INF
	var apron_min_slope := INF
	var apron_max_slope := 0.0
	var shallowest_cliff_angle := INF
	var lowest_cliff_toe_height := INF
	var highest_cliff_toe_height := -INF
	for segment in ANGLE_SEGMENTS_FOR_TEST:
		var angle := TAU * float(segment) / float(ANGLE_SEGMENTS_FOR_TEST)
		var profile: Array[Vector2] = rim.call("get_profile", angle)
		var ridge_height := _profile_peak_height(profile)
		lowest_ridge = minf(lowest_ridge, ridge_height)
		highest_ridge = maxf(highest_ridge, ridge_height)
		for row in range(1, 6):
			var apron_rise := profile[row + 1].y - profile[row].y
			var apron_run := profile[row + 1].x - profile[row].x
			var apron_slope := atan2(apron_rise, apron_run)
			apron_min_slope = minf(apron_min_slope, apron_slope)
			apron_max_slope = maxf(apron_max_slope, apron_slope)
		var toe_index := CanyonRim.PROFILE_CLIFF_TOE_INDEX
		lowest_cliff_toe_height = minf(lowest_cliff_toe_height, profile[toe_index].y)
		highest_cliff_toe_height = maxf(highest_cliff_toe_height, profile[toe_index].y)
		var cliff_rise := profile[toe_index + 1].y - profile[toe_index].y
		var cliff_run := profile[toe_index + 1].x - profile[toe_index].x
		shallowest_cliff_angle = minf(shallowest_cliff_angle, atan2(cliff_rise, cliff_run))
	for face in faces:
		var a := vertices[face * 3]
		var b := vertices[face * 3 + 1]
		var c := vertices[face * 3 + 2]
		# Godot draws clockwise triangles as front faces. A counter-clockwise ring renders its back
		# faces: lit from below, and the slope blend reads flat meadow as dark rock.
		var geometric_normal := (c - a).cross(b - a).normalized()
		var stored_normal := (normals[face * 3] + normals[face * 3 + 1] + normals[face * 3 + 2]).normalized()
		if geometric_normal.dot(stored_normal) < 0.999:
			mismatched_normals += 1
		var normal := geometric_normal
		if absf(normal.y) < cos(deg_to_rad(45.0)):
			steep_faces += 1
		if normal.y < -0.001:
			downward_faces += 1
	_assert(steep_faces >= 192 * 4, "the rock face exceeds the controller's 45-degree climbing limit")
	_assert(downward_faces == 0, "the ring's face winding keeps terrain normals upward (%d downward faces)" % downward_faces)
	_assert(mismatched_normals == 0, "rendered face normals match Godot's clockwise front-face winding (%d mismatches)" % mismatched_normals)
	_assert(highest_ridge - lowest_ridge >= 25.0, "the mountain skyline varies by at least 25 metres (%.1f m)" % (highest_ridge - lowest_ridge))
	_assert(highest_ridge >= 95.0 * CanyonRim.MOUNTAIN_HEIGHT_SCALE, "the highest ridge reads as a giant mountain (%.1f m)" % highest_ridge)
	_assert(apron_min_slope >= deg_to_rad(22.0) and apron_max_slope <= deg_to_rad(42.0),
		"the grassy apron steepens gradually but stays walkable (%.1f–%.1f degrees)" % [rad_to_deg(apron_min_slope), rad_to_deg(apron_max_slope)])
	_assert(shallowest_cliff_angle > deg_to_rad(45.0),
		"the rock face above the apron exceeds the controller's climbing limit at every angle (minimum %.1f degrees)" % rad_to_deg(shallowest_cliff_angle))
	_assert(highest_cliff_toe_height - lowest_cliff_toe_height >= 2.0,
		"the cliff base height varies around the ring (%.1f m)" % (highest_cliff_toe_height - lowest_cliff_toe_height))
	_assert(float(rim.call("get_cliff_toe_distance", 0.0)) > float(rim.call("get_content_edge_distance", 0.0)) + 20.0,
		"the meadow keeps at least 20 metres between content and cliff")
	_assert(is_nan(rim.sample_surface_height(Vector2.ZERO)), "the meadow sampler rejects points inside the content bounds")


func _check_determinism(rim: Node3D) -> void:
	var twin := RIM_SCRIPT.new() as Node3D
	var first := (rim.call("get_ring_mesh") as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var second := (twin.call("get_ring_mesh") as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	_assert(first.size() == second.size(), "the same seed produces identical ring topology")
	var mismatches := 0
	for index in range(0, mini(first.size(), second.size()), 173):
		if not first[index].is_equal_approx(second[index]):
			mismatches += 1
	_assert(mismatches == 0, "the deterministic ring repeats sampled vertices (%d mismatches)" % mismatches)
	twin.free()


func _check_saddles(rim: Node3D) -> void:
	for angle in [-PI * 0.5, PI * 0.5]:
		var profile: Array[Vector2] = rim.call("get_profile", angle)
		var left: Array[Vector2] = rim.call("get_profile", angle - 0.36)
		var right: Array[Vector2] = rim.call("get_profile", angle + 0.36)
		var shoulder_average := (_profile_peak_height(left) + _profile_peak_height(right)) * 0.5
		var saddle_height := _profile_peak_height(profile)
		_assert(saddle_height <= 24.0, "the north and south saddles are low enough to reveal the mesa layers")
		_assert(shoulder_average - saddle_height >= 12.0, "the two low saddles open views to the mesas")


func _check_mesa_layers(rim: Node3D) -> void:
	var visual := rim.get_node_or_null("RimVisual") as MeshInstance3D
	var mesh := visual.mesh as ArrayMesh if visual != null else null
	if mesh == null or mesh.get_surface_count() == 0:
		_assert(false, "the combined landscape contains the non-colliding mesas")
		return
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var near_count := 0
	var far_count := 0
	var near_min_radius := INF
	var near_max_radius := -INF
	var far_min_radius := INF
	var far_max_radius := -INF
	for index in mini(vertices.size(), colors.size()):
		var radius := Vector2(vertices[index].x - RIM_CENTER.x, vertices[index].z - RIM_CENTER.y).length()
		if colors[index].a > 0.18 and colors[index].a < 0.22:
			near_count += 1
			near_min_radius = minf(near_min_radius, radius)
			near_max_radius = maxf(near_max_radius, radius)
		elif colors[index].a > 0.32 and colors[index].a < 0.38:
			far_count += 1
			far_min_radius = minf(far_min_radius, radius)
			far_max_radius = maxf(far_max_radius, radius)
	_assert(mesh.get_surface_count() == 1, "the ring and both mesa layers share one visual draw surface")
	_assert(near_count >= 500 and near_min_radius > 130.0 and near_max_radius < 225.0,
		"the nearer mesa layer sits beyond the outer rim (%d vertices)" % near_count)
	_assert(far_count >= 500 and far_min_radius > 210.0 and far_max_radius < 390.0,
		"the colder distant mesa layer sits on the horizon (%d vertices, %.1f–%.1f m)" % [far_count, far_min_radius, far_max_radius])


func _check_forest_and_grass(rim: Node3D) -> void:
	var forest := rim.get_node_or_null("ForestVisual") as MeshInstance3D
	var forest_mesh := rim.call("get_forest_mesh") as ArrayMesh
	_assert(forest != null and forest.mesh == forest_mesh, "the procedural forest is rendered by one combined mesh")
	var variant_counts: PackedInt32Array = rim.call("get_tree_variant_counts")
	_assert(variant_counts.size() == 4, "the forest has four procedural tree variants")
	var total_trees := 0
	for count in variant_counts:
		total_trees += count
		_assert(count > 0, "every procedural tree variant appears (%d trees)" % count)
	_assert(total_trees >= 80, "the deterministic forest populates the ridge and the existing hill (%d trees)" % total_trees)
	var sites: PackedVector3Array = rim.call("get_hill_tree_sites")
	_assert(sites.size() >= 10, "the existing north forest supplies hill crown sample sites (%d sites)" % sites.size())
	if forest_mesh.get_surface_count() > 0:
		var forest_bounds := forest_mesh.get_aabb()
		_assert(forest_bounds.position.y >= -0.1 and forest_bounds.end.y <= 140.0, "the enlarged tree mesh stays within the mountain landscape height bounds")
		var first_vertices: PackedVector3Array = forest_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var twin := RIM_SCRIPT.new() as Node3D
		twin.call("set_hill_tree_sites", sites)
		var twin_mesh := twin.call("get_forest_mesh") as ArrayMesh
		var twin_vertices: PackedVector3Array = twin_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		_assert(first_vertices.size() == twin_vertices.size(), "the same seed builds the same forest mesh size")
		var mismatches := 0
		for index in range(0, mini(first_vertices.size(), twin_vertices.size()), 311):
			if not first_vertices[index].is_equal_approx(twin_vertices[index]):
				mismatches += 1
		_assert(mismatches == 0, "the same seed repeats sampled tree vertices (%d mismatches)" % mismatches)
		twin.free()
	var ground_shader := load("res://game/world/visuals/canyon_ground.gdshader") as Shader
	_assert(ground_shader != null and ground_shader.code.contains("smoothstep") and ground_shader.code.contains("surface_normal.y"),
		"the canyon material blends rock and grass from surface slope")
	var grass := rim.get_node_or_null("CanyonGrass")
	_assert(grass != null, "the canyon adds a separate height-sampled grass field")
	if grass == null:
		return
	var tuft_count := int(grass.call("get_tuft_count"))
	_assert(int(grass.call("get_height_patch_count")) == 4, "four meadow patches use the terrain height sampler")
	var invalid_height := 0
	var over_slope := 0
	var height_mismatch := 0
	var apron_tufts := 0
	var stride := maxi(1, floori(float(tuft_count) / 120.0))
	for index in range(0, tuft_count, stride):
		var tuft: Transform3D = grass.call("get_tuft_transform", index)
		var origin := tuft.origin
		var xz := Vector2(origin.x, origin.z)
		var sampled_height := float(rim.call("sample_surface_height", xz))
		if is_nan(sampled_height):
			invalid_height += 1
			continue
		if absf(sampled_height - origin.y) > 0.001:
			height_mismatch += 1
		var slope_degrees := _sample_slope_degrees(rim, xz)
		if slope_degrees > 42.1:
			over_slope += 1
		elif slope_degrees >= 22.0:
			apron_tufts += 1
	_assert(tuft_count >= 8_000 and tuft_count <= 25_000, "the lawn-like canyon grass field stays bounded (%d tufts)" % tuft_count)
	_assert(invalid_height == 0, "every sampled tuft uses valid terrain height (%d invalid)" % invalid_height)
	_assert(height_mismatch == 0, "tuft roots match terrain height (%d mismatches)" % height_mismatch)
	_assert(over_slope == 0, "grass avoids slopes over 42 degrees (%d over limit)" % over_slope)
	_assert(apron_tufts > 10, "volumetric grass reaches the sloped apron (%d sampled tufts)" % apron_tufts)


func _sample_slope_degrees(rim: Node3D, xz: Vector2) -> float:
	var spacing := 0.5
	var west := float(rim.call("sample_surface_height", xz - Vector2(spacing, 0.0)))
	var east := float(rim.call("sample_surface_height", xz + Vector2(spacing, 0.0)))
	var north := float(rim.call("sample_surface_height", xz - Vector2(0.0, spacing)))
	var south := float(rim.call("sample_surface_height", xz + Vector2(0.0, spacing)))
	if is_nan(west) or is_nan(east) or is_nan(north) or is_nan(south):
		return 90.0
	var slope_x := (east - west) / (spacing * 2.0)
	var slope_z := (south - north) / (spacing * 2.0)
	return rad_to_deg(atan(sqrt(slope_x * slope_x + slope_z * slope_z)))


func _profile_peak_height(profile: Array[Vector2]) -> float:
	var peak_height := -INF
	for point in profile:
		peak_height = maxf(peak_height, point.y)
	return peak_height


func _check_ring_rays(rim: Node3D) -> void:
	var space := rim.get_world_3d().direct_space_state
	var rim_body := rim.get_node("RimCollision") as StaticBody3D
	var collision_node := rim_body.get_child(0) as CollisionShape3D
	var collision_shape := collision_node.shape as ConcavePolygonShape3D
	_assert(collision_shape != null and collision_shape.backface_collision, "the ring blocks approaches from both sides")
	for point in ANGLE_SEGMENTS_FOR_TEST:
		# Sampled between vertex meridians: a ray running exactly along a shared mesh edge is a
		# degenerate query that the physics server may miss, which says nothing about the surface.
		var angle := TAU * (float(point) + 0.37) / float(ANGLE_SEGMENTS_FOR_TEST)
		var direction := Vector2(cos(angle), sin(angle))
		var toe := float(rim.call("get_cliff_face_distance", angle))
		var approach_distance := toe - 4.0
		var approach_xz := RIM_CENTER + direction * approach_distance
		var approach_height := float(rim.call("sample_surface_height", approach_xz))
		var start := Vector3(approach_xz.x, approach_height + 0.6, approach_xz.y)
		var finish_distance := toe + 12.0
		var finish := Vector3(RIM_CENTER.x + direction.x * finish_distance, start.y, RIM_CENTER.y + direction.y * finish_distance)
		var query := PhysicsRayQueryParameters3D.create(start, finish)
		query.collision_mask = 1
		var hit := space.intersect_ray(query)
		_assert(not hit.is_empty() and hit.get("collider") == rim_body, "a ray at segment %d hits the continuous rim" % point)
		if point % 48 == 47:
			await physics_frame


func _check_walker(rim: Node3D) -> void:
	var walker := CharacterBody3D.new()
	walker.name = "CanyonWalkerProbe"
	walker.collision_layer = 1
	walker.collision_mask = 1
	walker.floor_max_angle = deg_to_rad(45.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = WALKER_RADIUS
	capsule.height = WALKER_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	walker.add_child(collision)
	root.add_child(walker)
	for point in OCTANTS:
		var angle := TAU * float(point) / float(OCTANTS)
		var direction := Vector2(cos(angle), sin(angle))
		var toe := float(rim.call("get_cliff_face_distance", angle))
		var approach_distance := toe - 1.5
		var approach_xz := RIM_CENTER + direction * approach_distance
		var approach_height := float(rim.call("sample_surface_height", approach_xz))
		walker.global_position = Vector3(
			approach_xz.x,
			approach_height + WALKER_HEIGHT * 0.5,
			approach_xz.y
		)
		walker.velocity = Vector3.ZERO
		var max_overrun := -INF
		var starting_height := walker.global_position.y
		var max_climb := 0.0
		await physics_frame
		for frame in TEST_FRAME_COUNT:
			walker.velocity.x = direction.x * WALK_SPEED
			walker.velocity.z = direction.y * WALK_SPEED
			if frame % 45 == 0 and walker.is_on_floor():
				walker.velocity.y = JUMP_SPEED
			elif not walker.is_on_floor():
				walker.velocity.y -= GRAVITY / 60.0
			walker.move_and_slide()
			var from_center := Vector2(walker.global_position.x - RIM_CENTER.x, walker.global_position.z - RIM_CENTER.y)
			var local_angle := atan2(from_center.y, from_center.x)
			max_overrun = maxf(max_overrun, from_center.length() - float(rim.call("get_cliff_face_distance", local_angle)))
			max_climb = maxf(max_climb, walker.global_position.y - starting_height)
			await physics_frame
		_assert(max_overrun <= 1.0, "push and jump at octant %d cannot cross the cliff (%.2f m beyond the local toe)" % [point, max_overrun])
		_assert(max_climb < 5.0, "push and jump at octant %d cannot climb the rock face (%.2f m above the apron)" % [point, max_climb])
	walker.queue_free()
	await process_frame


## Every hill tree the rim draws has a trunk collider (A20-013); ridge-summit trees do not.
func _check_hill_tree_colliders(rim: Node3D) -> void:
	var drawn := 0
	for site: Vector3 in rim.call("get_hill_tree_sites"):
		if CanyonRim.is_drawn_hill_site(site):
			drawn += 1
	var body := rim.get_node_or_null("HillTreeCollision") as StaticBody3D
	var colliders := body.get_child_count() if body != null else 0
	_assert(drawn > 0 and colliders == drawn,
		"every drawn hill tree has one collider (%d colliders, %d trees)" % [colliders, drawn])
	if body != null:
		_assert(body.collision_layer == 1, "hill tree trunks block the player on layer 1")


## Only the player is recovered, and always to the Spawn of the world that mounts the rim,
## even when another Spawn marker comes first in the tree (A20-015).
func _check_kill_plane(rim: Node3D, map: Node) -> void:
	var decoy := Node3D.new()
	decoy.name = "DecoyWorld"
	var decoy_spawn := Marker3D.new()
	decoy_spawn.name = "Spawn"
	decoy_spawn.position = Vector3(500.0, 0.0, 500.0)
	decoy_spawn.add_to_group(&"world_spawn")
	decoy.add_child(decoy_spawn)
	root.add_child(decoy)
	root.move_child(decoy, 0)
	var spawn := map.get_node("Spawn") as Node3D
	var fallen := Vector3(0.0, -20.0, 0.0)
	var npc := CharacterBody3D.new()
	root.add_child(npc)
	npc.global_position = fallen
	rim.call("_on_kill_plane_body_entered", npc)
	_assert(npc.global_position.is_equal_approx(fallen), "a fallen visitor is left where it is")
	var player := CharacterBody3D.new()
	player.add_to_group(WorldInteractable.PLAYER_GROUP)
	root.add_child(player)
	player.global_position = fallen
	player.velocity = Vector3.DOWN * 30.0
	rim.call("_on_kill_plane_body_entered", player)
	_assert(player.global_position.is_equal_approx(spawn.global_position),
		"a fallen player returns to the current world's Spawn (got %s)" % player.global_position)
	_assert(player.velocity.is_zero_approx(), "a recovered player stops falling")
	npc.queue_free()
	player.queue_free()
	decoy.queue_free()
	await process_frame


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _report() -> void:
	if _failures.is_empty():
		print("OK: canyon apron, cliff slope gate, collision closure, meadow width and eight-point push/jump validated.")
		quit(0)
		return
	printerr("FAIL: canyon rim checks failed:")
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)
