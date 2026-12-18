extends SceneTree
## Meadow forest: plenty of deterministic trees, none inside a road, sidewalk, building, spawn,
## interaction target or door path, all standing on the ground with a solid trunk, in few batches.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_meadow_forest.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const MeadowForestScript := preload("res://game/world/environment/meadow_forest.gd")

const MIN_TREES := 350
const MAX_TREES := 800
const MAX_CELLS := 10
const MAX_TRIANGLES := 60000
const ROAD_CLEAR := 10.0
const ROAD_LENGTH := 44.0
const ROUNDABOUT_CLEAR := 19.6
const BUILDING_CLEAR := 2.0
const SPAWN_CLEAR := 5.0
const TARGET_CLEAR := 4.0
const PATH_CLEAR := 2.5
const ENTRANCE_CLEAR := 7.0
const GROUND_ENTRANCE_MAX_HEIGHT := 1.0
const GROUND_TOLERANCE := 0.06
const BUILDING_MODELS := ["single_story_house", "two_story_house", "three_story_luxury_building", "parking_lot", "d2", "ntronix"]

var _failures: Array[String] = []
var _triangles := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	# Batching is deferred, so building meshes still exist at this point.
	var forest := map.get_node_or_null("MeadowForest") as Node3D
	_check(forest != null, "the map mounts a meadow forest")
	if forest == null:
		quit(1)
		return
	var sites: PackedVector3Array = forest.call("get_tree_sites")
	var buildings := _building_rects(map)
	var spawn := (map.get_node("Spawn") as Node3D).global_position
	var targets: Array[Dictionary] = map.call("interaction_points")
	_check_count(forest, sites)
	_check_shadow_policy(forest)
	_check_exclusions(sites, buildings, spawn, targets)
	_check_entrances(sites, _entrances(map))
	_check_determinism()
	for _frame in 6:
		await physics_frame
	var space := map.get_world_3d().direct_space_state
	_check_grounded_and_solid(space, forest, sites)
	if _failures.is_empty():
		print("[test_meadow_forest] PASS: %d trees, %d cells, %d triangles, clear of roads/buildings/spawn/targets, grounded and solid." % [sites.size(), (forest.call("get_cell_meshes") as Array).size(), _triangles])
		quit(0)
		return
	for failure in _failures:
		print("[test_meadow_forest] FAIL: %s" % failure)
	quit(1)


func _building_rects(map: Node3D) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for model in BUILDING_MODELS:
		var holder := map.find_child(model, true, false) as Node3D
		_check(holder != null, "building model %s exists" % model)
		if holder == null:
			continue
		var box := AABB()
		var first := true
		for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			var piece := mesh.global_transform * mesh.get_aabb()
			box = piece if first else box.merge(piece)
			first = false
		rects.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return rects


