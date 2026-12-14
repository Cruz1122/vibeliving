extends RefCounted

const TABLES: Array[StringName] = [&"mesa_reuniones", &"escritorio"]
const CHAIRS: Array[StringName] = [&"silla", &"silla_gaming"]
## Horizontal distance from the table edge to the seat pose within which a chair
## can serve the table (X-D3). A chair pushed back from the table still counts;
## one across the room does not.
const CHAIR_REACH := 1.5
## Verdict of [method chair_verdict] for a chair that serves the table.
const SERVES := &"serves"
## Seat-to-floor height difference allowed between a chair and the table.
const FLOOR_TOLERANCE := 0.40
## Cosine of the widest angle between the seat's look direction and the table.
const FACING_DOT := 0.5
## A seat closer than this to the table edge is tucked in: it faces the middle.
const TUCKED_GAP := 0.10


## The live node of [param unit], or null when it was freed or never mounted.
## Casting a freed object errors, so the validity check comes first.
static func node_of(furniture: Dictionary, unit: int) -> Node3D:
	var raw: Variant = furniture.get(unit)
	return raw as Node3D if is_instance_valid(raw) else null


## The one rule for "this chair serves this table". Same office room (or inside
## the house for the home), same floor, seat within [constant CHAIR_REACH] of the
## table edge and looking at the table. [param reserved] is keyed by chair node:
## desk chairs claimed by a workstation never double as meeting seats.
static func chair_serves_table(world: Node, table: Node3D, chair: Node3D, reserved: Dictionary = {}) -> bool:
	return chair_verdict(world, table, chair, reserved) == SERVES


## Why a chair does or does not serve a table: [constant SERVES], &"reserved",
## &"no_seat", &"other_room", &"wrong_floor", &"too_far" or &"not_facing".
static func chair_verdict(world: Node, table: Node3D, chair: Node3D, reserved: Dictionary = {}) -> StringName:
	if not is_instance_valid(table) or not is_instance_valid(chair):
		return &"no_seat"
	if reserved.has(chair):
		return &"reserved"
	var seat := _seat_pose(chair)
	if not seat.is_finite():
		return &"no_seat"
	if not _same_room(world, table, chair):
		return &"other_room"
	var bounds := _table_bounds(world, table)
	var floor_y := table.to_global(Vector3(0.0, bounds.position.y, 0.0)).y
	if absf(seat.origin.y - floor_y) > FLOOR_TOLERANCE:
		return &"wrong_floor"
	if _chair_gap(table, bounds, seat.origin) > CHAIR_REACH:
		return &"too_far"
	return SERVES if _faces_table(table, bounds, seat) else &"not_facing"


## What the furniture of [param place] offers a meeting of [param seats] people.
## `ready`, `tables`, `chairs` (serving chairs at the best table), `line` (the
## client's remark), plus `reason` (&"" when ready, else &"no_table", &"missing",
## &"too_far" or &"not_facing") and `hint` (what the player should fix).
static func assess(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	seats: int,
	feminine: bool,
	reserved: Dictionary = {},
) -> Dictionary:
	var tables := 0
	var best := {"serving": 0, "facing_off": 0, "far": 0}
	for unit: int in furniture:
		var table := node_of(furniture, unit)
		if table == null or inventory.item_product(unit) not in TABLES:
			continue
		if not _in_place(world, table, place):
			continue
		tables += 1
		var survey := _survey(world, table, furniture, inventory, reserved)
		if survey["serving"] > best["serving"] or (survey["serving"] == best["serving"] \
				and survey["serving"] + survey["facing_off"] > best["serving"] + best["facing_off"]):
			best = survey
	var serving: int = best["serving"]
	var ready := serving >= seats
	var reason := &""
	if not ready:
		reason = &"no_table" if tables == 0 else _reason(best, seats)
	var standing := "parada" if feminine else "parado"
	return {
		"ready": ready,
		"tables": tables,
		"chairs": serving,
		"reason": reason,
		"hint": "" if ready else _hint(reason, serving, seats),
		"line": "" if ready else "¿Qué, me vas a dejar aquí %s o qué?" % standing,
	}


