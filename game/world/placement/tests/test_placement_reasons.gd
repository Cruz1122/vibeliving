extends SceneTree
## Headless test for the placement refusal reasons (T-313, A21-002).
##
## FurniturePlacement names why a preview is red (collision, outside, wall, floor) instead of
## one generic state, and a confirmation on a red preview emits `rejected(reason)` so the
## session can explain it and play the reject cue.
##
## Run with:
##   godot --headless --path . -s res://game/world/placement/tests/test_placement_reasons.gd

const PlacementScript: GDScript = preload("res://game/world/placement/furniture_placement.gd")
const CHAIR := &"silla"
const POSTER := &"decoracion_cuadro"
const FLOOR_SIZE := Vector3(20.0, 0.2, 20.0)
const STAND_AT := Vector3(0.0, 0.0, 4.0)
const EYE_HEIGHT := 1.6
const SETTLE_FRAMES := 2

var _failures := 0
var _world: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _placement: Node3D
var _rejections: Array[StringName] = []
var _confirmations := 0


func _initialize() -> void:
	await process_frame
	_build_world()
	await _settle()
	await _expect(CHAIR, Vector3.ZERO, &"", "a chair on free floor has no reason")
	var crate := _box_body(Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.25, 0.0))
	await _expect(CHAIR, Vector3.ZERO, &"collision", "a chair overlapping a crate is a collision")
	crate.free()
	var table := _box_body(Vector3(1.6, 0.75, 1.0), Vector3(0.0, 0.375, 0.0))
	table.set_meta(&"furniture_surface", &"mesa_reuniones")
	await _expect(CHAIR, Vector3(0.0, 0.75, 0.0), &"floor", "a chair on a table top needs the floor")
	table.free()
	await _expect(POSTER, Vector3.ZERO, &"wall", "a poster aimed at the floor needs a wall")
	_world.set(&"indoors", false)
	await _expect(CHAIR, Vector3.ZERO, &"outside", "a chair outside the rooms is outside")
	_world.set(&"indoors", true)
	await _test_rejected_confirmation()
	if _failures == 0:
		print("PASS test_placement_reasons")
	else:
		printerr("FAIL test_placement_reasons: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_rejected_confirmation() -> void:
	var crate := _box_body(Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.25, 0.0))
	await _preview(CHAIR, Vector3.ZERO)
	_placement.request_confirmation()
	_placement._physics_process(0.0)
	_check(_rejections == [&"collision"], "confirming a red preview reports why (got %s)" % [_rejections])
	_check(_confirmations == 0, "a red preview is not placed")
	_placement.cancel()
	crate.free()
	_rejections.clear()
	await _preview(CHAIR, Vector3.ZERO)
	_placement.request_confirmation()
	_placement._physics_process(0.0)
	_check(_confirmations == 1 and _rejections.is_empty(), "a green preview is placed without a rejection")
	_placement.cancel()


func _expect(product: StringName, floor_point: Vector3, reason: StringName, label: String) -> void:
	await _preview(product, floor_point)
	var got: StringName = _placement.get(&"reason")
	_check(got == reason and _placement.valid == reason.is_empty(), "%s (reason '%s', valid %s)" % [label, got, _placement.valid])
	_placement.cancel()


func _preview(product: StringName, floor_point: Vector3) -> void:
	_placement.start(1, product)
	_camera.look_at(floor_point, Vector3.UP)
	await _settle()
	_placement._physics_process(0.0)


func _build_world() -> void:
	_world = Node3D.new()
	_world.set_script(_stub_map_script())
	root.add_child(_world)
	_box_body(FLOOR_SIZE, Vector3(0.0, -FLOOR_SIZE.y * 0.5, 0.0))
	_player = CharacterBody3D.new()
	_world.add_child(_player)
	_player.global_position = STAND_AT
	_camera = Camera3D.new()
	_player.add_child(_camera)
	_camera.position = Vector3.UP * EYE_HEIGHT
	_placement = PlacementScript.new()
	_world.add_child(_placement)
	_placement.setup(_world, _player, _camera)
	if _placement.has_signal(&"rejected"):
		_placement.connect(&"rejected", func(reason: StringName) -> void: _rejections.append(reason))
	_placement.confirmed.connect(func(_unit: int, _pose: Transform3D, _wall: bool) -> void: _confirmations += 1)


func _box_body(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	_world.add_child(body)
	body.global_position = at
	return body


## Every product is a 64 cm box resting on its origin; [code]indoors[/code] drives the room check.
func _stub_map_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = """extends Node3D

var indoors := true


func make_furniture(parent: Node3D, _product: StringName, at: Vector3, _preview := false) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = at
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.64, 0.95, 0.64)
	mesh.mesh = box
	mesh.position = Vector3(0.0, 0.475, 0.0)
	holder.add_child(mesh)
	return holder


func _bounds(node: Node3D) -> AABB:
	var mesh := node.get_child(0) as MeshInstance3D
	return mesh.transform * mesh.get_aabb()


func bounds_excluding(node: Node3D, _prefixes: Array[String]) -> AABB:
	return _bounds(node)


func set_screen_mounted(_model: Node3D, _wall: bool) -> void:
	pass


func encloses_furniture(_pose: Transform3D, _bounds_box: AABB) -> bool:
	return indoors
"""
	script.reload()
	return script


func _settle() -> void:
	for frame in SETTLE_FRAMES:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
