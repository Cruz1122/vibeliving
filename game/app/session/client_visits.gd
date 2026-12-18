extends RefCounted
## Manages one physical client visit, including the timed debug visits.

const Visitor := preload("res://game/world/characters/client_visitor.gd")

## An appointment ended without its meeting. Emitted once the appointment is already lost
## and before its contract is marked lost.
signal visit_missed(contract_id: StringName, client_name: String)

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
## The outer half of the pavement clears the curb and its ramps.
## The lamps stand at x = ±21 and x = ±29, so the visit uses the gap between them.
const SIDEWALK_LINE := 6.6
const SIDEWALK_SPAWN_X := 27.5
const SIDEWALK_STOP_X := 22.6
const SIDEWALK_Y_PLAYTEST := 0.23

var day: int = 0
var contract_id: StringName = &""
var client_id: StringName = &""
var display_name: String = ""
var place: StringName = &""
var look: Dictionary = {}
var scope_request_id: StringName
var visitor: Visitor
var _present_day: int = 0
var _paced := false
var _departing := false
## The visitor was already present while the visit window was open.
var _open_seen := false
var street_start_hour: int = 9
var street_end_hour: int = 17
var _street_mode := false
## Game hour before which a failed street route is not planned again.
var _street_retry_hour := -1.0
var _route_world_id := 0
var _route_building: Node3D
var _route_door: Node3D
var _route_door_id := 0
var _route_cache_building: Node3D
var _route_cache_door: Node3D
var _route_building_transform := Transform3D.IDENTITY
var _route_door_transform := Transform3D.IDENTITY
var _cached_route := PackedVector3Array()
var _depart_hour := INF
var _route_cache_valid := false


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
	scope_request: StringName = &"",
) -> void:
	dismiss()
	day = visit_day
	contract_id = project_id
	client_id = profile.id
	display_name = profile.display_name
	place = visit_place
	scope_request_id = scope_request
	look = look_for(profile)
	_present_day = 0
	_street_mode = false
	_street_retry_hour = -1.0
	street_start_hour = 9
	street_end_hour = 17


func schedule_street(
	visit_day: int,
	profile: ClientProfileData,
	visit_place: StringName,
	start_hour: int = 9,
	end_hour: int = 17,
) -> void:
	dismiss()
	day = visit_day
	contract_id = &""
	client_id = profile.id
	display_name = profile.display_name
	place = visit_place
	scope_request_id = &""
	look = look_for(profile)
	_present_day = 0
	_street_mode = true
	_street_retry_hour = -1.0
	street_start_hour = start_hour
	street_end_hour = end_hour


func is_scheduled() -> bool:
	return day > 0 and not contract_id.is_empty()


func is_street_scheduled() -> bool:
	return _street_mode and day > 0 and not client_id.is_empty()


## A visitor still present when the day changes walks out through the door and
## the schedule clears once they are gone. A second day change frees a visitor
## who never got out.
func on_day(current_day: int, world: Node = null) -> void:
	if (not is_scheduled() and not is_street_scheduled()) or current_day <= day:
		return
	if not _departing and world != null and is_instance_valid(visitor):
		var goals := street_exit_goals(world, visitor.exit_anchor()) if _street_mode \
			else exit_goals(world, visitor.exit_anchor())
		if begin_exit(goals):
			return
	clear()


## Tells the player that the client of [param project] came for nothing. The
## session calls it for each appointment that [method Appointments.lose_expired] returned.
func report_missed(project: StringName, client_name: String) -> void:
	visit_missed.emit(project, client_name)


## Leaves early enough that a normal walk reaches the door at 09:00.
## Every visitor starts on the sidewalk, even when the player wakes up late.
func tick(world: Node, current_day: int, hour_float: float) -> String:
	if not is_scheduled() or current_day != day or world == null:
		return ""
	if _departing:
		return ""
	if _present_day == current_day:
		if hour_float < float(LEAVE_HOUR):
			_open_seen = true
		elif is_instance_valid(visitor) and (_paced or _open_seen):
			return "leave"
		return ""
	if hour_float < float(GameClock.WAKE_HOUR) or hour_float >= float(LEAVE_HOUR):
		return ""
	var route := _scheduled_route(world)
	if route.size() < 2 or hour_float < _depart_hour:
		return ""
	var walked := (hour_float - _depart_hour) * GameClock.REAL_SECONDS_PER_GAME_HOUR * Visitor.SPEED
	if not spawn(world, true, route, walked):
		return ""
	return "walking"


func spawn(
	world: Node,
	paced: bool = true,
	route: PackedVector3Array = PackedVector3Array(),
	along: float = 0.0,
) -> bool:
	if world == null:
		return false
	var path := route if not route.is_empty() else _planned_route(world)
	if path.size() < 2:
		return false
	var entrance := _cached_entrance_door(_building(world))
	var doorway := _passage_point(entrance)
	_remove_visitor()
	var body := Visitor.new()
	body.name = "ClientVisitor"
	world.add_child(body)
	body.walk_to(look, path, client_id, contract_id)
	if along > 0.0:
		body.place_along(along)
	if is_instance_valid(entrance):
		body.expect_door(entrance, doorway)
	visitor = body
	_present_day = day
	_paced = paced
	_open_seen = false
	return true


