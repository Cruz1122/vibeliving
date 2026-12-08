extends SceneTree
## Contract test for the D2 chest freezer aisle (playtest map).
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_d2_freezer_aisle.gd
##
## Footprints are measured synchronously after the map is added: the deferred
## static batch later replaces the source meshes, which empties `_bounds()`.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const FREEZER_COUNT := 4
const MIN_AISLE := 1.2
## Freezer aisles must match the mean gondola aisle within this tolerance, and
## freezer rows must match the gondola rows' length and depth within it.
const SPACING_TOLERANCE := 0.1
## Free floor a customer needs in front of the checkout (capsule is 0.7 m).
const MIN_COUNTER_ZONE := 0.9
const WALL_X := 5.706
const BACK_Z := -4.48
## The sliding entrance spans x -1..1; keep a corridor in from the facade.
const ENTRANCE := Rect2(-1.25, 1.0, 2.5, 3.0)
const PLAYER_RADIUS := 0.35

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	var interior := map.get_node(^"D2/d2/Interior") as Node3D
	var aisle := interior.get_node_or_null(^"FreezerAisle") as Node3D
	_check(aisle != null, "D2 has a freezer aisle")
	if aisle == null:
		_finish()
		return
	var west := _footprints(map, interior, aisle.get_node(^"WestRow"))
	var east := _footprints(map, interior, aisle.get_node(^"EastRow"))
	var freezers: Array[AABB] = west + east
	_check(freezers.size() == FREEZER_COUNT, "D2 has %d chest freezers (got %d)" % [FREEZER_COUNT, freezers.size()])
	_check(west.size() == east.size(), "both rows hold the same number of freezers")
	for box in freezers:
		_check(box.size.x < box.size.z, "each freezer runs lengthwise along the aisle")
	# Rows are straight and aligned with each other.
	for i in west.size():
		_check(is_equal_approx(west[i].position.x, west[0].position.x)
			and is_equal_approx(east[i].position.x, east[0].position.x), "each row is straight")
		_check(absf(west[i].position.z - east[i].position.z) < 0.01, "facing freezers are aligned")
	for i in freezers.size():
		for j in range(i + 1, freezers.size()):
			_check(not freezers[i].intersects(freezers[j]), "freezers %d and %d do not overlap" % [i, j])

	var upright_front := -INF
	var others := {}
	for gondola: Node3D in interior.get_node(^"GroceryAisles").get_children():
		others["gondola %s" % gondola.name] = _box(map, interior, gondola)
	for cooler: Node3D in interior.get_node(^"ColdDrinks").find_children("UprightCooler*", "Node3D", false, false):
		others["upright %s" % cooler.name] = _box(map, interior, cooler)
		upright_front = maxf(upright_front, (others["upright %s" % cooler.name] as AABB).end.z)
	var counter := interior.get_node(^"cash_register") as Node3D
	others["checkout"] = _box(map, interior, counter)
	for label: String in others:
		for box in freezers:
			_check(not (others[label] as AABB).intersects(box), "freezers clear the %s" % label)

	# Freezer rows repeat the gondola rows: same direction, length, depth and gaps.
	var gondolas: Array[AABB] = []
	for gondola: Node3D in interior.get_node(^"GroceryAisles").get_children():
		gondolas.append(_box(map, interior, gondola))
	gondolas.sort_custom(func(a: AABB, b: AABB) -> bool: return a.position.x < b.position.x)
	var gondola_gap := 0.0
	for i in range(1, gondolas.size()):
		gondola_gap += gondolas[i].position.x - gondolas[i - 1].end.x
	gondola_gap /= gondolas.size() - 1
	var gondola_east := gondolas.back().end.x as float
	var gaps := [_min_x(west) - gondola_east, _min_x(east) - _max_x(west)]
	print("gondola aisle %.3f m, freezer aisles %.3f / %.3f m" % [gondola_gap, gaps[0], gaps[1]])
	for gap: float in gaps:
		_check(gap >= MIN_AISLE, "each freezer aisle is at least %.1f m (got %.3f)" % [MIN_AISLE, gap])
		_check(absf(gap - gondola_gap) <= SPACING_TOLERANCE,
			"freezer aisles match the gondola aisle %.3f m (got %.3f)" % [gondola_gap, gap])
	var gondola_row := gondolas.back() as AABB
	for row: Array[AABB] in [west, east]:
		var span := _max_z(row) - row[0].position.z
		var depth := _max_x(row) - _min_x(row)
		print("freezer row %.3f x %.3f m (gondola row %.3f x %.3f m)" % [span, depth, gondola_row.size.z, gondola_row.size.x])
		_check(absf(row[0].position.z - gondola_row.position.z) <= SPACING_TOLERANCE
			and absf(_max_z(row) - gondola_row.end.z) <= SPACING_TOLERANCE,
			"each freezer row spans the gondola rows' length")
		_check(depth <= gondola_row.size.x + SPACING_TOLERANCE, "freezers are no deeper than a gondola")
	var front := -INF
	for box in freezers:
		front = maxf(front, box.end.z)
		_check(box.end.x < WALL_X and box.position.z > BACK_Z, "freezers stay inside the walls")
		_check(box.size.y < gondola_row.size.y, "freezers stay lower than the gondolas")
		_check(not ENTRANCE.intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)),
			"freezers keep the entrance clear")
	var counter_zone := (others["checkout"] as AABB).position.z - front
	print("floor in front of the checkout %.3f m" % counter_zone)
	_check(counter_zone >= MIN_COUNTER_ZONE, "customers keep room in front of the checkout")

	for _frame in 4:
		await process_frame
	await physics_frame
	await physics_frame
	_check_physics(interior, west, east, gondola_east, upright_front)
	_finish()


