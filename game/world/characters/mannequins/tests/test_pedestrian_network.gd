extends SceneTree
## Sidewalk bots stay outdoors, cross only on a crossing, and turn back at a wall.
##
##   godot --headless --path . -s res://game/world/characters/mannequins/tests/test_pedestrian_network.gd

const Network := preload("res://game/world/characters/mannequins/pedestrian_network.gd")
const Pedestrian := preload("res://game/world/characters/mannequins/mannequin_pedestrian.gd")

## Same plan footprints the map keeps clear of grass. A walker must stay outside them.
const BLOCKED: Array[Rect2] = [
	Rect2(-26.3, -18.2, 13.5, 9.1),
	Rect2(-24.8, 14.5, 7.6, 7.3),
	Rect2(16.1, -22.3, 9.8, 8.8),
	Rect2(11.5, 17.7, 15.4, 12.8),
	Rect2(15.5, -11.5, 7.0, 4.3),
	Rect2(-23.2, -11.2, 7.2, 4.0),
	Rect2(-33.0, -35.0, 18.0, 9.6),
]

## One look for every walker: the test checks movement, and each Avatar.build costs ~0.15 s.
const LOOK := {"sex": "male", "top": 1, "bottom": 1, "hair": 1}

## Each scenario advances walkers a fixed number of physics ticks of the shipped step
## (1/60 s). Game time normally runs at real time, so 2650 ticks took ~45 s of waiting
## on process frames (~145 fps against 60 Hz physics). The test runs TIME_SCALE times
## faster: Godot's physics delta is time_scale / ticks_per_second, so scaling both keeps
## every tick at 1/60 s while ticks arrive TIME_SCALE times faster.
const TIME_SCALE := 8
const SHIPPED_STEP := 1.0 / 60.0
const ROAM_TICKS := 700
const POST_TICKS := 600
const WALL_TICKS := 600
const REJOIN_TICKS := 250

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var shipped_ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = shipped_ticks * TIME_SCALE
	Engine.time_scale = TIME_SCALE
	var network := Network.new()
	_assert(network.points.size() > 16, "the outdoor network has sidewalk and crossing points")
	_assert_clear(network)
	_assert_connected(network)
	_assert_crossings(network)
	_assert_choice(network)
	await _assert_roams(network)
	await _assert_passes_post(network)
	await _assert_turns_back(network)
	await _assert_rejoins(network)
	await _assert_keeps_two_waypoints(network)
	await _assert_sleeps_far_from_the_player(network)
	await _assert_head_look_checks_range_first(network)
	Engine.physics_ticks_per_second = shipped_ticks
	Engine.time_scale = 1.0
	if _failures.is_empty():
		print("OK: pedestrians follow outdoor paths and turn back at a wall.")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL: ", failure)
	quit(1)


func _assert_clear(network: RefCounted) -> void:
	var points: PackedVector3Array = network.points
	for index in points.size():
		var flat := Vector2(points[index].x, points[index].z)
		for rect in BLOCKED:
			_assert(not rect.grow(0.3).has_point(flat), "point %s stays outside buildings" % flat)
		_assert(flat.length() > 5.0, "no path point sits in the roundabout island")
		_assert(flat.y < 26.0, "the south path stops before the landslide")
		if absf(flat.x) >= 14.0:
			_assert(absf(flat.x) <= 27.0, "east and west sidewalks stay inside the truck and the barricades")
		if absf(flat.y) >= 14.0:
			_assert(flat.y > -40.0, "the north sidewalk stays inside the work zone")


func _assert_connected(network: RefCounted) -> void:
	var neighbors: Array = network.neighbors
	var seen: Dictionary = {0: true}
	var stack: Array[int] = [0]
	while not stack.is_empty():
		var current: int = stack.pop_back()
		var row: PackedInt32Array = neighbors[current]
		for index in row.size():
			var nxt := row[index]
			if not seen.has(nxt):
				seen[nxt] = true
				stack.append(nxt)
	_assert(seen.size() == network.points.size(), "every sidewalk and crossing is reachable")


func _assert_crossings(network: RefCounted) -> void:
	var points: PackedVector3Array = network.points
	var roads: Array[Vector2] = [Vector2(17.2, 0.0), Vector2(-17.2, 0.0), Vector2(0.0, 17.2), Vector2(0.0, -17.2)]
	for road in roads:
		var found := false
		for index in points.size():
			var flat := Vector2(points[index].x, points[index].z)
			if flat.distance_to(road) < 0.4:
				found = true
		_assert(found, "a crossing crosses the road at %s" % road)


