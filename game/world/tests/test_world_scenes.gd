extends SceneTree
## Headless walk test for the street, the house, and the office buildings (#126, #127, #130).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_world_scenes.gd
##
## A capsule with the player's size walks the street. It is stepped with
## move_and_slide() many times inside one physics frame, so a 40 m walk costs
## milliseconds instead of seconds. Expected values come from the cards and from
## game/app/player/fps_controller.tscn, never from the scenes under test.

const STREET_SCENE: PackedScene = preload("res://game/world/environment/freelancer_street.tscn")
const STARTUP_SCENE: PackedScene = preload("res://game/world/buildings/startup_office.tscn")
const ENTERPRISE_SCENE: PackedScene = preload("res://game/world/buildings/enterprise_office.tscn")
const CollisionLayers := preload("res://game/core/physics/collision_layers.gd")

const TARGET_GROUP: StringName = &"world_interaction_target"
const ROOM_GROUP: StringName = &"world_room"
const SLOT_GROUP: StringName = &"world_station_slot"
const MATERIALS_DIR: String = "res://game/world/materials/"

## #126 "Valores": the six interaction ids of the street.
const EXPECTED_IDS: Array[StringName] = [
	&"bed", &"computer", &"door_startup", &"door_enterprise", &"shop_d2", &"shop_ntronix",
]

# Player body from fps_controller.tscn and FpsController defaults.
const PLAYER_RADIUS: float = 0.35
const PLAYER_HEIGHT: float = 1.8
const EYE_HEIGHT: float = 1.6
const WALK_SPEED: float = 4.5
const REACH: float = 2.5

## #126: from the house, any door is less than 30 s away on foot.
const MAX_WALK_SECONDS: float = 30.0
## #130: at least 15 stations fit in Enterprise.
const MIN_ENTERPRISE_SLOTS: int = 15
const FLOOR_HEIGHT: float = 3.2
const FLOOR_TOLERANCE: float = 0.15
## A push must end this close to the contact point: not through the wall, not short of it.
const CONTACT_TOLERANCE: float = 0.1

const STEP: float = 1.0 / 60.0
const ARRIVE_DISTANCE: float = 0.2
## Long enough to cross the widest open stretch before a wall (about 21 m).
const PUSH_SECONDS: float = 6.0
const SETTLE_FRAMES: int = 3

# Walk routes in street coordinates (x, z at the feet). The house door is at x = -24.2.
const HOUSE_EXIT: Array[Vector2] = [Vector2(-24.2, 10.0), Vector2(-24.2, 5.5), Vector2(-24.2, 2.0)]
const ROUTES: Dictionary = {
	&"computer": [Vector2(-24.3, 12.0)],
	&"bed": [Vector2(-20.0, 13.5)],
	&"shop_d2": [Vector2(-9.0, 2.0), Vector2(-9.0, 5.5)],
	&"shop_ntronix": [Vector2(5.0, 2.0), Vector2(5.0, 5.5)],
	&"door_startup": [Vector2(-19.0, -2.0), Vector2(-19.0, -5.5)],
	&"door_enterprise": [Vector2(3.0, -2.0), Vector2(3.0, -5.5)],
}
const INDOOR_IDS: Array[StringName] = [&"computer", &"bed"]

# Inside the open buildings: to the top floor and back down.
const STARTUP_UP: Array[Vector2] = [
	Vector2(-19.0, -8.0), Vector2(-24.95, -8.0), Vector2(-24.95, -14.6), Vector2(-20.0, -14.6),
]
const STARTUP_DOWN: Array[Vector2] = [Vector2(-24.95, -14.6), Vector2(-24.95, -8.0)]
const ENTERPRISE_UP: Array[Vector2] = [
	Vector2(3.0, -8.0), Vector2(-4.95, -8.0), Vector2(-4.95, -14.6), Vector2(-1.0, -14.6),
	Vector2(-1.0, -12.0), Vector2(-1.0, -8.0), Vector2(10.95, -8.0), Vector2(10.95, -14.6),
	Vector2(5.0, -14.6),
]
const ENTERPRISE_DOWN: Array[Vector2] = [
	Vector2(10.95, -14.6), Vector2(10.95, -8.0), Vector2(-1.0, -8.0), Vector2(-1.0, -14.6),
	Vector2(-4.95, -14.6), Vector2(-4.95, -8.0),
]