static func seat_routes(
	world: Node,
	furniture: Dictionary,
	inventory: Object,
	place: StringName,
	from: Vector3,
	player_chair: Node3D,
	reserved: Dictionary = {},
) -> Array[Dictionary]:
	var routes: Array[Dictionary] = []
	for unit: int in furniture:
		var table := node_of(furniture, unit)
		var product: StringName = inventory.item_product(unit)
		if table == null or product not in TABLES:
			continue
		if not _in_place(world, table, place):
			continue
		var chairs := serving_chairs(world, table, furniture, inventory, reserved)
		var bounds := _table_bounds(world, table)
		var table_rank := 0 if chairs.has(player_chair) else (1 if product == &"mesa_reuniones" else 2)
		for chair: Node3D in chairs:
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


## Every chair of [param furniture] that serves [param table].
static func serving_chairs(
	world: Node, table: Node3D, furniture: Dictionary, inventory: Object, reserved: Dictionary = {}
) -> Array[Node3D]:
	var chairs: Array[Node3D] = []
	for unit: int in furniture:
		var chair := node_of(furniture, unit)
		if chair != null and inventory.item_product(unit) in CHAIRS \
				and chair_serves_table(world, table, chair, reserved):
			chairs.append(chair)
	return chairs


## Counts the chairs around one table by what stops them from serving it.
static func _survey(
	world: Node, table: Node3D, furniture: Dictionary, inventory: Object, reserved: Dictionary
) -> Dictionary:
	var counts := {"serving": 0, "facing_off": 0, "far": 0}
	for unit: int in furniture:
		var chair := node_of(furniture, unit)
		if chair == null or inventory.item_product(unit) not in CHAIRS:
			continue
		match chair_verdict(world, table, chair, reserved):
			SERVES:
				counts["serving"] += 1
			&"not_facing":
				counts["facing_off"] += 1
			&"too_far", &"other_room", &"wrong_floor":
				counts["far"] += 1
	return counts


static func _reason(survey: Dictionary, seats: int) -> StringName:
	var near: int = survey["serving"] + survey["facing_off"]
	if near >= seats:
		return &"not_facing"
	if near + survey["far"] >= seats:
		return &"too_far"
	return &"missing"


static func _hint(reason: StringName, serving: int, seats: int) -> String:
	var count := "%d/%d" % [serving, seats]
	match reason:
		&"no_table":
			return "Falta una mesa de reuniones o un escritorio."
		&"not_facing":
			return "Las sillas no miran la mesa: gíralas (%s)." % count
		&"too_far":
			return "Hay sillas, pero están lejos de la mesa (%s)." % count
	return "Faltan sillas junto a la mesa (%s)." % count


static func _table_bounds(world: Node, table: Node3D) -> AABB:
	return world.call(&"_bounds", table) if world.has_method(&"_bounds") else AABB()


## Horizontal distance from the seat to the table footprint.
static func _chair_gap(table: Node3D, bounds: AABB, origin: Vector3) -> float:
	var point := table.to_local(origin)
	var edge := Vector2(
		clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.z, bounds.position.z, bounds.end.z)
	)
	return edge.distance_to(Vector2(point.x, point.z))


## The seat looks along -Z of its pose. A tucked-in seat faces the table
## middle; any other aims at the nearest point of the footprint.
static func _faces_table(table: Node3D, bounds: AABB, seat: Transform3D) -> bool:
	var point := table.to_local(seat.origin)
	var flat := Vector2(point.x, point.z)
	var aim := Vector2(
		clampf(flat.x, bounds.position.x, bounds.end.x),
		clampf(flat.y, bounds.position.z, bounds.end.z)
	)
	if flat.distance_to(aim) < TUCKED_GAP:
		aim = Vector2(bounds.get_center().x, bounds.get_center().z)
	var to_table := aim - flat
	var look := table.global_basis.inverse() * (-seat.basis.z)
	var look_flat := Vector2(look.x, look.z)
	if to_table.length() < TUCKED_GAP or look_flat.length_squared() < 0.0001:
		return true
	return look_flat.normalized().dot(to_table.normalized()) >= FACING_DOT


## Offices compare their office (startup or enterprise); the home compares the
## house volume. A chair behind a wall of another office never matches.
static func _same_room(world: Node, table: Node3D, chair: Node3D) -> bool:
	if world.has_method(&"office_room_at"):
		var table_office := _office_of(world, table)
		if table_office != "":
			return table_office == _office_of(world, chair)
	return _in_place(world, chair, &"home")


static func _office_of(world: Node, model: Node3D) -> String:
	var room := String(world.call(&"office_room_at", model.global_position + Vector3.UP * 0.18))
	return room.get_slice("_", 0)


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
