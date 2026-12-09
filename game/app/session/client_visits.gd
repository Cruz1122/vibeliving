extends RefCounted
## One physical client visit: they arrive at 09:00 and leave at 13:00.

const Visitor := preload("res://game/world/characters/client_visitor.gd")
const ARRIVE_HOUR := 9
const LEAVE_HOUR := 13
const SIDEWALK_Y := 0.32
## Far ends of the east-west sidewalks. Both maps keep these clear of buildings.
const STREET: Array[Vector3] = [
	Vector3(26.0, SIDEWALK_Y, 6.15),
	Vector3(-26.0, SIDEWALK_Y, 6.15),
	Vector3(26.0, SIDEWALK_Y, -6.15),
	Vector3(-26.0, SIDEWALK_Y, -6.15),
]
## The straight andén the pedestrians already walk. z = ±6 sits on the pavement;
## the lamps stand at x = ±21 and x = ±29, so the visit uses the gap between them.
const SIDEWALK_LINE := 6.0
const SIDEWALK_SPAWN_X := 27.5
const SIDEWALK_STOP_X := 22.6
const SIDEWALK_Y_PLAYTEST := 0.23

var day: int = 0
var contract_id: StringName = &""
var client_id: StringName = &""
var display_name: String = ""
var place: StringName = &""
var look: Dictionary = {}
var _visitor: CharacterBody3D
var _present_day: int = 0
var _paced := false
var _departing := false


static func place_for_stage(stage: StringName) -> StringName:
	if stage == &"enterprise":
		return &"enterprise"
	if stage == &"startup":
		return &"startup"
	return &"home"


static func place_label(place: StringName) -> String:
	if place == &"startup":
		return "la oficina de Startup"
	if place == &"enterprise":
		return "la oficina de Enterprise"
	return "tu casa"


static func look_for(profile: ClientProfileData) -> Dictionary:
	var feminine := String(profile.base_model_id).contains("feminine")
	var sex := "female" if feminine else "male"
	var hair := 2 if sex == "female" else 1
	var hair_id := String(profile.hair_id)
	if hair_id.contains("long"):
		hair = 2
	elif hair_id.contains("bob") or hair_id.contains("short"):
		hair = 1
	return {"sex": sex, "hair": hair, "top": 2 if feminine else 3, "bottom": 3, "skin": 2}


func schedule(
	visit_day: int,
	project_id: StringName,
	profile: ClientProfileData,
	visit_place: StringName,
) -> void:
	dismiss()
	day = visit_day
	contract_id = project_id
	client_id = profile.id
	display_name = profile.display_name
	place = visit_place
	look = look_for(profile)
	_present_day = 0


func is_scheduled() -> bool:
	return day > 0 and not contract_id.is_empty()


func on_day(current_day: int) -> void:
	if is_scheduled() and current_day > day:
		dismiss()
		_clear()


## Leaves early enough that a normal walk reaches the door at 09:00.
## Nothing pulls them forward: if part of the trip happened while the player
## slept, they simply appear already that far along the sidewalk.
func tick(world: Node, current_day: int, hour_float: float, _time_scale: float) -> String:
	if not is_scheduled() or current_day != day or world == null:
		return ""
	if _departing:
		return ""
	if _present_day == current_day:
		if hour_float >= float(LEAVE_HOUR) and _paced and is_instance_valid(_visitor):
			return "leave"
		return ""
	if hour_float < float(GameClock.WAKE_HOUR) or hour_float >= float(LEAVE_HOUR):
		return ""
	var route := _planned_route(world)
	if route.size() < 2:
		return ""
	var depart := float(ARRIVE_HOUR) - _walk_hours(_length(route))
	if hour_float < depart:
		return ""
	var walked := (hour_float - depart) * GameClock.REAL_SECONDS_PER_GAME_HOUR * Visitor.SPEED
	if not spawn(world, true, route, walked):
		return ""
	return "walking"


func spawn(
	world: Node,
	paced: bool = true,
	route: PackedVector3Array = PackedVector3Array(),
	along: float = 0.0,
) -> bool:
	var path := route if not route.is_empty() else _planned_route(world)
	if world == null or path.size() < 2:
		return false
	dismiss()
	var body := Visitor.new() as CharacterBody3D
	body.name = "ClientVisitor"
	world.add_child(body)
	body.call(&"walk_to", look, path, client_id, display_name, contract_id)
	var entrance := _entrance_door(_building(world))
	if entrance != null:
		body.call(&"expect_door", entrance, _passage_point(entrance))
	if along > 0.0:
		body.call(&"place_along", along)
	_visitor = body
	_present_day = day
	_paced = paced
	return true