var _failures: Array[String] = []
var _room_events: Array[String] = []
var _space: PhysicsDirectSpaceState3D
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _initialize() -> void:
	_run()


func _run() -> void:
	_check_standalone_buildings()

	var street: Node3D = STREET_SCENE.instantiate()
	root.add_child(street)
	var walker := _make_walker()
	street.add_child(walker)
	for _frame in SETTLE_FRAMES:
		await physics_frame
	_space = walker.get_world_3d().direct_space_state

	_check_scene_rules(street)
	var targets := _check_targets(street)
	_check_rooms_and_slots(street)

	# Walking happens inside this physics frame so move_and_slide() uses the physics step.
	await physics_frame
	if _check_step_length(walker):
		_check_routes(street, walker, targets)
		_check_pushes(walker)
		_check_buildings_walkable(walker, targets)

	await _check_room_signals(street, walker)

	street.free()
	if _failures.is_empty():
		print("[test_world_scenes] PASS: street, house and offices meet the walk and interaction checks.")
		quit(0)
		return
	for failure in _failures:
		print("[test_world_scenes] FAIL: %s" % failure)
	quit(1)


func _check_standalone_buildings() -> void:
	for entry in [[STARTUP_SCENE, 4, 2], [ENTERPRISE_SCENE, 9, 3]]:
		var building: Node3D = (entry[0] as PackedScene).instantiate()
		var label := building.name
		var spawn := building.get_node_or_null(^"Spawn") as Marker3D
		_assert(spawn != null, "%s has a Spawn marker when opened alone" % label)
		var rooms := building.find_children("*", "Area3D")
		_assert(rooms.size() == entry[1], "%s has %d rooms, found %d" % [label, entry[1], rooms.size()])
		var floors := {}
		for room in rooms:
			floors[String(room.get(&"room_id")).split("_")[1]] = true
		_assert(floors.size() == entry[2], "%s has rooms on %d floors, found %d" % [label, entry[2], floors.size()])
		building.free()


func _check_scene_rules(street: Node3D) -> void:
	var spawn := street.get_node_or_null(^"Spawn") as Marker3D
	_assert(spawn != null, "street root has a direct Spawn child")
	if spawn != null:
		_assert(is_zero_approx(spawn.global_position.y), "Spawn stands on the floor (y = 0)")
		_assert(spawn.global_basis.is_equal_approx(Basis.IDENTITY), "Spawn faces -Z with no tilt")
	_assert(street.find_children("*", "Camera3D").is_empty(), "the world adds no Camera3D; the player owns the camera")
	_assert(street.find_children("*", "WorldEnvironment").size() == 1, "the street has exactly one WorldEnvironment")
	_check_crosswalk_above_lane(street)
	for node in street.find_children("*", "StaticBody3D"):
		var material = node.get(&"material")
		if material is Material:
			_assert(
				(material as Material).resource_path.begins_with(MATERIALS_DIR),
				"%s uses a kit material from %s" % [street.get_path_to(node), MATERIALS_DIR]
			)


## Crosswalk3 crosses Lane5 at z = 0. Their top faces used to share y = 0.035
## and z-fight; the crosswalk now sits 1 mm higher.
func _check_crosswalk_above_lane(street: Node3D) -> void:
	var crosswalk := street.get_node_or_null(^"Ground/Crosswalk3") as Node3D
	var lane := street.get_node_or_null(^"Ground/Lane5") as Node3D
	_assert(crosswalk != null and lane != null, "the crossing and its lane exist")
	if crosswalk == null or lane == null:
		return
	_assert(crosswalk.global_position.y > lane.global_position.y + 0.0005,
		"the crosswalk sits above the lane marking (%.4f vs %.4f)"
		% [crosswalk.global_position.y, lane.global_position.y])


