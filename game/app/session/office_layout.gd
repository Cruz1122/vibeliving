extends RefCounted

const MeetingFurniture := preload("res://game/app/session/meeting_furniture.gd")
const CHAIRS := [&"silla", &"silla_gaming"]
const COMPUTERS := [&"computer_basic_laptop", &"computer_desktop", &"computer_workstation", &"computer_high_end_tower"]


static func scan(world: Node3D, furniture: Dictionary, inventory: RefCounted) -> Dictionary:
	var desks: Dictionary = {}
	var chairs: Dictionary = {}
	var computers: Dictionary = {}
	var tables: Dictionary = {}
	for unit: int in furniture:
		var product: StringName = inventory.item_product(unit)
		var model := MeetingFurniture.node_of(furniture, unit)
		if model == null:
			continue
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

	# Desk chairs of complete stations never double as meeting seats.
	var reserved := {}
	for unit: int in used_chairs:
		reserved[chairs[unit]] = true
	var meeting_chairs := 0
	var enterprise_tables := 0
	var daily_chairs: Dictionary = {}
	for table_unit: int in tables:
		var table: Node3D = tables[table_unit]
		var office := String(world.office_room_at(table.global_position + Vector3.UP * 0.18)).get_slice("_", 0)
		var seats: Array[int] = []
		for unit: int in chairs:
			if MeetingFurniture.chair_serves_table(world, table, chairs[unit], reserved):
				seats.append(unit)
		daily_chairs[table_unit] = seats
		if office == "enterprise":
			enterprise_tables += 1
			meeting_chairs = maxi(meeting_chairs, seats.size())
	return {"desks": desks, "daily_chairs": daily_chairs, "meeting_tables": enterprise_tables,
		"meeting_chairs": meeting_chairs, "reserved_chairs": reserved}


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


## Whether [param chair] serves [param furniture] as a meeting table. Delegates to
## the shared rule in [MeetingFurniture].
static func is_meeting_chair_near(furniture: Node3D, world: Node3D, chair: Node3D) -> bool:
	return MeetingFurniture.chair_serves_table(world, furniture, chair)


static func has_two_nearby_chairs(furniture: Node3D, world: Node3D, chairs: Dictionary) -> bool:
	var found := 0
	for unit: int in chairs:
		if is_meeting_chair_near(furniture, world, chairs[unit]):
			found += 1
	return found >= 2


## Turns a laptop so its local +Z front looks at the chair.
static func face_chair(computer: Node3D, chair: Node3D) -> void:
	if not is_instance_valid(computer) or not is_instance_valid(chair):
		return
	var direction := chair.global_position - computer.global_position
	direction.y = 0.0
	if direction.is_zero_approx():
		return
	computer.global_rotation.y = atan2(direction.x, direction.z)