func _planned_route(world: Node) -> PackedVector3Array:
	if not _freelancer(world):
		var building := _building(world)
		if building == null:
			return PackedVector3Array()
		return _playtest_path(building)
	var door := _entrance(world)
	if not door.is_finite():
		return PackedVector3Array()
	var route := _street_route(world, _street_start(door), door)
	var passage := _passage_point(_entrance_door(_building(world)))
	if passage.is_finite():
		route.append(passage)
	return route


func _length(route: PackedVector3Array) -> float:
	var total := 0.0
	for index in range(1, route.size()):
		var flat := route[index] - route[index - 1]
		flat.y = 0.0
		total += flat.length()
	return total


func _walk_hours(length: float) -> float:
	return length / Visitor.SPEED / GameClock.REAL_SECONDS_PER_GAME_HOUR


func dismiss() -> void:
	_departing = false
	if is_instance_valid(_visitor):
		_visitor.queue_free()
	_visitor = null
	_present_day = 0
	_paced = false


## Walks the client out of the building and along the sidewalk, then frees them.
func begin_exit(points: PackedVector3Array) -> bool:
	if _departing or not is_instance_valid(_visitor):
		return false
	_departing = true
	_paced = false
	var gone := Signal(_visitor, &"departed")
	if not gone.is_connected(_on_visitor_departed):
		gone.connect(_on_visitor_departed)
	_visitor.call(&"leave", points)
	return true


func _on_visitor_departed() -> void:
	_visitor = null
	_departing = false
	_clear()


## Waypoints from the door outward. The caller prepends wherever the client is now.
func exit_goals(world: Node, from: Vector3) -> PackedVector3Array:
	if world == null:
		return PackedVector3Array()
	if not _freelancer(world):
		var building := _building(world)
		if building == null:
			return PackedVector3Array([from + Vector3(8.0, 0.0, 0.0)])
		return _playtest_exit(from, building)
	var door := _entrance(world)
	if not door.is_finite():
		return PackedVector3Array([from + Vector3(8.0, 0.0, 0.0)])
	return _street_exit(from, door)


func _entrance(world: Node) -> Vector3:
	var building := _building(world)
	if building == null:
		return Vector3(INF, INF, INF)
	var at := building.global_position
	if _freelancer(world):
		var sidewalk_z := 5.6 if at.z >= 0.0 else -5.6
		return Vector3(at.x, SIDEWALK_Y, sidewalk_z)
	return _playtest_stand(building)


func _street_start(door: Vector3) -> Vector3:
	var far: Array[Vector3] = []
	var farthest := STREET[0]
	var farthest_gap := -1.0
	for point: Vector3 in STREET:
		var gap := Vector2(point.x, point.z).distance_to(Vector2(door.x, door.z))
		if gap > farthest_gap:
			farthest = point
			farthest_gap = gap
		if gap >= 12.0:
			far.append(point)
	if far.is_empty():
		return farthest
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(client_id) + str(day))
	return far[rng.randi_range(0, far.size() - 1)]


## The street scene is one east-west road. The playtest map uses _playtest_path.
func _street_route(_world: Node, start: Vector3, door: Vector3) -> PackedVector3Array:
	return _sidewalk_route(start, door)


func _freelancer(world: Node) -> bool:
	return world.get_node_or_null(^"Ground/SidewalkSouth") != null


## Along the sidewalk in front of the shops, then across the open road.
func _sidewalk_route(start: Vector3, door: Vector3) -> PackedVector3Array:
	var lane_z := 5.6 if start.z >= 0.0 else -5.6
	var path := PackedVector3Array()
	path.append(Vector3(start.x, SIDEWALK_Y, start.z))
	path.append(Vector3(door.x, SIDEWALK_Y, lane_z))
	path.append(Vector3(door.x, SIDEWALK_Y, door.z))
	return path


## Sidewalk between the lamps, then across the lot and through the front door.
## She leaves the andén before lining up with the doorway: the lamp sits on that
## line at x = ±21, and a turn across the curb drops her on the carriageway.
func _playtest_path(building: Node3D) -> PackedVector3Array:
	var passage := _passage_point(_entrance_door(building))
	if not passage.is_finite():
		var stand := _playtest_stand(building)
		var spawn_x := SIDEWALK_SPAWN_X if stand.x >= 0.0 else -SIDEWALK_SPAWN_X
		return PackedVector3Array([
			Vector3(spawn_x, SIDEWALK_Y_PLAYTEST, stand.z),
			stand,
		])
	var outward := building.global_basis.z
	outward.y = 0.0
	outward = outward.normalized()
	var doorway := Vector3(passage.x, SIDEWALK_Y_PLAYTEST, passage.z)
	var outside := doorway + outward * 1.7
	outside.y = SIDEWALK_Y_PLAYTEST
	# Just past the frame. The meeting table sits further in; ending on it
	# plants her feet on the tabletop.
	var inside := doorway - outward * 0.75
	inside.y = SIDEWALK_Y_PLAYTEST
	var at := building.global_position
	var sidewalk_z := SIDEWALK_LINE if at.z >= 0.0 else -SIDEWALK_LINE
	var spawn_x := SIDEWALK_SPAWN_X if at.x >= 0.0 else -SIDEWALK_SPAWN_X
	var clear_x := SIDEWALK_STOP_X if at.x >= 0.0 else -SIDEWALK_STOP_X
	var lot_z := sidewalk_z + signf(at.z) * 4.0
	return PackedVector3Array([
		Vector3(spawn_x, SIDEWALK_Y_PLAYTEST, sidewalk_z),
		Vector3(clear_x, SIDEWALK_Y_PLAYTEST, sidewalk_z),
		Vector3(clear_x, SIDEWALK_Y_PLAYTEST, lot_z),
		Vector3(doorway.x, SIDEWALK_Y_PLAYTEST, lot_z),
		outside,
		inside,
	])


