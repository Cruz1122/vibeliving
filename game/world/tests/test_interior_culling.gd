extends SceneTree
## Headless contract test for per-building interior culling (PERF-D5 / T-206).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_interior_culling.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")
const MAP_SCRIPT = preload("res://game/world/environment/model_playtest_map.gd")
const Batcher := preload("res://game/world/performance/static_mesh_batcher.gd")
const BUILDINGS: Array[StringName] = [&"house", &"d2", &"ntronix", &"startup", &"enterprise"]
const FAR_POINT := Vector3(-42.0, 0.5, 42.0)
const SETTLE_FRAMES := 6

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	for _i in 4:
		await process_frame
	await physics_frame

	_check(map.has_method(&"interior_holder"), "map exposes interior_holder(building_id)")
	_check(map.has_method(&"is_interior_visible"), "map exposes is_interior_visible(building_id)")
	_check(map.has_method(&"set_cull_viewer"), "map exposes set_cull_viewer(viewer)")
	if not map.has_method(&"interior_holder") or not map.has_method(&"set_cull_viewer"):
		map.free()
		_finish()
		return

	# Without a viewer, standalone tests expect interiors to stay visible.
	for id in BUILDINGS:
		var holder: Node3D = map.call(&"interior_holder", id)
		_check(holder != null, "interior holder exists for %s" % id)
		if holder != null:
			_check(holder.visible, "%s interior starts visible when no viewer is bound" % id)

	# Mount sample furniture inside House and StartupOffice to verify FurnishedItems culling.
	var house := map.get_node(^"House") as Node3D
	var startup := map.get_node(^"StartupOffice") as Node3D
	var house_chair: Node3D = map.call(&"mount_furniture", &"silla",
		house.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.0)))
	var startup_chair: Node3D = map.call(&"mount_furniture", &"silla",
		startup.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.0)))
	var startup_holder := startup_chair.get_parent() as Node3D
	var employee_marker := Node3D.new()
	employee_marker.name = "EmployeeDeskMarker"
	startup_holder.add_child(employee_marker)
	var seated_worker := Node3D.new()
	seated_worker.name = "SeatedEmployee"
	employee_marker.add_child(seated_worker)

	# Per-building interior static batches exist inside their respective holders.
	var d2_holder: Node3D = map.call(&"interior_holder", &"d2")
	var nt_holder: Node3D = map.call(&"interior_holder", &"ntronix")
	_check(d2_holder != null and d2_holder.get_node_or_null(^"StaticBatches") != null,
		"D2 interior props are statically batched under D2's interior holder")
	_check(nt_holder != null and nt_holder.get_node_or_null(^"StaticBatches") != null,
		"Ntronix interior props are statically batched under Ntronix's interior holder")
	var stats: Dictionary = map.get_meta(&"static_batch_stats", {})
	_check(int(stats.get(Batcher.STAT_MERGED_MESHES, 0)) > 1500,
		"combined static batch stats still count interior merged meshes (got %s)" % stats.get(Batcher.STAT_MERGED_MESHES, 0))

	# Bind a stub player CharacterBody3D and place it far from all buildings.
	var player := _make_stub_player()
	root.add_child(player)
	player.global_position = FAR_POINT
	map.call(&"set_cull_viewer", player)
	await _settle()
	for id in BUILDINGS:
		var holder: Node3D = map.call(&"interior_holder", id)
		_check(not bool(map.call(&"is_interior_visible", id)), "%s interior is hidden from far point" % id)
		if holder != null:
			_check(not holder.visible, "%s interior holder.visible is false from far point" % id)
	_check(not house_chair.is_visible_in_tree(), "House furniture is hidden when player is far away")
	_check(not startup_chair.is_visible_in_tree(), "Startup furniture is hidden when player is far away")
	_check(not seated_worker.is_visible_in_tree(), "Seated office worker hides with the Startup interior")

	# NPC room signals must not make the viewer's distant building visible.
	var startup_room := map.get_node(^"StartupOffice/Rooms/F0Front") as Area3D
	var startup_box := _room_box(startup_room)
	var npc := _make_stub_player()
	npc.name = "StubNpc"
	npc.remove_from_group(&"player")
	root.add_child(npc)
	npc.global_position = Vector3(startup_box.get_center().x, startup_box.position.y + 0.05, startup_box.get_center().z)
	await _settle()
	_check(not bool(map.call(&"is_interior_visible", &"startup")),
		"another CharacterBody3D entering Startup does not expose it to a distant player")
	npc.queue_free()
	await _settle()

	var upper_shell := map.get_node_or_null(^"Ntronix/ntronix/Interior/UpperShell") as Node3D
	_check(upper_shell != null and upper_shell.is_visible_in_tree(),
		"Ntronix exterior upper shell stays visible when its interior is culled")

	# Move stub player into StartupOffice's ground-floor BuildingRoom.
	player.global_position = Vector3(startup_box.get_center().x, startup_box.position.y + 0.05, startup_box.get_center().z)
	await _settle()
	_check(bool(map.call(&"is_interior_visible", &"startup")), "Startup interior shows when player enters its BuildingRoom")
	_check(startup_chair.is_visible_in_tree(), "Startup furniture is visible while inside Startup")
	_check(seated_worker.is_visible_in_tree(), "Seated office worker shows with the Startup interior")
	for other in [&"house", &"d2", &"enterprise"]:
		_check(not bool(map.call(&"is_interior_visible", other)),
			"%s interior stays hidden while player is inside Startup" % other)
	_check(bool(map.call(&"is_interior_visible", &"ntronix")),
		"nearby Ntronix interior stays visible while player is inside Startup")
	_check(not house_chair.is_visible_in_tree(), "House furniture stays hidden while inside Startup")

	# Leave StartupOffice back to the far point.
	player.global_position = FAR_POINT
	await _settle()
	_check(not bool(map.call(&"is_interior_visible", &"startup")),
		"Startup interior hides after leaving its BuildingRoom and moving away")
	_check(not seated_worker.is_visible_in_tree(), "Seated office worker hides after leaving Startup")

	# Move stub player into EnterpriseOffice's ground-floor BuildingRoom.
	var ent_room := map.get_node(^"EnterpriseOffice/Rooms/F0Front") as Area3D
	var ent_box := _room_box(ent_room)
	player.global_position = Vector3(ent_box.get_center().x, ent_box.position.y + 0.05, ent_box.get_center().z)
	await _settle()
	_check(bool(map.call(&"is_interior_visible", &"enterprise")),
		"Enterprise interior shows when player enters its BuildingRoom")
	for other in [&"house", &"d2", &"ntronix", &"startup"]:
		_check(not bool(map.call(&"is_interior_visible", other)),
			"%s interior stays hidden while player is inside Enterprise" % other)

	# Keep a nearby shop visible through a window while the player occupies House.
	player.global_position = house.to_global(Vector3(0.0, 1.0, 2.5))
	map.call(&"refresh_interior_culling")
	_check(bool(map.call(&"is_interior_visible", &"d2")),
		"D2 interior stays visible from the neighbouring House through its window")
	await _settle()

	# Jitter around the 26 m show boundary must not hide a visible interior until 32 m.
	var house_bounds: AABB = MAP_SCRIPT.FURNISHING_INTERIORS[^"House"]
	var west_edge := house.to_global(Vector3(house_bounds.end.x, 0.0, 0.0))
	player.global_position = Vector3(west_edge.x - 32.2, 0.5, west_edge.z)
	map.call(&"refresh_interior_culling")
	_check(not bool(map.call(&"is_interior_visible", &"house")), "House hides beyond its 32 m hide threshold")
	player.global_position.x = west_edge.x - 26.2
	map.call(&"refresh_interior_culling")
	_check(not bool(map.call(&"is_interior_visible", &"house")), "House stays hidden beyond its 26 m show threshold")
	player.global_position.x = west_edge.x - 25.8
	map.call(&"refresh_interior_culling")
	_check(bool(map.call(&"is_interior_visible", &"house")), "House shows inside its 26 m threshold")
	player.global_position.x = west_edge.x - 26.2
	map.call(&"refresh_interior_culling")
	_check(bool(map.call(&"is_interior_visible", &"house")), "House stays visible during jitter near 26 m")
	player.global_position.x = west_edge.x - 32.2
	map.call(&"refresh_interior_culling")
	_check(not bool(map.call(&"is_interior_visible", &"house")), "House hides beyond its 32 m hide threshold")
	player.global_position.x = west_edge.x - 31.8
	map.call(&"refresh_interior_culling")
	_check(not bool(map.call(&"is_interior_visible", &"house")), "House stays hidden during jitter near 32 m")

	# Door-distance check: approach D2's entrance from outside.
	var d2_door := _door_position(map.get_node(^"D2/d2/EntranceDoor"))
	player.global_position = d2_door + Vector3(0.0, 0.0, 8.0)
	await _settle()
	_check(bool(map.call(&"is_interior_visible", &"d2")),
		"D2 interior shows when player approaches within door cull distance")
	_check(not bool(map.call(&"is_interior_visible", &"ntronix")),
		"Ntronix stays hidden while player is outside D2")

	# Door-distance check: approach Ntronix's entrance from the north road sidewalk.
	var nt_door := _door_position(map.get_node(^"Ntronix/ntronix/EntranceDoor"))
	player.global_position = nt_door + Vector3(-5.0, 0.0, 0.0)
	await _settle()
	_check(bool(map.call(&"is_interior_visible", &"ntronix")),
		"Ntronix interior shows when player approaches its entrance")
	var nt_clerk := map.get_node(^"Ntronix/ntronix/Interior/ShopClerk") as Node3D
	_check(nt_clerk.is_visible_in_tree(), "Ntronix clerk shows with Ntronix interior")
	player.global_position = FAR_POINT
	await _settle()
	_check(not nt_clerk.is_visible_in_tree(), "Ntronix clerk hides with Ntronix interior")

	player.free()
	map.free()
	_finish()


func _make_stub_player() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = "StubPlayer"
	body.collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	body.add_to_group(&"player")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	return body


func _room_box(room: Area3D) -> AABB:
	var volume := room.get_node(^"Volume") as CollisionShape3D
	var size := (volume.shape as BoxShape3D).size
	return AABB(volume.global_position - size * 0.5, size)


func _door_position(door: Node3D) -> Vector3:
	for child in door.get_children():
		if child is Area3D and child.get_child_count() > 0 and child.get_child(0) is CollisionShape3D:
			return (child.get_child(0) as CollisionShape3D).global_position
	return door.global_position


func _settle() -> void:
	for _i in SETTLE_FRAMES:
		await physics_frame
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("[test_interior_culling] PASS: per-building interior culling tracks rooms, windows, hysteresis and static batches.")
		quit(0)
		return
	for failure in _failures:
		print("[test_interior_culling] FAIL: %s" % failure)
	quit(1)