func _check_targets(street: Node3D) -> Dictionary:
	var by_id := {}
	for node in street.get_tree().get_nodes_in_group(TARGET_GROUP):
		var id = node.get_meta(&"interactable_id", &"")
		_assert(id is StringName and not (id as StringName).is_empty(), "%s has a StringName interactable_id" % node.name)
		_assert(not by_id.has(id), "interactable_id %s is unique" % id)
		_assert(node is StaticBody3D, "%s is the StaticBody3D the interaction ray reports" % id)
		_assert(node is CollisionObject3D and (node as CollisionObject3D).collision_layer & 1, "%s is on collision layer 1" % id)
		_assert(node.get_meta(&"interaction_kind", &"") is StringName, "%s has a StringName interaction_kind" % id)
		_assert(not String(node.get_meta(&"prompt_text", "")).is_empty(), "%s has a prompt_text" % id)
		by_id[id] = node
	for id in EXPECTED_IDS:
		_assert(by_id.has(id), "target %s exists" % id)
	_assert(by_id.size() == EXPECTED_IDS.size(), "exactly %d targets, found %d" % [EXPECTED_IDS.size(), by_id.size()])
	return by_id


func _check_rooms_and_slots(street: Node3D) -> void:
	var rooms := {}
	for room in street.get_tree().get_nodes_in_group(ROOM_GROUP):
		var id: StringName = room.get(&"room_id")
		_assert(not rooms.has(id), "room_id %s is unique" % id)
		rooms[id] = _room_box(room)
	var enterprise_slots := 0
	var floors_with_slots := {}
	for slot in street.get_tree().get_nodes_in_group(SLOT_GROUP):
		var room_id: StringName = slot.get_meta(&"room_id", &"")
		_assert(rooms.has(room_id), "station slot %s names an existing room (%s)" % [slot.name, room_id])
		if not rooms.has(room_id):
			continue
		var box: AABB = rooms[room_id]
		var feet := (slot as Node3D).global_position + Vector3.UP * 0.05
		_assert(box.has_point(feet), "station slot %s lies inside room %s" % [slot.name, room_id])
		var parts := String(room_id).split("_")
		floors_with_slots[parts[0] + parts[1]] = true
		if parts[0] == "enterprise":
			enterprise_slots += 1
	_assert(enterprise_slots >= MIN_ENTERPRISE_SLOTS, "Enterprise fits %d stations, found %d slots" % [MIN_ENTERPRISE_SLOTS, enterprise_slots])
	for floor_key in ["startupf0", "startupf1", "enterprisef0", "enterprisef1", "enterprisef2"]:
		_assert(floors_with_slots.has(floor_key), "%s has a station slot" % floor_key)


func _check_step_length(walker: CharacterBody3D) -> bool:
	_place(walker, Vector2(0.0, 0.0))
	for _step in 10:
		_step_walker(walker, Vector3.ZERO)
	var start := walker.global_position
	_step_walker(walker, Vector3.RIGHT * WALK_SPEED)
	var moved := walker.global_position.distance_to(start)
	var ok := absf(moved - WALK_SPEED * STEP) < 0.005
	_assert(ok, "one move_and_slide() step moves %.4f m, expected %.4f (physics delta)" % [moved, WALK_SPEED * STEP])
	return ok