func _entrance_door(source: Node) -> Node3D:
	if source == null:
		return null
	return source.find_child("EntranceDoor", true, false) as Node3D


func _passage_point(door: Node3D) -> Vector3:
	if door == null:
		return Vector3(INF, INF, INF)
	for child: Node in door.get_children():
		var area := child as Area3D
		if area == null or area.collision_mask != 1 or area.get_child_count() == 0:
			continue
		var shape := area.get_child(0) as CollisionShape3D
		if shape == null:
			continue
		return shape.global_position
	return Vector3(INF, INF, INF)


## Out through the front door, then a short walk along the sidewalk.
func _playtest_exit(from: Vector3, building: Node3D) -> PackedVector3Array:
	var passage := _passage_point(_entrance_door(building))
	var outward := building.global_basis.z
	outward.y = 0.0
	if outward.length_squared() < 0.0001:
		outward = Vector3.FORWARD
	outward = outward.normalized()
	var y := SIDEWALK_Y_PLAYTEST
	var at := building.global_position
	var sidewalk_z := SIDEWALK_LINE if at.z >= 0.0 else -SIDEWALK_LINE
	var clear_x := SIDEWALK_STOP_X if at.x >= 0.0 else -SIDEWALK_STOP_X
	var spawn_x := SIDEWALK_SPAWN_X if at.x >= 0.0 else -SIDEWALK_SPAWN_X
	var points := PackedVector3Array()
	if passage.is_finite():
		var doorway := Vector3(passage.x, y, passage.z)
		var outside := doorway + outward * 1.7
		outside.y = y
		var inside := doorway - outward * 0.75
		inside.y = y
		var lot := Vector3(clear_x, y, sidewalk_z + signf(at.z) * 4.0)
		var from_door := from - doorway
		from_door.y = 0.0
		if from_door.dot(outward) < 0.4:
			points.append(inside)
			points.append(outside)
			points.append(Vector3(doorway.x, y, lot.z))
			points.append(lot)
			points.append(Vector3(clear_x, y, sidewalk_z))
		elif absf(from.z - sidewalk_z) > 1.2:
			points.append(Vector3(from.x, y, sidewalk_z))
	elif absf(from.z - sidewalk_z) > 1.2:
		points.append(Vector3(from.x, y, sidewalk_z))
	var stroll_x := move_toward(clear_x, spawn_x, 8.0)
	if absf(from.x - stroll_x) < 1.5 and absf(from.z - sidewalk_z) < 1.2:
		stroll_x = from.x - signf(spawn_x) * 6.0
	points.append(Vector3(stroll_x, y, sidewalk_z))
	return points


func _street_exit(from: Vector3, door: Vector3) -> PackedVector3Array:
	var lane_z := 5.6 if door.z >= 0.0 else -5.6
	var away := 1.0 if door.x >= 0.0 else -1.0
	var stroll_x := door.x + away * 10.0
	if absf(from.x - stroll_x) < 1.5:
		stroll_x = from.x - away * 8.0
	return PackedVector3Array([
		Vector3(door.x, SIDEWALK_Y, lane_z),
		Vector3(stroll_x, SIDEWALK_Y, lane_z),
	])


## The andén in front of the building, clear of the lamp post that stands at x = ±21.
func _playtest_stand(building: Node3D) -> Vector3:
	var at := building.global_position
	var z := SIDEWALK_LINE if at.z >= 0.0 else -SIDEWALK_LINE
	var x := SIDEWALK_STOP_X if at.x >= 0.0 else -SIDEWALK_STOP_X
	return Vector3(x, SIDEWALK_Y_PLAYTEST, z)


func _building(world: Node) -> Node3D:
	var node_name := "House"
	if place == &"startup":
		node_name = "StartupOffice"
	elif place == &"enterprise":
		node_name = "EnterpriseOffice"
	return world.get_node_or_null(NodePath(node_name)) as Node3D


func _clear() -> void:
	day = 0
	contract_id = &""
	client_id = &""
	display_name = ""
	place = &""
	look = {}