## Ground-level entry ramps, read from the placed scene so the check cannot share the
## forest's own list of doors.
func _entrances(map: Node3D) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for body: StaticBody3D in map.find_children("EntryRamp", "StaticBody3D", true, false):
		var faces := ((body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces()
		var center := Vector3.ZERO
		for vertex in faces:
			center += body.global_transform * vertex
		center /= faces.size()
		if center.y < GROUND_ENTRANCE_MAX_HEIGHT:
			points.append(Vector2(center.x, center.z))
	return points


func _check_entrances(sites: PackedVector3Array, entrances: Array[Vector2]) -> void:
	_check(entrances.size() >= 5, "every building entrance was found (%d)" % entrances.size())
	var near := 0
	var blocked := 0
	for site in sites:
		var point := Vector2(site.x, site.z)
		for at in entrances:
			if point.distance_to(at) < ENTRANCE_CLEAR:
				near += 1
			var road := Vector2(at.x, 0.0) if absf(at.y) < absf(at.x) else Vector2(0.0, at.y)
			if point.distance_to(Geometry2D.get_closest_point_to_segment(point, at, road)) < PATH_CLEAR:
				blocked += 1
	_check(near == 0, "%d trees stand within %.0f m of a building entrance" % [near, ENTRANCE_CLEAR])
	_check(blocked == 0, "%d trees block the walk from an entrance to the road" % blocked)


func _check_count(forest: Node3D, sites: PackedVector3Array) -> void:
	_check(sites.size() >= MIN_TREES and sites.size() <= MAX_TREES, "tree count %d is within %d..%d" % [sites.size(), MIN_TREES, MAX_TREES])
	var cells: Array = forest.call("get_cell_meshes")
	_check(cells.size() > 0 and cells.size() <= MAX_CELLS, "the forest is batched into %d meshes (max %d)" % [cells.size(), MAX_CELLS])
	var triangles := 0
	for cell: MeshInstance3D in cells:
		triangles += (cell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_triangles = triangles
	_check(triangles <= MAX_TRIANGLES, "the forest costs %d triangles (max %d)" % [triangles, MAX_TRIANGLES])
	var variants := {}
	for variant in forest.call("get_tree_variants"):
		variants[variant] = true
	_check(variants.size() == 4, "all four tree styles appear (%d)" % variants.size())


func _check_shadow_policy(forest: Node3D) -> void:
	var cells: Array = forest.call("get_cell_meshes")
	var cutoff := float(MeadowForestScript.DEFAULT_SHADOW_DISTANCE)
	var near_casters := 0
	var far_non_casters := 0
	for cell: MeshInstance3D in cells:
		var aabb := cell.mesh.get_aabb()
		var nearest_x := clampf(0.0, aabb.position.x, aabb.end.x)
		var nearest_z := clampf(0.0, aabb.position.z, aabb.end.z)
		var dist := Vector2(nearest_x, nearest_z).length()
		if dist > cutoff:
			_check(cell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"far forest cell %s (%.1f m > %.1f m) disables shadow casting" % [cell.name, dist, cutoff])
			far_non_casters += 1
		else:
			_check(cell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
				"near forest cell %s (%.1f m <= %.1f m) keeps shadow casting" % [cell.name, dist, cutoff])
			near_casters += 1
		_check(cell.visibility_range_end > 0.0,
			"forest cell %s sets visibility_range_end > 0" % cell.name)
	_check(near_casters > 0, "at least one near forest cell casts shadows (%d)" % near_casters)
	_check(far_non_casters > 0, "at least one far forest cell skips shadow casting (%d)" % far_non_casters)

	# Changing graphics presets or shadow distance at runtime must re-apply the
	# forest shadow cutoff instead of sticking to the initial 60 m default.
	_check(forest.is_in_group(&"shadow_distance_receiver"),
		"MeadowForest registers in shadow_distance_receiver group for runtime graphics updates")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(32, 32)
	get_root().add_child(viewport)
	var sun := DirectionalLight3D.new()
	get_root().add_child(sun)
	var lights: Array[DirectionalLight3D] = [sun]
	var receivers: Array[Node] = [forest]
	var caster_counts: Dictionary[StringName, int] = {}
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var values := PlayerPreferences.preset_values(preset)
		PlayerPreferences.apply_graphics(
			viewport, lights, values[&"msaa"], values[&"shadow_distance"],
			values[&"shadow_quality"], values[&"render_scale"], values[&"shadows_enabled"], receivers)
		var expected_cutoff := float(values[&"shadow_distance"]) if bool(values[&"shadows_enabled"]) else 0.0
		var count := 0
		for cell: MeshInstance3D in cells:
			var aabb := cell.mesh.get_aabb()
			var dist := Vector2(clampf(0.0, aabb.position.x, aabb.end.x), clampf(0.0, aabb.position.z, aabb.end.z)).length()
			var expected_on := expected_cutoff > 0.0 and dist <= expected_cutoff
			var is_on := cell.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_check(is_on == expected_on,
				"preset %s (cutoff %.0f m) sets %s (%.1f m) cast_shadow=%s" % [preset, expected_cutoff, cell.name, dist, str(expected_on)])
			if is_on:
				count += 1
		caster_counts[preset] = count
	_check(caster_counts[&"low"] == 0,
		"low preset disables all forest shadow casters (got %d)" % caster_counts[&"low"])
	_check(caster_counts[&"high"] > caster_counts[&"medium"],
		"switching from medium (60 m) to high (80 m) increases forest shadow casters (%d -> %d)" % [caster_counts[&"medium"], caster_counts[&"high"]])
	_check(caster_counts[&"epic"] >= caster_counts[&"high"],
		"switching from high (80 m) to epic (100 m) preserves or increases forest shadow casters (%d -> %d)" % [caster_counts[&"high"], caster_counts[&"epic"]])

	# Individual shadow_distance and shadows_enabled changes also update the forest.
	PlayerPreferences.apply_graphics_setting(viewport, lights, &"shadow_distance", 60.0, receivers)
	var after_60 := _count_casting_cells(cells)
	_check(after_60 == caster_counts[&"medium"],
		"custom shadow_distance=60 m matches medium caster count (%d vs %d)" % [after_60, caster_counts[&"medium"]])
	PlayerPreferences.apply_graphics_setting(viewport, lights, &"shadow_distance", 100.0, receivers)
	var after_100 := _count_casting_cells(cells)
	_check(after_100 == caster_counts[&"epic"],
		"custom shadow_distance=100 m matches epic caster count (%d vs %d)" % [after_100, caster_counts[&"epic"]])
	PlayerPreferences.apply_graphics_setting(viewport, lights, &"shadows_enabled", false, receivers)
	_check(_count_casting_cells(cells) == 0,
		"disabling shadows_enabled turns off all forest shadow casters")
	PlayerPreferences.apply_graphics_setting(viewport, lights, &"shadows_enabled", true, receivers)
	_check(_count_casting_cells(cells) == caster_counts[&"epic"],
		"re-enabling shadows_enabled restores forest shadow casters for the current distance")

	sun.free()
	viewport.free()
	forest.call(&"apply_shadow_distance", 0.0)
	var remaining := _count_casting_cells(cells)
	_check(remaining == 0, "apply_shadow_distance(0.0) disables shadows on every forest cell (got %d)" % remaining)
	forest.call(&"apply_shadow_distance", cutoff)


func _count_casting_cells(cells: Array) -> int:
	var count := 0
	for cell: MeshInstance3D in cells:
		if cell.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			count += 1
	return count


func _check_exclusions(sites: PackedVector3Array, buildings: Array[Rect2], spawn: Vector3, targets: Array[Dictionary]) -> void:
	var bad := {"road": 0, "roundabout": 0, "building": 0, "spawn": 0, "target": 0, "path": 0}
	for site in sites:
		var point := Vector2(site.x, site.z)
		if (absf(site.x) < ROAD_CLEAR and absf(site.z) < ROAD_LENGTH) or (absf(site.z) < ROAD_CLEAR and absf(site.x) < ROAD_LENGTH):
			bad["road"] += 1
		if point.length() < ROUNDABOUT_CLEAR:
			bad["roundabout"] += 1
		for rect in buildings:
			if rect.grow(BUILDING_CLEAR).has_point(point):
				bad["building"] += 1
		if point.distance_to(Vector2(spawn.x, spawn.z)) < SPAWN_CLEAR:
			bad["spawn"] += 1
		for target: Dictionary in targets:
			var target_at: Vector3 = target["at"]
			var at := Vector2(target_at.x, target_at.z)
			if point.distance_to(at) < TARGET_CLEAR:
				bad["target"] += 1
			var kind := String(target["id"])
			if kind.begins_with("door_") or kind.begins_with("shop_"):
				var end := Vector2(at.x, 0.0) if absf(at.y) < absf(at.x) else Vector2(0.0, at.y)
				var closest := Geometry2D.get_closest_point_to_segment(point, at, end)
				if point.distance_to(closest) < PATH_CLEAR:
					bad["path"] += 1
	for zone: String in bad:
		_check(bad[zone] == 0, "%d trees stand inside the %s exclusion zone" % [bad[zone], zone])
	_check(targets.size() >= 2, "interaction targets were found (%d)" % targets.size())


func _check_determinism() -> void:
	var first := _plant_synthetic()
	var second := _plant_synthetic()
	_check(first.size() > 50 and first == second, "planting twice gives identical sites (%d vs %d)" % [first.size(), second.size()])


func _plant_synthetic() -> PackedVector3Array:
	var forest := MeadowForestScript.new() as Node3D
	get_root().add_child(forest)
	var excluded: Array[Rect2] = [Rect2(-10.0, -100.0, 20.0, 200.0)]
	forest.call("plant", excluded, PackedVector3Array([Vector3(30.0, 30.0, 8.0)]), func(_point: Vector2) -> float: return 0.0)
	var sites: PackedVector3Array = forest.call("get_tree_sites")
	forest.free()
	return sites


func _check_grounded_and_solid(space: PhysicsDirectSpaceState3D, forest: Node3D, sites: PackedVector3Array) -> void:
	var body := forest.get_node("MeadowForestCollision") as StaticBody3D
	var shapes := body.find_children("*", "CollisionShape3D", false, false)
	_check(shapes.size() == sites.size(), "every tree has a trunk collider (%d of %d)" % [shapes.size(), sites.size()])
	var floating := 0
	var open_trunks := 0
	for site in sites:
		var down := PhysicsRayQueryParameters3D.create(site + Vector3.UP * 20.0, site + Vector3.DOWN * 5.0)
		down.exclude = [body.get_rid()]
		var ground := space.intersect_ray(down)
		if ground.is_empty() or absf(site.y - ground["position"].y) > GROUND_TOLERANCE:
			floating += 1
		# Straight down onto the trunk: unlike a level waist-height ray, a mound beside the tree cannot block it.
		var side := PhysicsRayQueryParameters3D.create(site + Vector3.UP * 8.0, site + Vector3.UP * 0.2)
		var trunk := space.intersect_ray(side)
		if trunk.is_empty() or trunk["collider"] != body:
			open_trunks += 1
	_check(floating == 0, "%d trees float above or sink into the ground" % floating)
	_check(open_trunks == 0, "%d trunks let a ray through from above" % open_trunks)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
