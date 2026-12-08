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
		elif product == &"mesa_reuniones" and String(room).begins_with("enterprise_"):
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
	for table: Node3D in tables.values():
		var bounds: AABB = world._bounds(table)
		for unit: int in chairs:
			if not used_chairs.has(unit) and _chair_distance(table, bounds, chairs[unit]) <= 0.75:
				used_chairs[unit] = true
				meeting_chairs += 1
	return {"desks": desks, "meeting_tables": tables.size(), "meeting_chairs": meeting_chairs}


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


## Turns a laptop so its local +Z front looks at the chair.
static func face_chair(computer: Node3D, chair: Node3D) -> void:
	if not is_instance_valid(computer) or not is_instance_valid(chair):
		return
	var direction := chair.global_position - computer.global_position
	direction.y = 0.0
	if direction.is_zero_approx():
		return
	computer.global_rotation.y = atan2(direction.x, direction.z)