func _check_routes(street: Node3D, walker: CharacterBody3D, targets: Dictionary) -> void:
	var spawn := (street.get_node(^"Spawn") as Marker3D).global_position
	for id: StringName in EXPECTED_IDS:
		_place(walker, Vector2(spawn.x, spawn.z))
		var route: Array[Vector2] = []
		if id not in INDOOR_IDS:
			route.append_array(HOUSE_EXIT)
		for point in ROUTES[id]:
			route.append(point)
		var seconds := _walk(walker, route, MAX_WALK_SECONDS)
		_assert(seconds >= 0.0, "%s is reachable from Spawn within %.0f s (stopped at %s)" % [id, MAX_WALK_SECONDS, walker.global_position])
		if seconds >= 0.0:
			print("[test_world_scenes] walk Spawn -> %s: %.1f s" % [id, seconds])
		if targets.has(id):
			_check_reach(walker, targets[id], id)


func _check_reach(walker: CharacterBody3D, target: Node3D, id: StringName) -> void:
	var eye := walker.global_position + Vector3.UP * EYE_HEIGHT
	var direction := eye.direction_to(target.global_position)
	var query := PhysicsRayQueryParameters3D.create(eye, eye + direction * REACH)
	query.collide_with_areas = true
	query.exclude = [walker.get_rid()]
	var hit := _space.intersect_ray(query)
	_assert(not hit.is_empty() and hit.collider == target, "the interaction ray reaches %s first (hit %s)" % [id, hit.get("collider")])


func _check_pushes(walker: CharacterBody3D) -> void:
	# [start, push direction, axis, face of the blocker, blocker ahead on +axis?, blocker]
	var cases := [
		[Vector2(-22.0, 11.0), Vector3.BACK, 2, 14.8, true, "house back wall"],
		[Vector2(-22.0, 11.0), Vector3.RIGHT, 0, -18.2, true, "house side wall"],
		[Vector2(-9.0, 5.5), Vector3.BACK, 2, 6.9, true, "D2 door"],
		[Vector2(5.0, 5.5), Vector3.BACK, 2, 6.9, true, "Ntronix door"],
		[Vector2(-19.0, -5.5), Vector3.FORWARD, 2, -6.9, false, "locked Startup door"],
		[Vector2(3.0, -5.5), Vector3.FORWARD, 2, -6.9, false, "locked Enterprise door"],
		[Vector2(-23.0, -5.5), Vector3.FORWARD, 2, -7.0, false, "Startup facade"],
		[Vector2(25.0, 2.0), Vector3.RIGHT, 0, 31.8, true, "east street barrier"],
		[Vector2(-25.0, 2.0), Vector3.LEFT, 0, -31.8, false, "west street barrier"],
		[Vector2(-8.0, -3.0), Vector3.FORWARD, 2, -24.0, false, "north map limit"],
		[Vector2(-17.0, 3.0), Vector3.BACK, 2, 18.0, true, "south map limit"],
	]
	for entry in cases:
		_place(walker, entry[0])
		_push(walker, entry[1] * WALK_SPEED, PUSH_SECONDS)
		var value: float = walker.global_position[entry[2]]
		var contact: float = entry[3] - PLAYER_RADIUS if entry[4] else entry[3] + PLAYER_RADIUS
		_assert(absf(value - contact) <= CONTACT_TOLERANCE, "the %s stops the player at %.2f (reached %.2f)" % [entry[5], contact, value])


