extends SceneTree
## Headless test for the desk-chair rule and the computer facing its chair.
##
## Run with:
##   godot --headless --path . -s res://game/app/session/tests/test_office_layout.gd

const OfficeLayout := preload("res://game/app/session/office_layout.gd")
const ROOM: StringName = &"startup_f0_front"


class FakeInventory extends RefCounted:
	var products: Dictionary = {}

	func item_product(unit: int) -> StringName:
		return products.get(unit, &"")


class FakeWorld extends Node3D:
	func office_room_at(_point: Vector3) -> StringName:
		return ROOM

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


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := FakeWorld.new()
	root.add_child(world)

	var desk := Node3D.new()
	world.add_child(desk)
	var top := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.25, 0.75, 0.67)
	top.mesh = box
	top.position = Vector3(0, 0.375, 0)
	desk.add_child(top)

	var computer := Node3D.new()
	computer.position = Vector3(0, 0.78, 0)
	world.add_child(computer)
	var laptop := MeshInstance3D.new()
	laptop.mesh = BoxMesh.new()
	computer.add_child(laptop)

	var chair := Node3D.new()
	world.add_child(chair)

	var inventory := FakeInventory.new()
	inventory.products = {1: &"escritorio", 2: &"computer_desktop", 3: &"silla_gaming"}
	var furniture := {1: desk, 2: computer, 3: chair}

	chair.position = Vector3(0, 0, 0.75)
	var front: Dictionary = OfficeLayout.scan(world, furniture, inventory).desks[1]
	_check(front.get("chair", 0) == 3, "a chair at the front of the desk is valid")
	_check(front.missing.is_empty(), "a front chair completes the station")

	chair.position = Vector3(0, 0, -0.75)
	var back: Dictionary = OfficeLayout.scan(world, furniture, inventory).desks[1]
	_check(back.get("chair", 0) == 3, "a chair at the back of the desk is valid")

	chair.position = Vector3(0.9, 0, 0)
	var side: Dictionary = OfficeLayout.scan(world, furniture, inventory).desks[1]
	_check(not side.has("chair"), "a chair at the side does not count as a desk chair")
	_check(not side.missing.is_empty(), "a side chair leaves the station incomplete")

	computer.position = Vector3.ZERO
	chair.position = Vector3(0, 0, 1)
	OfficeLayout.face_chair(computer, chair)
	_check(computer.global_basis.z.dot(Vector3(0, 0, 1)) > 0.99, "the laptop front points at a chair on +Z")

	chair.position = Vector3(1, 0, 0)
	OfficeLayout.face_chair(computer, chair)
	_check(computer.global_basis.z.dot(Vector3(1, 0, 0)) > 0.99, "the laptop front turns to a chair on +X")

	if _failures == 0:
		print("PASS test_office_layout")
	else:
		printerr("FAIL test_office_layout: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok  ", message)
	else:
		_failures += 1
		printerr("  FAIL ", message)
