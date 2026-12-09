extends RefCounted

const CHAIRS := [&"silla", &"silla_gaming"]
const COMPUTERS := [&"computer_basic_laptop", &"computer_desktop", &"computer_workstation", &"computer_high_end_tower"]


static func scan(world: Node3D, furniture: Dictionary, inventory: RefCounted) -> Dictionary:
	var desks: Dictionary = {}
	var chairs: Dictionary = {}
	var computers: Dictionary = {}
	var tables: Dictionary = {}
	for unit: int in furniture:
		var product: StringName = inventory.item_product(unit)
		var model: Node3D = furniture[unit]
		var room: StringName = world.office_room_at(model.global_position + Vector3.UP * 0.18)
		if room == &"":
			continue
		if product == &"escritorio":
			desks[unit] = {"model": model, "room": room}
		elif product in CHAIRS:
			chairs[unit] = model
		elif product in COMPUTERS:
			computers[unit] = model
		elif product == &"mesa_reuniones":
			tables[unit] = model

	var used_chairs := {}
	var used_computers := {}
	for unit: int in desks:
		var desk: Node3D = desks[unit].model
		var bounds: AABB = world._bounds(desk)
		var computer := _device_on_desk(desk, bounds, computers, used_computers)
		var chair := _nearby_desk_chair(desk, bounds, chairs, used_chairs, 0.75)
		desks[unit]["missing"] = []
		if computer == 0:
			desks[unit].missing.append("un computador sobre el escritorio")
		if chair == 0:
			desks[unit].missing.append("una silla normal o gamer junto al escritorio")
		if computer != 0 and chair != 0:
			desks[unit]["chair"] = chair
			desks[unit]["computer"] = computer
			used_computers[computer] = true
			used_chairs[chair] = true

	var meeting_chairs := 0
	var enterprise_tables := 0
	var daily_chairs: Dictionary = {}
	for table_unit: int in tables:
		var table: Node3D = tables[table_unit]
		var room: StringName = world.office_room_at(table.global_position + Vector3.UP * 0.18)
		var office := String(room).get_slice("_", 0)
		var seats: Array[int] = []
		var bounds: AABB = world._bounds(table)
		for unit: int in chairs:
			var chair: Node3D = chairs[unit]
			var chair_room: StringName = world.office_room_at(chair.global_position + Vector3.UP * 0.18)
			if not used_chairs.has(unit) and String(chair_room).begins_with(office + "_") \
					and _chair_distance(table, bounds, chair) <= 1.1:
				seats.append(unit)
		daily_chairs[table_unit] = seats
		if office == "enterprise":
			enterprise_tables += 1
			meeting_chairs = maxi(meeting_chairs, seats.size())
	return {"desks": desks, "daily_chairs": daily_chairs, "meeting_tables": enterprise_tables,
		"meeting_chairs": meeting_chairs}


static func _device_on_desk(desk: Node3D, bounds: AABB, computers: Dictionary, used: Dictionary) -> int:
	for unit: int in computers:
		if used.has(unit):
			continue
		var computer: Node3D = computers[unit]
		var point := desk.to_local(computer.global_position)
		if absf(point.y - bounds.end.y) <= 0.12 and point.x >= bounds.position.x and point.x <= bounds.end.x \
				and point.z >= bounds.position.z and point.z <= bounds.end.z:
			return unit
	return 0


static func _nearby_chair(table: Node3D, bounds: AABB, chairs: Dictionary, used: Dictionary, reach: float) -> int:
	var closest := 0
	var distance := reach
	for unit: int in chairs:
		if used.has(unit):
			continue
		var gap := _chair_distance(table, bounds, chairs[unit])
		if gap <= distance:
			distance = gap
			closest = unit
	return closest


static func _chair_distance(table: Node3D, bounds: AABB, chair: Node3D) -> float:
	var point := table.to_local(chair.global_position)
	if absf(point.y - bounds.position.y) > 0.16:
		return INF
	var edge := Vector2(clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.z, bounds.position.z, bounds.end.z))
	return edge.distance_to(Vector2(point.x, point.z))


## Desk chairs sit at the front or the back only: a chair beside the desk is not
## this desk's chair. A tucked-in chair inside the footprint still counts.
static func _nearby_desk_chair(desk: Node3D, bounds: AABB, chairs: Dictionary, used: Dictionary, reach: float) -> int:
	var closest := 0
	var distance := reach
	for unit: int in chairs:
		if used.has(unit):
			continue
		var gap := _desk_chair_distance(desk, bounds, chairs[unit])
		if gap <= distance:
			distance = gap
			closest = unit
	return closest


