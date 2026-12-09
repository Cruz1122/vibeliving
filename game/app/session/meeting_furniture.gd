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


## Ways to reach a meeting chair, nearest first. Each route is a dictionary with
## "approach" (Vector3), "seat" (Transform3D) and "points" (PackedVector3Array).
## A later route goes around the table or uses the other chair.
static func seat_routes(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	from: Vector3,
) -> Array[Dictionary]:
	var routes: Array[Dictionary] = []
	for unit: Variant in furniture:
		var table := furniture[unit] as Node3D
		if table == null or not _in_place(world, table, place):
			continue
		if StringName(inventory.call(&"item_product", int(unit))) != TABLE:
			continue
		var bounds := AABB()
		var use_bounds := world.has_method(&"_bounds")
		if use_bounds:
			var measured: Variant = world.call(&"_bounds", table)
			if measured is AABB:
				bounds = measured
		for chair_unit: Variant in furniture:
			var chair := furniture[chair_unit] as Node3D
			if chair == null or not CHAIRS.has(StringName(inventory.call(&"item_product", int(chair_unit)))):
				continue
			var near := false
			if use_bounds:
				near = _edge_gap(table, bounds, chair) <= CHAIR_REACH
			else:
				near = _flat_distance(table.global_position, chair.global_position) <= 2.2
			if not near:
				continue
			var seat := _seat_pose(chair)
			if not seat.is_finite():
				continue
			var away := chair.global_position - table.global_position
			away.y = 0.0
			if away.length_squared() < 0.0001:
				away = -table.global_basis.z
			away = away.normalized()
			var side := away.cross(Vector3.UP)
			if side.length_squared() < 0.0001:
				side = Vector3.RIGHT
			side = side.normalized()
			var approaches: Array[Vector3] = [
				seat.origin + away * 0.75,
				seat.origin + side * 0.9,
				seat.origin - side * 0.9,
			]
			for approach: Vector3 in approaches:
				approach.y = seat.origin.y
				var points := PackedVector3Array()
				if use_bounds and _segment_hits_table(table, bounds, from, approach):
					points.append(_table_detour(table, bounds, from, approach))
				points.append(approach)
				routes.append({"approach": approach, "seat": seat, "points": points})
		if not routes.is_empty():
			break
	return routes


## Goals with a corner inserted wherever the straight step would cross the meeting table.
static func around_tables(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	from: Vector3,
	goals: PackedVector3Array,
) -> PackedVector3Array:
	var table: Node3D = null
	var bounds := AABB()
	var use_bounds := world.has_method(&"_bounds")
	for unit: Variant in furniture:
		var candidate := furniture[unit] as Node3D
		if candidate == null or not _in_place(world, candidate, place):
			continue
		if StringName(inventory.call(&"item_product", int(unit))) != TABLE:
			continue
		table = candidate
		if use_bounds:
			var measured: Variant = world.call(&"_bounds", table)
			if measured is AABB:
				bounds = measured
		break
	var out := PackedVector3Array()
	var previous := from
	for goal: Vector3 in goals:
		if table != null and use_bounds and _segment_hits_table(table, bounds, previous, goal):
			out.append(_table_detour(table, bounds, previous, goal))
		out.append(goal)
		previous = goal
	return out


static func is_meeting_chair(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	chair: Node3D,
) -> bool:
	if chair == null:
		return false
	var chair_unit := -1
	for unit: Variant in furniture:
		if furniture[unit] == chair:
			chair_unit = int(unit)
			break
	if chair_unit < 0 or not CHAIRS.has(StringName(inventory.call(&"item_product", chair_unit))):
		return false
	var use_bounds := world.has_method(&"_bounds")
	for unit: Variant in furniture:
		var table := furniture[unit] as Node3D
		if table == null or not _in_place(world, table, place):
			continue
		if StringName(inventory.call(&"item_product", int(unit))) != TABLE:
			continue
		if not use_bounds:
			if _flat_distance(table.global_position, chair.global_position) <= 2.2:
				return true
			continue
		var bounds := AABB()
		var measured: Variant = world.call(&"_bounds", table)
		if measured is AABB:
			bounds = measured
		if _edge_gap(table, bounds, chair) <= CHAIR_REACH:
			return true
	return false


static func _seat_pose(chair: Node3D) -> Transform3D:
	for target: WorldInteractable in chair.find_children("*", "WorldInteractable", true, false):
		if target.interactable_id != &"sit":
			continue
		var pose: Variant = target.get_meta(&"seat_pose", null)
		if pose is Transform3D and (pose as Transform3D).is_finite():
			return pose
	return Transform3D(Basis.IDENTITY, Vector3(INF, INF, INF))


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


static func _segment_hits_table(table: Node3D, bounds: AABB, a: Vector3, b: Vector3) -> bool:
	const PAD := 0.3
	var steps := maxi(int(_flat_distance(a, b) / 0.25), 1)
	for step in steps + 1:
		var point := table.to_local(a.lerp(b, float(step) / float(steps)))
		if point.x > bounds.position.x - PAD and point.x < bounds.end.x + PAD \
				and point.z > bounds.position.z - PAD and point.z < bounds.end.z + PAD:
			return true
	return false


static func _table_detour(table: Node3D, bounds: AABB, a: Vector3, b: Vector3) -> Vector3:
	const MARGIN := 0.8
	var corners: Array[Vector3] = [
		Vector3(bounds.position.x - MARGIN, 0.0, bounds.position.z - MARGIN),
		Vector3(bounds.end.x + MARGIN, 0.0, bounds.position.z - MARGIN),
		Vector3(bounds.position.x - MARGIN, 0.0, bounds.end.z + MARGIN),
		Vector3(bounds.end.x + MARGIN, 0.0, bounds.end.z + MARGIN),
	]
	var best := table.to_global(corners[0])
	var best_length := INF
	for corner: Vector3 in corners:
		var world := table.to_global(corner)
		world.y = a.y
		var length := _flat_distance(a, world) + _flat_distance(world, b)
		if length < best_length:
			best = world
			best_length = length
	return best


static func _building(world: Node, place: StringName) -> Node3D:
	var node_name := "House"
	if place == &"startup":
		node_name = "StartupOffice"
	elif place == &"enterprise":
		node_name = "EnterpriseOffice"
	return world.get_node_or_null(NodePath(node_name)) as Node3D
