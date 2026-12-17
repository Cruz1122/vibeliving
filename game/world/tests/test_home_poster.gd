extends SceneTree
## The starting home hangs the token-guard poster on the east wall behind the
## creator's stand: wall-mounted, inside the house and flat against the wall.

var _failed := false


func _initialize() -> void:
	var map: Node3D = (load("res://game/world/environment/model_playtest_map.tscn") as PackedScene).instantiate()
	root.add_child(map)
	await process_frame
	await physics_frame
	var house := map.get_node(^"House") as Node3D
	var poster: Dictionary = {}
	for entry: Dictionary in map.starting_furniture():
		if entry["product"] == &"decoracion_poster_token":
			poster = entry
	_check(not poster.is_empty(), "the starting home has the token-guard poster")
	if not poster.is_empty():
		var pose: Transform3D = poster["pose"]
		_check(poster["wall"], "the poster is wall-mounted")
		var model: Node3D = map.mount_furniture(&"decoracion_poster_token", pose, true)
		var bounds: AABB = map._bounds(model)
		_check(map.encloses_furniture(pose, bounds), "the poster is inside the house")
		var back := pose * Vector3(0, bounds.get_center().y, bounds.position.z)
		var space := map.get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(back, back - pose.basis.z * 0.2)
		query.exclude = _bodies(model)
		var hit := space.intersect_ray(query)
		_check(not hit.is_empty(), "a wall stands behind the poster")
		if not hit.is_empty():
			var gap := back.distance_to(hit.position)
			_check(gap < 0.04, "the poster sits flat on the wall (gap %.3f m)" % gap)
		var local := house.to_local(pose.origin)
		_check(local.x > 2.9, "the poster hangs on the east wall (x %.2f)" % local.x)
	quit(1 if _failed else 0)


func _bodies(node: Node) -> Array[RID]:
	var out: Array[RID] = []
	if node is CollisionObject3D:
		out.append((node as CollisionObject3D).get_rid())
	for child in node.get_children():
		out.append_array(_bodies(child))
	return out


func _check(ok: bool, what: String) -> void:
	if ok:
		print("PASS ", what)
	else:
		_failed = true
		push_error("FAIL " + what)
