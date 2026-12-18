extends SceneTree
## Headless test for the one rule that decides whether a chair serves a meeting
## table. The daily-meeting scan, the contract/visit readiness check and the
## client seat routes must give the same verdict for the same furniture.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_meeting_furniture.gd

const MeetingFurniture := preload("res://game/app/session/meeting_furniture.gd")
const OfficeLayout := preload("res://game/app/session/office_layout.gd")
const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")

const ENTERPRISE: StringName = &"enterprise_f0_front"
const STARTUP: StringName = &"startup_f0_front"
## Table footprint used by the fake world: 3.6 m along X, 1.2 m along Z.
const TABLE_HALF_X := 1.8
const TABLE_HALF_Z := 0.6
## Reach under test: the gap between the seat and the table edge, in metres.
const REACH := 1.5


class FakeInventory extends RefCounted:
	var products: Dictionary = {}

	func item_product(unit: int) -> StringName:
		return products.get(unit, &"")


## Rooms split at x = 3: an enterprise room around the table and a startup room
## behind a wall on the +X side.
class FakeWorld extends Node3D:
	func office_room_at(point: Vector3) -> StringName:
		return &"startup_f0_front" if point.x >= 3.0 else &"enterprise_f0_front"

	func _bounds(node: Node3D) -> AABB:
		var box := AABB()
		var first := true
		var inverse := node.global_transform.affine_inverse()
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var piece := inverse * mesh.global_transform * mesh.get_aabb()
			box = piece if first else box.merge(piece)
			first = false
		return box


var _failures := 0
var _units := 0
var _world: FakeWorld
var _inventory: FakeInventory
var _furniture: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_reach_value()
	_check_matrix()
	_check_reasons()
	_check_freed_furniture_is_skipped()
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	await process_frame
	_check_flat_first_mesh_bounds(map)
	_check_real_furniture(map)
	map.queue_free()
	if _failures == 0:
		print("PASS test_meeting_furniture")
	else:
		printerr("FAIL test_meeting_furniture: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check_reach_value() -> void:
	_check(is_equal_approx(MeetingFurniture.CHAIR_REACH, REACH), "the chair reach is %.1f m from the table edge" % REACH)


# --- fixtures --------------------------------------------------------------

func _reset() -> void:
	if _world != null:
		_world.queue_free()
	_world = FakeWorld.new()
	root.add_child(_world)
	_inventory = FakeInventory.new()
	_furniture = {}
	_units = 0


## A table whose mesh rests on the floor when [param origin_above_floor] metres
## are subtracted from its origin height.
func _table(origin_above_floor := 0.0, product: StringName = &"mesa_reuniones") -> int:
	var table := Node3D.new()
	_world.add_child(table)
	table.position = Vector3(0.0, origin_above_floor, 0.0)
	var top := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(TABLE_HALF_X * 2.0, 0.75, TABLE_HALF_Z * 2.0)
	top.mesh = box
	top.position = Vector3(0.0, 0.375 - origin_above_floor, 0.0)
	table.add_child(top)
	return _register(table, product)


## A chair at [param at] whose seat looks along [param face]. The model front is
## +Z and the seat pose looks along -Z of its basis, as the world builds them.
func _chair(at: Vector3, face: Vector3, product: StringName = &"silla") -> int:
	var chair := Node3D.new()
	_world.add_child(chair)
	chair.position = at
	var flat := Vector3(face.x, 0.0, face.z).normalized()
	chair.basis = Basis(Vector3.UP, atan2(flat.x, flat.z))
	var seat := WorldInteractable.new()
	seat.interactable_id = &"sit"
	seat.interaction_kind = &"sit"
	seat.set_meta(&"seat_pose", Transform3D(Basis(Vector3.UP, chair.global_rotation.y + PI), at))
	chair.add_child(seat)
	return _register(chair, product)


func _register(node: Node3D, product: StringName) -> int:
	_units += 1
	_furniture[_units] = node
	_inventory.products[_units] = product
	return _units


## Seat on the near side of the table (+Z), [param gap] metres from its edge,
## looking at the table.
func _facing_chair(gap: float, x := 0.0, y := 0.0) -> int:
	return _chair(Vector3(x, y, TABLE_HALF_Z + gap), Vector3(0, 0, -1))


## A desk with a computer on it, [param at] its centre. The chair in front of it
## (towards the table) becomes the desk's chair.
func _station(at: Vector3) -> void:
	var desk := Node3D.new()
	_world.add_child(desk)
	desk.position = at
	var top := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.25, 0.75, 0.67)
	top.mesh = box
	top.position = Vector3(0, 0.375, 0)
	desk.add_child(top)
	_register(desk, &"escritorio")
	var computer := Node3D.new()
	_world.add_child(computer)
	computer.position = at + Vector3(0, 0.78, 0)
	var laptop := MeshInstance3D.new()
	laptop.mesh = BoxMesh.new()
	computer.add_child(laptop)
	_register(computer, &"computer_desktop")


