extends RefCounted
## A face-to-face meeting needs one table and a chair for every person there,
## including the player.

const TABLE := &"mesa_reuniones"
const CHAIRS: Array[StringName] = [&"silla", &"silla_gaming"]
const CHAIR_REACH := 1.1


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
	for unit: Variant in furniture:
		var model := furniture[unit] as Node3D
		if model == null or not _in_place(world, model, place):
			continue
		var product := StringName(inventory.call(&"item_product", int(unit)))
		if product != TABLE:
			continue
		tables += 1
		best_chairs = maxi(best_chairs, _chairs_around(world, model, furniture, inventory))
	var ready := tables > 0 and best_chairs >= seats
	return {
		"ready": ready,
		"tables": tables,
		"chairs": best_chairs,
		"line": "" if ready else _complaint(feminine),
	}


static func _complaint(feminine: bool) -> String:
	var standing := "parada" if feminine else "parado"
	return "¿Qué, me vas a dejar aquí %s o qué?" % standing


static func _in_place(world: Node, model: Node3D, place: StringName) -> bool:
	if place != &"home" and world.has_method(&"office_room_at"):
		var room := String(world.call(&"office_room_at", model.global_position + Vector3.UP * 0.18))
		var prefix := "startup_" if place == &"startup" else "enterprise_"
		return room.begins_with(prefix)
	var building := _building(world, place)
	if building == null:
		return false
	var local := building.to_local(model.global_position)
	return absf(local.x) < 8.0 and absf(local.z) < 8.0 and local.y > -0.5 and local.y < 4.5


static func _chairs_around(world: Node, table: Node3D, furniture: Dictionary, inventory: Object) -> int:
	var bounds := AABB()
	var use_bounds := world.has_method(&"_bounds")
	if use_bounds:
		bounds = world.call(&"_bounds", table)
	var count := 0
	for unit: Variant in furniture:
		var chair := furniture[unit] as Node3D
		if chair == null or not CHAIRS.has(StringName(inventory.call(&"item_product", int(unit)))):
			continue
		if use_bounds and _edge_gap(table, bounds, chair) <= CHAIR_REACH:
			count += 1
		elif not use_bounds and _flat_distance(table.global_position, chair.global_position) <= 2.2:
			count += 1
	return count


static func _edge_gap(table: Node3D, bounds: AABB, chair: Node3D) -> float:
	var point := table.to_local(chair.global_position)
	if absf(point.y - bounds.position.y) > 0.35:
		return INF
	var edge := Vector2(
		clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.z, bounds.position.z, bounds.end.z)
	)
	return edge.distance_to(Vector2(point.x, point.z))


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


static func _building(world: Node, place: StringName) -> Node3D:
	var node_name := "House"
	if place == &"startup":
		node_name = "StartupOffice"
	elif place == &"enterprise":
		node_name = "EnterpriseOffice"
	return world.get_node_or_null(NodePath(node_name)) as Node3D