## Spawns the street client of the day inside [street_start_hour, street_end_hour)
## and requests departure once the window closes.
func tick_street(world: Node, current_day: int, hour_float: float) -> String:
	if not is_street_scheduled() or current_day != day or world == null:
		return ""
	if _departing:
		return ""
	var in_window := hour_float >= float(street_start_hour) and hour_float < float(street_end_hour)
	if _present_day == current_day:
		if in_window:
			_open_seen = true
		elif is_instance_valid(visitor):
			return "leave"
		return ""
	if not in_window or hour_float < _street_retry_hour:
		return ""
	var route := _street_stand_route(world)
	if route.size() < 2 or not spawn_street(world, route):
		# `tick` runs every frame: retry on the next game hour, not on the next frame.
		_street_retry_hour = floorf(hour_float) + 1.0
		return ""
	return "walking"


func spawn_street(
	world: Node,
	route: PackedVector3Array = PackedVector3Array(),
) -> bool:
	if world == null:
		return false
	var path := route if not route.is_empty() else _street_stand_route(world)
	if path.size() < 2:
		return false
	_remove_visitor()
	var body := Visitor.new()
	body.name = "StreetClientVisitor"
	world.add_child(body)
	body.walk_to(look, path, client_id, &"")
	var talk := WorldInteractable.find_for_collider(body)
	if talk != null:
		talk.interactable_id = &"street_client"
		talk.interaction_kind = &"offer"
		talk.prompt_text = "Hablar con %s (oferta)" % display_name
	visitor = body
	_present_day = day
	_paced = false
	_open_seen = false
	return true


func _street_stand_route(world: Node) -> PackedVector3Array:
	var building := _building(world)
	if building == null:
		return PackedVector3Array()
	var building_transform := building.global_transform
	var world_id := world.get_instance_id()
	if not _route_cache_valid or world_id != _route_world_id \
			or _route_cache_building != building \
			or building_transform != _route_building_transform:
		_cached_route = _planned_street_stand_route(world, building)
		_route_world_id = world_id
		_route_cache_building = building
		_route_cache_door = null
		_route_building_transform = building_transform
		_route_door_transform = Transform3D.IDENTITY
		_route_cache_valid = _cached_route.size() >= 2
	return _cached_route


func _planned_street_stand_route(world: Node, building: Node3D) -> PackedVector3Array:
	if not _freelancer(world):
		var stand := _playtest_stand(building)
		var spawn_x := SIDEWALK_SPAWN_X if stand.x >= 0.0 else -SIDEWALK_SPAWN_X
		return PackedVector3Array([
			Vector3(spawn_x, SIDEWALK_Y_PLAYTEST, stand.z),
			stand,
		])
	var at := building.global_position
	var lane_z := 5.6 if at.z >= 0.0 else -5.6
	var stand := Vector3(at.x, SIDEWALK_Y, lane_z)
	return _sidewalk_route(_street_start(stand), stand)


func _planned_route(world: Node) -> PackedVector3Array:
	if not _freelancer(world):
		var building := _building(world)
		if building == null:
			return PackedVector3Array()
		return _playtest_path(building, _cached_entrance_door(building))
	var door := _entrance(world)
	if not door.is_finite():
		return PackedVector3Array()
	var route := _street_route(world, _street_start(door), door)
	route.append(door - _building(world).global_basis.z * 0.8)
	return route


func _scheduled_route(world: Node) -> PackedVector3Array:
	var building := _building(world)
	if building == null:
		return PackedVector3Array()
	var entrance := _cached_entrance_door(building)
	var building_transform := building.global_transform
	var door_transform := entrance.global_transform if is_instance_valid(entrance) else Transform3D.IDENTITY
	var world_id := world.get_instance_id()
	if not _route_cache_valid or world_id != _route_world_id \
			or _route_cache_building != building or _route_cache_door != entrance \
			or building_transform != _route_building_transform \
			or door_transform != _route_door_transform:
		_cached_route = _planned_route(world)
		_depart_hour = float(ARRIVE_HOUR) - _walk_hours(_length(_cached_route)) \
			if _cached_route.size() >= 2 else INF
		_route_world_id = world_id
		_route_cache_building = building
		_route_cache_door = entrance
		_route_building_transform = building_transform
		_route_door_transform = door_transform
		# The door's passage area is built after the door (#403). Until it exists the
		# route is a fallback, so it is not kept: the next tick plans it again.
		_route_cache_valid = entrance == null or _passage_point(entrance).is_finite()
	return _cached_route