# --- verdicts --------------------------------------------------------------

## What each of the three routes says about [param chair_unit].
func _verdicts(table_unit: int, chair_unit: int) -> Dictionary:
	var layout := OfficeLayout.scan(_world, _furniture, _inventory)
	var reserved: Dictionary = layout["reserved_chairs"]
	var scanned: bool = (layout.daily_chairs[table_unit] as Array).has(chair_unit)
	var lone := {table_unit: _furniture[table_unit], chair_unit: _furniture[chair_unit]}
	var assessed: bool = bool(MeetingFurniture.assess(
		_world, lone, _inventory, &"enterprise", 1, false, reserved)["ready"])
	var routes := MeetingFurniture.seat_routes(
		_world, lone, _inventory, &"enterprise", Vector3.ZERO, null, reserved)
	var routed := not routes.is_empty()
	var direct := MeetingFurniture.chair_serves_table(
		_world, _furniture[table_unit], _furniture[chair_unit], reserved)
	return {"scan": scanned, "assess": assessed, "routes": routed, "predicate": direct}


func _expect(table_unit: int, chair_unit: int, expected: bool, label: String) -> void:
	var got := _verdicts(table_unit, chair_unit)
	for route: String in got:
		_check(got[route] == expected, "%s: %s says %s" % [label, route, "serves" if expected else "does not serve"])


func _check_matrix() -> void:
	_reset()
	var table := _table()
	_expect(table, _facing_chair(0.5), true, "chair 0.5 m from the edge facing the table")
	_reset()
	table = _table()
	_expect(table, _facing_chair(REACH - 0.1), true, "chair just inside the reach")
	_reset()
	table = _table()
	_expect(table, _facing_chair(2.9), false, "chair 2.9 m from the edge")
	_reset()
	table = _table()
	_expect(table, _facing_chair(0.0), true, "chair tucked against the edge")
	_reset()
	table = _table()
	_expect(table, _chair(Vector3(TABLE_HALF_X + 0.3, 0, 0), Vector3(-1, 0, 0)), true, "chair at the table end facing it")
	_reset()
	table = _table()
	# The wall is at x = 3: the seat is 1.4 m from the edge, inside the reach, but in the next room.
	_expect(table, _chair(Vector3(3.2, 0, 0.0), Vector3(-1, 0, 0)), false, "chair across the wall")
	_reset()
	table = _table(0.5)
	_expect(table, _facing_chair(0.6), true, "table origin 0.5 m above the floor")
	_reset()
	table = _table()
	_expect(table, _facing_chair(0.6, 0.0, 3.2), false, "chair on another floor")
	_reset()
	table = _table()
	_expect(table, _chair(Vector3(0, 0, TABLE_HALF_Z + 0.6), Vector3(0, 0, 1)), false, "chair facing away")
	_reset()
	table = _table()
	_expect(table, _chair(Vector3(0, 0, TABLE_HALF_Z + 0.6), Vector3(1, 0, 0)), false, "chair looking sideways")
	_reset()
	table = _table()
	var desk_chair := _facing_chair(0.5)
	_station(Vector3(0, 0, TABLE_HALF_Z + 1.2))
	_expect(table, desk_chair, false, "chair reserved by a workstation")
	_reset()
	table = _table()
	var no_seat := Node3D.new()
	_world.add_child(no_seat)
	no_seat.position = Vector3(0, 0, TABLE_HALF_Z + 0.5)
	var bare := _register(no_seat, &"silla")
	_check(not MeetingFurniture.chair_serves_table(_world, _furniture[table], _furniture[bare]),
		"a chair without a seat is never a meeting seat")


