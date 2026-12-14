extends SceneTree
## Office navigation builds one walk graph per floor and rebuilds it only after furniture
## changes (T-218: A20-002).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_office_navigation_cache.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	for _i in 4:
		await process_frame
	await physics_frame
	var office := map.get_node(^"StartupOffice") as Node3D
	# A conference table across the room: the straight line is blocked, so a graph is used.
	map.call(&"mount_furniture", &"mesa_reuniones", office.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.5)))
	for _i in 3:
		await physics_frame
	var from := office.to_global(Vector3(-2.2, 0.115, 0.5))
	var to := office.to_global(Vector3(2.2, 0.115, 0.5))

	_check(int(map.call(&"office_walk_graph_builds")) == 0, "no graph is built before the first request")
	var started := Time.get_ticks_usec()
	var first: PackedVector3Array = map.call(&"meeting_walk", &"startup", from, to, RID())
	var first_ms := (Time.get_ticks_usec() - started) / 1000.0
	_check(int(map.call(&"office_walk_graph_builds")) == 1, "the first request builds the floor graph once")
	_check(first.size() >= 2, "the blocked straight line is walked around (%d points)" % first.size())

	started = Time.get_ticks_usec()
	var second: PackedVector3Array = map.call(&"meeting_walk", &"startup", from, to, RID())
	var second_ms := (Time.get_ticks_usec() - started) / 1000.0
	_check(int(map.call(&"office_walk_graph_builds")) == 1, "a second request on an unchanged floor builds nothing")
	_check(first == second, "the cached graph gives the same route")
	var staff: PackedVector3Array = map.call(&"office_staff_route", &"startup_f0_front", office.to_global(Vector3(-1.0, 0.115, -1.0)), Vector3.BACK)
	var builds_after_staff := int(map.call(&"office_walk_graph_builds"))
	_check(not staff.is_empty() and builds_after_staff <= 2, "a staff route on the same floor reuses the graph (%d builds)" % builds_after_staff)
	var again: PackedVector3Array = map.call(&"office_staff_route", &"startup_f0_front", office.to_global(Vector3(-1.0, 0.115, -1.0)), Vector3.BACK)
	_check(int(map.call(&"office_walk_graph_builds")) == builds_after_staff and again == staff, "the same staff route twice builds nothing")

	map.call(&"mount_furniture", &"silla", office.global_transform * Transform3D(Basis.IDENTITY, Vector3(1.0, 0.115, 1.5)))
	for _i in 3:
		await physics_frame
	map.call(&"meeting_walk", &"startup", from, to, RID())
	_check(int(map.call(&"office_walk_graph_builds")) == builds_after_staff + 1, "placing furniture drops the graph and the next request rebuilds it")
	map.call(&"invalidate_office_navigation")
	map.call(&"meeting_walk", &"startup", from, to, RID())
	_check(int(map.call(&"office_walk_graph_builds")) == builds_after_staff + 2, "invalidate_office_navigation drops the graph")
	print("  first request %.1f ms, second %.1f ms (headless, informational)" % [first_ms, second_ms])

	map.free()
	if _failures == 0:
		print("PASS test_office_navigation_cache")
	else:
		printerr("FAIL test_office_navigation_cache: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok  ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