func _assert_choice(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var neighbors: Array = network.neighbors
	var dead := -1
	for index in neighbors.size():
		if (neighbors[index] as PackedInt32Array).size() == 1:
			dead = index
			break
	_assert(dead >= 0, "each sidewalk has an end")
	var picks: Dictionary = {}
	for _try in 12:
		var nxt: int = network.next_index(dead, -1, rng)
		picks[nxt] = true
	_assert(picks.size() == 1, "a path end has one way to go")
	var junction := -1
	for index in neighbors.size():
		var row: PackedInt32Array = neighbors[index]
		if row.size() >= 3:
			junction = index
			break
	_assert(junction >= 0, "a sidewalk meets a crossing")
	var came_from: int = (neighbors[junction] as PackedInt32Array)[0]
	var onward: Dictionary = {}
	for _try in 40:
		var nxt: int = network.next_index(junction, came_from, rng)
		onward[nxt] = true
		_assert(nxt != came_from, "a junction does not send the walker straight back")
	_assert(onward.size() >= 2, "the walker can leave a junction either way")


func _assert_roams(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	var start := Vector2(26.0, -6.55)
	walker.begin_network(
		LOOK,
		network,
		&"pedestrian_2",
		"Andrés Melo",
		rng,
		start,
	)
	var origin := walker.global_position
	await physics_frame
	_assert(is_equal_approx(walker.get_physics_process_delta_time(), SHIPPED_STEP),
		"a physics tick lasts the shipped 1/60 s (%.5f)" % walker.get_physics_process_delta_time())
	await _ticks(ROAM_TICKS)
	var travelled := walker.global_position - origin
	travelled.y = 0.0
	_assert(travelled.length() > 5.0, "the walker leaves the spot and follows the street (%.2f m)" % travelled.length())
	_assert(not walker.is_asleep(), "without a camera the walker never sleeps")
	walker.free()


func _assert_passes_post(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin_network(
		LOOK,
		network,
		&"pedestrian_1",
		"Lucía Pardo",
		rng,
		Vector2(26.0, 6.55),
	)
	var post := StaticBody3D.new()
	post.collision_layer = 1
	post.collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.11
	shape.height = 2.4
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 1.2
	post.add_child(collision)
	post.position = Vector3(22.0, 0.0, 6.55)
	root.add_child(post)
	await _ticks(POST_TICKS)
	_assert(walker.global_position.x < 19.5, "the walker goes around the lamp and keeps going (x %.2f)" % walker.global_position.x)
	walker.free()
	post.free()
	await _assert_passes_side_post(network)


## A sidewalk post stands beside the line, not on it. The walker still has to
## touch it and step around, instead of passing through the shaft.
func _assert_passes_side_post(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin_network(
		LOOK,
		network,
		&"pedestrian_2",
		"Andrés Melo",
		rng,
		Vector2(26.0, 6.55),
	)
	var post := StaticBody3D.new()
	post.collision_layer = 1
	post.collision_mask = 0
	var shape := CapsuleShape3D.new()
	shape.radius = 0.11
	shape.height = 2.4
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 1.2
	post.add_child(collision)
	post.position = Vector3(22.0, 0.0, 6.15)
	root.add_child(post)
	var nearest := 99.0
	for _tick in POST_TICKS:
		await physics_frame
		var gap := walker.global_position - post.position
		gap.y = 0.0
		nearest = minf(nearest, gap.length())
	_assert(nearest > 0.35, "the walker does not enter the side lamp (gap %.2f)" % nearest)
	_assert(walker.global_position.x < 19.5, "the walker steps around the side lamp and keeps the street (x %.2f)" % walker.global_position.x)
	walker.free()
	post.free()


func _assert_turns_back(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	var start := Vector2(26.0, -6.55)
	walker.begin_network(
		LOOK,
		network,
		&"pedestrian_2",
		"Andrés Melo",
		rng,
		start,
	)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 2.4, 4.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 1.2
	wall.add_child(collision)
	wall.position = Vector3(22.0, 0.0, -6.55)
	root.add_child(wall)
	var saw_wall := false
	var came_back := false
	for _tick in WALL_TICKS:
		await physics_frame
		if walker.global_position.x < 23.2:
			saw_wall = true
		if saw_wall and walker.global_position.x > 24.5:
			came_back = true
	_assert(saw_wall, "the walker reaches the wall")
	_assert(came_back, "the walker turns back instead of pushing the wall (x %.2f)" % walker.global_position.x)
	walker.free()
	wall.free()


func _assert_rejoins(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin_network(
		LOOK,
		network,
		&"pedestrian_1",
		"Lucía Pardo",
		rng,
		Vector2(22.0, 6.55),
	)
	walker.global_position = Vector3(0.0, 0.2, 8.0)
	var points: PackedVector3Array = network.points
	var started := _nearest_gap(points, walker.global_position)
	await _ticks(REJOIN_TICKS)
	var ended := _nearest_gap(points, walker.global_position)
	_assert(ended < started - 0.8, "a walker off the path walks back to it (%.2f -> %.2f)" % [started, ended])
	walker.free()


## Walking the network for a long time never grows the waypoint list (A21-016).
func _assert_keeps_two_waypoints(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin_network(LOOK, network, &"pedestrian_3", "Nora Beltrán", rng, Vector2(-22.0, -6.55))
	var arrivals := 0
	var node: int = walker.get("_node")
	var largest := 0
	for _tick in 2400:
		await physics_frame
		var now: int = walker.get("_node")
		if now != node:
			arrivals += 1
			node = now
		largest = maxi(largest, (walker.get("_waypoints") as PackedVector3Array).size())
	_assert(arrivals >= 4, "the walker reached several junctions (%d)" % arrivals)
	_assert(largest <= 2, "the waypoint list keeps only the stretch being walked (largest %d)" % largest)
	var waypoints: PackedVector3Array = walker.get("_waypoints")
	_assert(int(walker.get("_cursor")) == waypoints.size() - 1, "the cursor points at the last waypoint")
	walker.free()


## A walker far from the camera, or with the player inside a building, does not simulate
## (A21-007); it wakes when the player comes near or comes out.
func _assert_sleeps_far_from_the_player(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin_network(LOOK, network, &"pedestrian_2", "Andrés Melo", rng, Vector2(26.0, -6.55))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.global_position = walker.global_position + Vector3(8.0, 1.6, 0.0)
	await _ticks(60)
	_assert(not walker.is_asleep() and walker.is_physics_processing(), "a walker near the camera is awake")
	camera.global_position = walker.global_position + Vector3(120.0, 1.6, 0.0)
	await _ticks(60)
	_assert(walker.is_asleep(), "a walker far from the camera sleeps")
	_assert(not walker.is_physics_processing(), "a sleeping walker has no physics processing")
	_assert(walker.get_node("Avatar").process_mode == Node.PROCESS_MODE_DISABLED, "a sleeping walker stops its animation")
	var asleep_at := walker.global_position
	await _ticks(60)
	_assert(walker.global_position.is_equal_approx(asleep_at), "a sleeping walker stays where it is")
	camera.global_position = walker.global_position + Vector3(8.0, 1.6, 0.0)
	await _ticks(60)
	_assert(not walker.is_asleep() and walker.is_physics_processing(), "the walker wakes when the camera comes back")
	_assert(walker.get_node("Avatar").process_mode == Node.PROCESS_MODE_INHERIT, "the walker animates again")
	var woke_at := walker.global_position
	await _ticks(120)
	_assert(not walker.global_position.is_equal_approx(woke_at), "the walker walks again after waking")
	walker.set_player_indoors(true)
	_assert(not walker.is_asleep() and walker.is_physics_processing(), "a walker seen from inside a building keeps walking")
	camera.global_position = walker.global_position + Vector3(35.0, 1.6, 0.0)
	walker.set_player_indoors(false)
	walker.set_player_indoors(true)
	_assert(walker.is_asleep() and not walker.is_physics_processing(), "a walker out of view of a building sleeps while the player is inside")
	walker.set_player_indoors(false)
	_assert(not walker.is_asleep() and walker.is_physics_processing(), "a walker wakes when the player comes out")
	walker.free()
	camera.free()


## Far from the player an NPC's head look returns before it looks up any bone (A21-017).
func _assert_head_look_checks_range_first(network: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var walker: CharacterBody3D = Pedestrian.new()
	root.add_child(walker)
	walker.begin_network(LOOK, network, &"pedestrian_4", "Camilo Restrepo", rng, Vector2(-6.55, 22.0))
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.global_position = walker.global_position + Vector3(20.0, 1.6, 0.0)
	await _ticks(30)
	var head_look := walker.find_child("HeadLook", true, false)
	_assert(head_look != null, "the NPC has a head look")
	if head_look != null:
		_assert(int(head_look.get("_head")) < 0, "a far NPC does no bone lookup")
		camera.global_position = walker.global_position + Vector3(1.5, 1.6, 0.0)
		await _ticks(30)
		_assert(int(head_look.get("_head")) >= 0, "a near NPC looks its head bone up once")
	walker.free()
	camera.free()


func _ticks(count: int) -> void:
	for _tick in count:
		await physics_frame


func _nearest_gap(points: PackedVector3Array, at: Vector3) -> float:
	var gap := INF
	var flat := Vector2(at.x, at.z)
	for index in points.size():
		gap = minf(gap, flat.distance_to(Vector2(points[index].x, points[index].z)))
	return gap


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