func _check_physics(interior: Node3D, west: Array[AABB], east: Array[AABB], gondola_east: float,
		upright_front: float) -> void:
	var space := interior.get_world_3d().direct_space_state
	var mid_x := (_max_x(west) + _min_x(east)) * 0.5
	for box in west + east:
		var center := box.get_center()
		var from := interior.to_global(Vector3(mid_x, 0.5, center.z))
		var to := interior.to_global(Vector3(center.x, 0.5, center.z))
		_check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty(),
			"each freezer blocks the player")
	var capsule := CapsuleShape3D.new()
	capsule.radius = PLAYER_RADIUS
	capsule.height = 1.8
	var front := _max_z(west + east)
	# Walk both freezer aisles back to the walkway in front of the upright coolers.
	var stop := upright_front + PLAYER_RADIUS + 0.05
	var walks := {mid_x: stop, (gondola_east + _min_x(west)) * 0.5: stop}
	for x: float in walks:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = capsule
		query.collision_mask = 1
		query.transform = Transform3D(Basis.IDENTITY, interior.to_global(Vector3(x, 0.95, front + 0.5)))
		query.motion = interior.global_basis * Vector3(0, 0, walks[x] - front - 0.5)
		var motion := space.cast_motion(query)
		_check(motion[0] >= 0.999, "a player capsule walks the full length at x=%.2f (got %.3f)" % [x, motion[0]])


func _footprints(map: Node3D, interior: Node3D, row: Node) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for holder: Node3D in row.get_children():
		boxes.append(_box(map, interior, holder))
	boxes.sort_custom(func(a: AABB, b: AABB) -> bool: return a.position.z < b.position.z)
	return boxes


func _box(map: Node3D, interior: Node3D, node: Node3D) -> AABB:
	return interior.global_transform.affine_inverse() * node.global_transform * map._bounds(node)


func _min_x(boxes: Array[AABB]) -> float:
	var value := INF
	for box in boxes:
		value = minf(value, box.position.x)
	return value


func _max_x(boxes: Array[AABB]) -> float:
	var value := -INF
	for box in boxes:
		value = maxf(value, box.end.x)
	return value


func _max_z(boxes: Array[AABB]) -> float:
	var value := -INF
	for box in boxes:
		value = maxf(value, box.end.z)
	return value


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		push_error(message)


func _finish() -> void:
	if _failures.is_empty():
		print("D2 freezer aisle test passed")
		quit(0)
	else:
		print("D2 freezer aisle test FAILED (%d):\n- %s" % [_failures.size(), "\n- ".join(_failures)])
		quit(1)