static func _desk_chair_distance(desk: Node3D, bounds: AABB, chair: Node3D) -> float:
	var point := desk.to_local(chair.global_position)
	if absf(point.y - bounds.position.y) > 0.16:
		return INF
	if absf(point.x - bounds.get_center().x) > bounds.size.x * 0.5 + 0.12:
		return INF
	var edge := Vector2(clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.z, bounds.position.z, bounds.end.z))
	return edge.distance_to(Vector2(point.x, point.z))


const MEETING_CHAIR_REACH := 3.0


## Two chairs count when they are simply near the desk or the meeting table.
## The strict front-or-back test kept rejecting chairs the player had placed.
static func has_two_nearby_chairs(furniture: Node3D, world: Node3D, chairs: Dictionary) -> bool:
	if not is_instance_valid(furniture):
		return false
	var found := 0
	for unit: int in chairs:
		if _meeting_chair_gap(furniture, world, chairs[unit]) <= MEETING_CHAIR_REACH:
			found += 1
			if found >= 2:
				return true
	return false


static func is_meeting_chair_near(furniture: Node3D, world: Node3D, chair: Node3D) -> bool:
	return _meeting_chair_gap(furniture, world, chair) <= MEETING_CHAIR_REACH


## Closest real chair within [constant MEETING_CHAIR_REACH]. Never the table.
static func nearest_meeting_chair(furniture: Node3D, world: Node3D, chairs: Dictionary) -> int:
	var best := 0
	var gap := MEETING_CHAIR_REACH
	for unit: int in chairs:
		var distance := _meeting_chair_gap(furniture, world, chairs[unit])
		if distance <= gap:
			gap = distance
			best = unit
	return best


static func _meeting_chair_gap(furniture: Node3D, world: Node3D, chair: Node3D) -> float:
	# Horizontal distance to the footprint. The chair node's origin is often
	# above the seat, so a height test kept rejecting chairs the player had
	# already put against the table.
	var bounds: AABB = world._bounds(furniture)
	var point := furniture.to_local(chair.global_position)
	var flat := Vector2(point.x, point.z)
	var closest := Vector2(
		clampf(flat.x, bounds.position.x, bounds.end.x),
		clampf(flat.y, bounds.position.z, bounds.end.z))
	return flat.distance_to(closest)


## A chair across the furniture from [param work_chair], on the front or the back,
## within 0.75 m. 0 when the pair is not there. [param work_chair] 0 means any
## opposite pair is not required and the nearest front-or-back chair is enough
## only when a second one exists on the other side of the center.
static func nearest_front_chair(furniture: Node3D, world: Node3D, chairs: Dictionary) -> int:
	if not is_instance_valid(furniture):
		return 0
	var bounds: AABB = world._bounds(furniture)
	var best := 0
	var distance := 0.75
	for unit: int in chairs:
		var gap := _desk_chair_distance(furniture, bounds, chairs[unit])
		if gap <= distance:
			distance = gap
			best = unit
	return best


static func client_chair(furniture: Node3D, world: Node3D, chairs: Dictionary, work_chair: int) -> int:
	if not is_instance_valid(furniture) or work_chair == 0 or not chairs.has(work_chair):
		return 0
	var bounds: AABB = world._bounds(furniture)
	var work_z := furniture.to_local(chairs[work_chair].global_position).z
	var center_z := bounds.get_center().z
	var best := 0
	var distance := 0.75
	for unit: int in chairs:
		if unit == work_chair:
			continue
		var gap := _desk_chair_distance(furniture, bounds, chairs[unit])
		if gap > distance:
			continue
		var client_z := furniture.to_local(chairs[unit].global_position).z
		if is_equal_approx(work_z, center_z) or is_equal_approx(client_z, center_z):
			continue
		if signf(work_z - center_z) == signf(client_z - center_z):
			continue
		if not _chairs_face(chairs[work_chair], chairs[unit]):
			continue
		distance = gap
		best = unit
	return best


static func _chairs_face(a: Node3D, b: Node3D) -> bool:
	var forward_a := -a.global_basis.z
	var forward_b := -b.global_basis.z
	forward_a.y = 0.0
	forward_b.y = 0.0
	if forward_a.length_squared() < 0.0001 or forward_b.length_squared() < 0.0001:
		return false
	return forward_a.normalized().dot(forward_b.normalized()) <= -0.5


## Turns a laptop so its local +Z front looks at the chair.
static func face_chair(computer: Node3D, chair: Node3D) -> void:
	if not is_instance_valid(computer) or not is_instance_valid(chair):
		return
	var direction := chair.global_position - computer.global_position
	direction.y = 0.0
	if direction.is_zero_approx():
		return
	computer.global_rotation.y = atan2(direction.x, direction.z)
