extends SceneTree
## Headless behavior test for the world light budget (T-207).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_light_budget.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const STREET_LIGHT_BUDGET := 6
const FAR_POINT := Vector3(-42.0, 0.5, 42.0)

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	for _i in 4:
		await process_frame
	await physics_frame

	var camera := Camera3D.new()
	camera.name = "LightBudgetCamera"
	root.add_child(camera)
	camera.current = true
	var cycle := map.get_node_or_null(^"VisualProfile/DayNightCycle") as DayNightCycle
	if cycle != null:
		cycle.set_time_of_day(22.0)
	var bank := map.get_node(^"StreetLamps") as Node3D
	map.call(&"set_cull_viewer", camera)
	bank.call(&"apply_hour", 22.0)
	camera.global_position = Vector3(-6.15, 2.0, -21.0)
	await _wait_for_light_update()

	var spots := bank.find_children("*", "SpotLight3D", false, false)
	var visible_spots := _visible_lights(spots)
	_check(visible_spots.size() <= STREET_LIGHT_BUDGET,
		"at most %d street spot lights are visible (got %d)" % [STREET_LIGHT_BUDGET, visible_spots.size()])
	var nearest := _nearest_spot(spots, camera.global_position)
	_check(nearest != null and nearest.is_visible_in_tree(),
		"the nearest street spot light is visible at night")
	var farthest := _farthest_spot(spots, camera.global_position)
	_check(farthest != null and not farthest.is_visible_in_tree(),
		"a distant street spot light stays hidden at night")
	var light_budget := int(ProjectSettings.get_setting(
		"rendering/limits/opengl/max_renderable_lights", 64))
	_check(_visible_light_count(map) <= light_budget,
		"visible world lights stay within max_renderable_lights (%d)" % light_budget)

	camera.global_position = FAR_POINT
	map.call(&"refresh_interior_culling")
	await _wait_for_light_update()
	for path in [
		^"House/CeilingLight",
		^"D2/d2/Interior",
		^"Ntronix/ntronix/Interior/InteriorProps",
		^"StartupOffice/Lights",
		^"EnterpriseOffice/Lights",
	]:
		var holder := map.get_node(path)
		_check(_visible_lights_under(holder).is_empty(),
			"interior lights stay off outside and beyond the door cull distance: %s" % path)

	var startup_room := map.get_node(^"StartupOffice/Rooms/F0Front") as Area3D
	var volume := startup_room.get_node(^"Volume") as CollisionShape3D
	camera.global_position = volume.global_position
	map.call(&"refresh_interior_culling")
	await process_frame
	_check(not _visible_lights_under(map.get_node(^"StartupOffice/Lights")).is_empty(),
		"Startup lights turn on when the camera enters a room")
	_check(_visible_lights_under(map.get_node(^"EnterpriseOffice/Lights")).is_empty(),
		"Enterprise lights stay off while the camera is in Startup")
	_check(_visible_light_count(map) <= light_budget,
		"visible world lights stay within max_renderable_lights inside Startup")

	var d2_door := _door_position(map.get_node(^"D2/d2/EntranceDoor"))
	camera.global_position = d2_door + Vector3(0.0, 0.0, 8.0)
	map.call(&"refresh_interior_culling")
	await process_frame
	_check(not _visible_lights_under(map.get_node(^"D2/d2/Interior")).is_empty(),
		"D2 interior lights turn on within the door cull distance")

	map.free()
	camera.free()
	if _failures.is_empty():
		print("[test_light_budget] PASS: interior and street lights respect the visibility budget.")
		quit(0)
		return
	for failure in _failures:
		printerr("[test_light_budget] FAIL: ", failure)
	quit(1)


func _visible_lights(nodes: Array[Node]) -> Array[Light3D]:
	var result: Array[Light3D] = []
	for node in nodes:
		var light := node as Light3D
		if light != null and light.is_visible_in_tree():
			result.append(light)
	return result


func _visible_light_count(node: Node) -> int:
	return _visible_lights(node.find_children("*", "Light3D", true, false)).size()


func _visible_lights_under(node: Node) -> Array[Light3D]:
	var lights: Array[Node] = []
	if node is Light3D:
		lights.append(node)
	lights.append_array(node.find_children("*", "Light3D", true, false))
	return _visible_lights(lights)


func _nearest_spot(nodes: Array[Node], position: Vector3) -> SpotLight3D:
	var nearest: SpotLight3D
	var best_distance := INF
	for node in nodes:
		var spot := node as SpotLight3D
		if spot == null:
			continue
		var distance := spot.global_position.distance_squared_to(position)
		if distance < best_distance:
			best_distance = distance
			nearest = spot
	return nearest


func _farthest_spot(nodes: Array[Node], position: Vector3) -> SpotLight3D:
	var farthest: SpotLight3D
	var best_distance := -1.0
	for node in nodes:
		var spot := node as SpotLight3D
		if spot == null:
			continue
		var distance := spot.global_position.distance_squared_to(position)
		if distance > best_distance:
			best_distance = distance
			farthest = spot
	return farthest


func _door_position(door: Node3D) -> Vector3:
	for child in door.get_children():
		if child is Area3D and child.get_child_count() > 0 and child.get_child(0) is CollisionShape3D:
			return (child.get_child(0) as CollisionShape3D).global_position
	return door.global_position


func _wait_for_light_update() -> void:
	await create_timer(0.35).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