func _cached_entrance_door(building: Node3D) -> Node3D:
	if building == null:
		return null
	if not is_instance_valid(_route_building) or _route_building != building:
		_route_building = building
		_route_door = _entrance_door(building)
		_route_door_id = _route_door.get_instance_id() if is_instance_valid(_route_door) else 0
	elif not is_instance_valid(_route_door) or not building.is_ancestor_of(_route_door):
		# No door yet (or it went away): scan again until one appears.
		_route_door = _entrance_door(building)
		_route_door_id = _route_door.get_instance_id() if is_instance_valid(_route_door) else 0
	return _route_door if is_instance_valid(_route_door) else null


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
	_remove_visitor()
	_reset_route_cache()


func _remove_visitor() -> void:
	_departing = false
	if is_instance_valid(visitor):
		if visitor.get_parent() != null:
			visitor.get_parent().remove_child(visitor)
		visitor.queue_free()
	visitor = null
	_present_day = 0
	_paced = false
	_open_seen = false


func _reset_route_cache() -> void:
	_route_world_id = 0
	_route_building = null
	_route_door = null
	_route_door_id = 0
	_route_cache_building = null
	_route_cache_door = null
	_route_building_transform = Transform3D.IDENTITY
	_route_door_transform = Transform3D.IDENTITY
	_cached_route = PackedVector3Array()
	_depart_hour = INF
	_route_cache_valid = false


## Walks the client out of the building and along the sidewalk, then frees them.
func begin_exit(points: PackedVector3Array) -> bool:
	if _departing or not is_instance_valid(visitor):
		return false
	_departing = true
	_paced = false
	if _street_mode:
		var talk := WorldInteractable.find_for_collider(visitor)
		if talk != null:
			talk.interaction_enabled = false
	visitor.departed.connect(_on_visitor_departed, CONNECT_ONE_SHOT)
	visitor.leave(points)
	return true


func _on_visitor_departed() -> void:
	visitor = null
	_departing = false
	_clear()


func clear() -> void:
	dismiss()
	_clear()


## Waypoints from the door outward. The caller prepends wherever the client is now.
func exit_goals(world: Node, from: Vector3) -> PackedVector3Array:
	if world == null:
		return PackedVector3Array()
	if not _freelancer(world):
		var building := _building(world)
		if building == null:
			return PackedVector3Array([from + Vector3(8.0, 0.0, 0.0)])
		return _playtest_exit(from, building, _cached_entrance_door(building))
	var door := _entrance(world)
	if not door.is_finite():
		return PackedVector3Array([from + Vector3(8.0, 0.0, 0.0)])
	return _street_exit(from, door)


## Sidewalk exit route for a street client of the day.
func street_exit_goals(world: Node, from: Vector3) -> PackedVector3Array:
	if world == null:
		return PackedVector3Array()
	if not _freelancer(world):
		var building := _building(world)
		var y := SIDEWALK_Y_PLAYTEST
		var sidewalk_z := from.z if building == null \
			else (SIDEWALK_LINE if building.global_position.z >= 0.0 else -SIDEWALK_LINE)
		var away := 1.0 if from.x >= 0.0 else -1.0
		var target_x := away * SIDEWALK_SPAWN_X
		if absf(from.x - target_x) < 2.0:
			target_x = from.x - away * 8.0
		return PackedVector3Array([Vector3(target_x, y, sidewalk_z)])
	var lane_z := 5.6 if from.z >= 0.0 else -5.6
	var away := 1.0 if from.x >= 0.0 else -1.0
	var stroll_x := from.x + away * 10.0
	return PackedVector3Array([
		Vector3(from.x, SIDEWALK_Y, lane_z),
		Vector3(stroll_x, SIDEWALK_Y, lane_z),
	])


func _entrance(world: Node) -> Vector3:
	var building := _building(world)
	if building == null:
		return Vector3(INF, INF, INF)
	var at := building.global_position
	if _freelancer(world):
		if place == &"home":
			return building.to_global(Vector3(2.2, 0.0, 0.0))
		return Vector3(at.x, SIDEWALK_Y, 5.6 if at.z >= 0.0 else -5.6)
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
func _playtest_path(building: Node3D, entrance: Node3D) -> PackedVector3Array:
	var passage := _passage_point(entrance)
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
	for area: Area3D in door.find_children("*", "Area3D", true, false):
		if not area.is_in_group(&"door_passage"):
			continue
		for child: Node in area.get_children():
			var shape := child as CollisionShape3D
			if shape != null:
				return shape.global_position
	return Vector3(INF, INF, INF)


## Out through the front door, then a short walk along the sidewalk.
func _playtest_exit(from: Vector3, building: Node3D, entrance: Node3D) -> PackedVector3Array:
	var passage := _passage_point(entrance)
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
	_reset_route_cache()
	day = 0
	contract_id = &""
	client_id = &""
	display_name = ""
	place = &""
	scope_request_id = &""
	look = {}
	_street_mode = false
	_street_retry_hour = -1.0
	street_start_hour = 9
	street_end_hour = 17
