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
	for node in map.find_children("*", "Light3D", true, false):
		var light := node as Light3D
		if light is OmniLight3D or light is SpotLight3D:
			_check(not light.shadow_enabled,
				"positional lights stay shadowless: %s" % light.get_path())
			_check(light.distance_fade_enabled and light.distance_fade_length > 0.0,
				"positional lights use distance fade: %s" % light.get_path())
	_check(map.get_node(^"StartupOffice/Lights").find_children("*", "OmniLight3D", false, false).size() == 4,
		"Startup keeps one positional light per room")
	_check(map.get_node(^"EnterpriseOffice/Lights").find_children("*", "OmniLight3D", false, false).size() == 9,
		"Enterprise keeps one positional light per room")

	var bank := map.get_node(^"StreetLamps") as Node3D
	var spots := bank.find_children("*", "SpotLight3D", false, false)
	bank.call(&"apply_hour", 22.0)
	bank.call(&"_refresh_spot_budget")
	_check(_visible_lights(spots).size() == STREET_LIGHT_BUDGET,
		"the street light budget keeps a stable default set when no camera or player exists")

	var camera := Camera3D.new()
	camera.name = "LightBudgetCamera"
	root.add_child(camera)
	camera.current = true
	var cycle := map.get_node_or_null(^"VisualProfile/DayNightCycle") as DayNightCycle
	if cycle != null:
		cycle.set_time_of_day(22.0)
	map.call(&"set_cull_viewer", camera)
	bank.call(&"apply_hour", 22.0)
	camera.global_position = Vector3(-6.15, 2.0, -21.0)
	await _wait_for_light_update()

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

	# A replacement less than 2 m closer must not displace an active light.
	for index in spots.size():
		var position_x := float(index)
		if index == STREET_LIGHT_BUDGET:
			position_x = 5.8
		elif index > STREET_LIGHT_BUDGET:
			position_x = 1000.0 + index
		(spots[index] as SpotLight3D).global_position = Vector3(position_x, 4.0, 0.0)
	camera.global_position = Vector3.ZERO
	bank.call(&"_refresh_spot_budget")
	_check((spots[0] as SpotLight3D).visible and not (spots[STREET_LIGHT_BUDGET] as SpotLight3D).visible,
		"the nearest six spots are selected after repositioning the test lamps")
	camera.global_position = Vector3(3.7, 4.0, 0.0)
	bank.call(&"_refresh_spot_budget")
	_check((spots[0] as SpotLight3D).visible and not (spots[STREET_LIGHT_BUDGET] as SpotLight3D).visible,
		"a challenger 1.6 m closer does not replace an active spot")
	camera.global_position = Vector3(4.2, 4.0, 0.0)
	bank.call(&"_refresh_spot_budget")
	_check(not (spots[0] as SpotLight3D).visible and (spots[STREET_LIGHT_BUDGET] as SpotLight3D).visible,
		"a challenger more than 2 m closer replaces the farthest active spot")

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
	var startup_front := map.get_node(^"StartupOffice/Lights/F0Front") as OmniLight3D
	var startup_upper := map.get_node(^"StartupOffice/Lights/F1Front") as OmniLight3D
	_check(startup_front.is_visible_in_tree(), "the occupied office floor keeps its lights")
	_check(not startup_upper.visible, "other office floors disable their lights")
	_check(_visible_light_count(map) <= light_budget,
		"visible world lights stay within max_renderable_lights inside Startup")

	var upper_room := map.get_node(^"StartupOffice/Rooms/F1Front") as Area3D
	var upper_volume := upper_room.get_node(^"Volume") as CollisionShape3D
	camera.global_position = upper_volume.global_position
	map.call(&"refresh_interior_culling")
	await process_frame
	_check(startup_upper.is_visible_in_tree(), "the upper office floor lights when occupied")
	_check(not startup_front.visible, "the lower office floor turns off when not visible")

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
