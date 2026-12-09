extends RefCounted

const TABLES: Array[StringName] = [&"mesa_reuniones", &"escritorio"]
const CHAIRS: Array[StringName] = [&"silla", &"silla_gaming"]
const CHAIR_REACH := 3.0


static func assess(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	seats: int,
	feminine: bool,
) -> Dictionary:
	var tables := 0
	var best_chairs := 0
	for unit: int in furniture:
		var table := furniture[unit] as Node3D
		if not is_instance_valid(table) or inventory.item_product(unit) not in TABLES:
			continue
		if not _in_place(world, table, place):
			continue
		tables += 1
		best_chairs = maxi(best_chairs, _nearby_chairs(world, table, furniture, inventory).size())
	var ready := best_chairs >= seats
	var standing := "parada" if feminine else "parado"
	return {
		"ready": ready,
		"tables": tables,
		"chairs": best_chairs,
		"line": "" if ready else "¿Qué, me vas a dejar aquí %s o qué?" % standing,
	}


static func seat_routes(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	from: Vector3,
	player_chair: Node3D,
) -> Array[Dictionary]:
	var routes: Array[Dictionary] = []
	for unit: int in furniture:
		var table := furniture[unit] as Node3D
		var product: StringName = inventory.item_product(unit)
		if not is_instance_valid(table) or product not in TABLES:
			continue
		if not _in_place(world, table, place):
			continue
		var chairs := _nearby_chairs(world, table, furniture, inventory)
		var bounds: AABB = world.call(&"_bounds", table) if world.has_method(&"_bounds") else AABB()
		var table_rank := 0 if chairs.has(player_chair) else (1 if product == &"mesa_reuniones" else 2)
		for chair: Node3D in chairs:
			if not _in_place(world, chair, place):
				continue
			var seat := _seat_pose(chair)
			var back := seat.basis.z.slide(Vector3.UP).normalized()
			var side := back.cross(Vector3.UP) * 0.60
			for offset: Vector3 in [side, -side, back * 0.65]:
				var approach := seat.origin + offset
				routes.append({
					"approach": approach, "seat": seat, "chair": chair, "rank": table_rank,
					"distance": _chair_gap(table, bounds, seat.origin) * 3.0 + from.distance_to(approach),
				})
	routes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["rank"] < b["rank"] if a["rank"] != b["rank"] else a["distance"] < b["distance"]
	)
	return routes


static func _nearby_chairs(world: Node, table: Node3D, furniture: Dictionary, inventory: Object) -> Array[Node3D]:
	var chairs: Array[Node3D] = []
	var has_bounds := world.has_method(&"_bounds")
	var bounds: AABB = world.call(&"_bounds", table) if has_bounds else AABB()
	for unit: int in furniture:
		var chair := furniture[unit] as Node3D
		if not is_instance_valid(chair) or inventory.item_product(unit) not in CHAIRS:
			continue
		var seat := _seat_pose(chair)
		if not seat.is_finite() or absf(seat.origin.y - table.global_position.y) > 0.40:
			continue
		if _chair_gap(table, bounds, seat.origin) <= CHAIR_REACH:
			chairs.append(chair)
	return chairs


static func _chair_gap(table: Node3D, bounds: AABB, origin: Vector3) -> float:
	var point := table.to_local(origin)
	var edge := Vector2(
		clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.z, bounds.position.z, bounds.end.z)
	)
	return edge.distance_to(Vector2(point.x, point.z))


static func _seat_pose(chair: Node3D) -> Transform3D:
	for target: WorldInteractable in chair.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id == &"sit" and target.has_meta(&"seat_pose"):
			return target.get_meta(&"seat_pose")
	return Transform3D(Basis.IDENTITY, Vector3(INF, INF, INF))


static func _in_place(world: Node, model: Node3D, place: StringName) -> bool:
	if place != &"home" and world.has_method(&"office_room_at"):
		var room := String(world.call(&"office_room_at", model.global_position + Vector3.UP * 0.18))
		return room.begins_with(String(place) + "_")
	var node_name := "House"
	if place == &"startup":
		node_name = "StartupOffice"
	elif place == &"enterprise":
		node_name = "EnterpriseOffice"
	var building := world.get_node_or_null(NodePath(node_name)) as Node3D
	if building == null:
		return false
	var local := building.to_local(model.global_position)
	return absf(local.x) < 8.0 and absf(local.z) < 8.0 and local.y > -0.5 and local.y < 4.5