func _check_reasons() -> void:
	_reset()
	var table := _table()
	var report := MeetingFurniture.assess(_world, _furniture, _inventory, &"enterprise", 2, false)
	_check(not report["ready"] and report["reason"] == &"missing", "no chairs at all reads as missing")
	_facing_chair(0.5)
	report = MeetingFurniture.assess(_world, _furniture, _inventory, &"enterprise", 2, false)
	_check(report["chairs"] == 1 and report["reason"] == &"missing", "one chair reads as missing")
	_chair(Vector3(0, 0, TABLE_HALF_Z + 0.5), Vector3(0, 0, 1))
	report = MeetingFurniture.assess(_world, _furniture, _inventory, &"enterprise", 2, false)
	_check(report["chairs"] == 1 and report["reason"] == &"not_facing", "a chair looking away reads as not facing")
	_check(String(report["hint"]).contains("miran"), "the not-facing hint tells the player to turn the chair")
	_reset()
	table = _table()
	_facing_chair(0.5)
	_facing_chair(2.9)
	report = MeetingFurniture.assess(_world, _furniture, _inventory, &"enterprise", 2, false)
	_check(report["reason"] == &"too_far", "a distant chair reads as too far")
	_check(String(report["hint"]).contains("lejos"), "the too-far hint says the chair is far")
	_facing_chair(0.5, 0.8)
	report = MeetingFurniture.assess(_world, _furniture, _inventory, &"enterprise", 2, false)
	_check(report["ready"] and report["reason"] == &"" and report["chairs"] == 2,
		"two chairs facing the table are enough (X-D3): no opposite-sides rule")
	_reset()
	_facing_chair(0.5)
	report = MeetingFurniture.assess(_world, _furniture, _inventory, &"enterprise", 2, false)
	_check(report["reason"] == &"no_table", "chairs without a table read as no table")


## The first mesh of a node is flat. The old merge treated "no volume" as
## "empty" and replaced the accumulated box with the next mesh.
func _check_flat_first_mesh_bounds(map: Node3D) -> void:
	var node := Node3D.new()
	map.add_child(node)
	var flat := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(1.0, 0.0, 1.0)
	flat.mesh = plane
	node.add_child(flat)
	var tall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.2, 1.0, 0.2)
	tall.mesh = box
	tall.position = Vector3(2.0, 0.5, 0.0)
	node.add_child(tall)
	var bounds: AABB = map._bounds(node)
	_check(bounds.position.x <= -0.49 and bounds.end.x >= 2.09,
		"a flat first mesh keeps the merged footprint (got %s)" % bounds)
	node.free()


func _check_freed_furniture_is_skipped() -> void:
	_reset()
	var table := _table()
	var chair := _facing_chair(0.5)
	var ghost := _facing_chair(0.5, 0.8)
	(_furniture[ghost] as Node3D).free()
	var layout := OfficeLayout.scan(_world, _furniture, _inventory)
	_check((layout.daily_chairs[table] as Array) == [chair], "a freed unit is skipped by the layout scan")


## The fakes above encode the facing convention. These pieces are mounted by the
## real world, so a wrong assumption about the seat pose shows up here.
func _check_real_furniture(map: Node3D) -> void:
	var enterprise := map.get_node(^"EnterpriseOffice") as Node3D
	var inventory := FakeInventory.new()
	var furniture := {}
	var anchor := enterprise.to_global(Vector3(0.0, 0.12, 1.35))
	var table: Node3D = map.mount_furniture(&"mesa_reuniones", Transform3D(Basis.IDENTITY, anchor))
	furniture[1] = table
	inventory.products[1] = &"mesa_reuniones"
	var bounds: AABB = map._bounds(table)
	_check(bounds.size.x > 1.0, "the real table has a footprint")
	for turn: float in [0.0, PI]:
		for index in 2:
			var side := -1.0 if index == 0 else 1.0
			var at := table.global_transform * Vector3(side * 0.7, 0.0, bounds.end.z + 0.45)
			at.y = anchor.y
			var toward := table.global_position - at
			toward.y = 0.0
			# The seat pose is baked when a piece is mounted, as when it is placed.
			var chair: Node3D = map.mount_furniture(
				&"silla", Transform3D(Basis(Vector3.UP, atan2(toward.x, toward.z) + turn), at))
			furniture[2 + index] = chair
			inventory.products[2 + index] = &"silla"
		var report := MeetingFurniture.assess(map, furniture, inventory, &"enterprise", 2, false)
		if turn == 0.0:
			_check(bool(report["ready"]) and report["chairs"] == 2,
				"two real chairs placed facing the real table are ready (%s)" % [report])
		else:
			_check(not bool(report["ready"]) and report["reason"] == &"not_facing",
				"the same chairs turned around are not ready (%s)" % [report])
		for index in 2:
			(furniture[2 + index] as Node3D).free()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