func _check_buildings_walkable(walker: CharacterBody3D, targets: Dictionary) -> void:
	for id in [&"door_startup", &"door_enterprise"]:
		if targets.has(id):
			targets[id].call(&"set_open", true)
	_place(walker, Vector2(-19.0, -5.5))
	var up := _walk(walker, STARTUP_UP, 60.0)
	_assert(up >= 0.0 and absf(walker.global_position.y - FLOOR_HEIGHT) < FLOOR_TOLERANCE,
		"Startup: the stairs reach floor 1 (at %s)" % walker.global_position)
	var down := _walk(walker, STARTUP_DOWN, 60.0)
	_assert(down >= 0.0 and absf(walker.global_position.y) < FLOOR_TOLERANCE,
		"Startup: the stairs lead back down (at %s)" % walker.global_position)
	_place(walker, Vector2(3.0, -5.5))
	var climb := _walk(walker, ENTERPRISE_UP, 90.0)
	_assert(climb >= 0.0 and absf(walker.global_position.y - 2.0 * FLOOR_HEIGHT) < FLOOR_TOLERANCE,
		"Enterprise: the stairs reach floor 2 (at %s)" % walker.global_position)
	var descent := _walk(walker, ENTERPRISE_DOWN, 90.0)
	_assert(descent >= 0.0 and absf(walker.global_position.y) < FLOOR_TOLERANCE,
		"Enterprise: the stairs lead back down to the ground floor (at %s)" % walker.global_position)


func _check_room_signals(street: Node3D, walker: CharacterBody3D) -> void:
	var rooms := street.get_tree().get_nodes_in_group(ROOM_GROUP)
	# Rooms only report the player (T-128, A20-001): the walker stands in for them here.
	walker.add_to_group(WorldInteractable.PLAYER_GROUP)
	for room in rooms:
		room.connect(&"player_entered_room", func(id: StringName) -> void: _room_events.append("in:%s" % id))
		room.connect(&"player_left_room", func(id: StringName) -> void: _room_events.append("out:%s" % id))
	for room in rooms:
		var box := _room_box(room)
		walker.velocity = Vector3.ZERO
		walker.global_position = Vector3(box.get_center().x, box.position.y + 0.05, box.get_center().z)
		for _frame in SETTLE_FRAMES:
			await physics_frame
		_assert(("in:%s" % room.get(&"room_id")) in _room_events, "room %s reports player_entered_room" % room.get(&"room_id"))
	walker.global_position = Vector3(0.0, 0.05, 0.0)
	for _frame in SETTLE_FRAMES:
		await physics_frame
	for room in rooms:
		_assert(("out:%s" % room.get(&"room_id")) in _room_events, "room %s reports player_left_room" % room.get(&"room_id"))


func _room_box(room: Node) -> AABB:
	var volume := room.get_node(^"Volume") as CollisionShape3D
	var size := (volume.shape as BoxShape3D).size
	return AABB(volume.global_position - size * 0.5, size)


func _make_walker() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = "Walker"
	body.collision_layer = CollisionLayers.STATIC_WORLD | CollisionLayers.CHARACTERS
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = PLAYER_HEIGHT
	shape.shape = capsule
	shape.position.y = PLAYER_HEIGHT * 0.5
	body.add_child(shape)
	return body


func _place(walker: CharacterBody3D, point: Vector2) -> void:
	walker.velocity = Vector3.ZERO
	walker.global_position = Vector3(point.x, 0.02, point.y)


func _step_walker(walker: CharacterBody3D, horizontal: Vector3) -> void:
	var velocity := walker.velocity
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = 0.0 if walker.is_on_floor() else velocity.y - _gravity * STEP
	walker.velocity = velocity
	walker.move_and_slide()


## Walks the waypoints at player speed. Returns the simulated seconds, or -1.0 when
## the budget runs out first (the route is blocked).
func _walk(walker: CharacterBody3D, waypoints: Array[Vector2], budget: float) -> float:
	var elapsed := 0.0
	for point in waypoints:
		while true:
			var flat := Vector2(walker.global_position.x, walker.global_position.z)
			var to_point := point - flat
			if to_point.length() <= ARRIVE_DISTANCE:
				break
			if elapsed > budget:
				return -1.0
			var direction := to_point.normalized()
			_step_walker(walker, Vector3(direction.x, 0.0, direction.y) * WALK_SPEED)
			elapsed += STEP
	return elapsed


func _push(walker: CharacterBody3D, velocity: Vector3, seconds: float) -> void:
	var steps := int(seconds / STEP)
	for _step in steps:
		_step_walker(walker, velocity)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
