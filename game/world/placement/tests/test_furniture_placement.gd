extends SceneTree
## Headless regression test for the furniture placement rules (T-129: A21-001, A21-003, A21-005).
##
## A flat StaticBody3D floor, a stub map and a real camera drive the real placement path
## (_physics_process: aim ray, support probes, room check and clearance box):
## - the player's own capsule and NPC bodies never make a spot red;
## - a solid obstacle or another piece of furniture under the preview still does;
## - support probes follow the model's AABB centre, not the node origin.
##
## Run with:
##   godot --headless --path . -s res://game/world/placement/tests/test_furniture_placement.gd

const PlacementScript: GDScript = preload("res://game/world/placement/furniture_placement.gd")

const CHAIR := &"silla"
## A 64 x 64 cm chair-sized box whose node origin sits at its centre, on the floor.
const CHAIR_SIZE := Vector3(0.64, 0.95, 0.64)
const CORNER_ORIGIN := &"corner_origin"
## The aim point on the floor: 0.5 m in front of the player's feet, as in a small room.
const AIM_AT := Vector3(0.0, 0.0, -0.5)
const FLOOR_SIZE := Vector3(20.0, 0.2, 20.0)
## A compact meeting table, its long side along x.
const TABLE_SIZE := Vector3(1.6, 0.75, 1.0)
const CAPSULE_RADIUS := 0.35
const CAPSULE_HEIGHT := 1.8
const EYE_HEIGHT := 1.6
## Bodies join the physics space on the next physics step.
const SETTLE_FRAMES := 2

var _failures := 0
var _world: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _placement: Node3D


func _initialize() -> void:
	await process_frame
	_build_world()
	await _settle()
	await _test_empty_floor_is_valid()
	await _test_player_capsule_does_not_block()
	await _test_npc_body_does_not_block()
	await _test_solid_obstacle_blocks()
	await _test_furniture_surface_blocks()
	await _test_support_follows_the_model_centre()
	await _test_chair_faces_the_nearest_table()
	await _test_chair_far_from_a_table_follows_the_view()
	await _test_chair_ignores_a_table_on_another_floor()
	if _failures == 0:
		print("PASS test_furniture_placement")
	else:
		printerr("FAIL test_furniture_placement: %d failure(s)" % _failures)
	quit(1 if _failures > 0 else 0)


func _test_empty_floor_is_valid() -> void:
	_stand_player(Vector3(0.0, 0.0, 4.0))
	await _assert_valid(CHAIR, Vector3.ZERO, true, "a chair on empty floor is valid")


## A21-001: the preview box reaches the player's 35 cm capsule.
func _test_player_capsule_does_not_block() -> void:
	_stand_player(Vector3.ZERO)
	await _assert_valid(CHAIR, AIM_AT, true, "a chair 0.5 m from the player's feet is valid")


func _test_npc_body_does_not_block() -> void:
	_stand_player(Vector3(0.0, 0.0, 4.0))
	# Beside the aim line, so only the clearance box reaches the visitor.
	var npc := _capsule_body(CharacterBody3D.new(), Vector3(0.5, 0.0, 0.0))
	await _assert_valid(CHAIR, Vector3.ZERO, true, "a chair over a visitor's body is valid")
	npc.free()


func _test_solid_obstacle_blocks() -> void:
	_stand_player(Vector3(0.0, 0.0, 4.0))
	var crate := _box_body(Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.25, 0.0))
	await _assert_valid(CHAIR, Vector3.ZERO, false, "a chair overlapping a solid box is red")
	crate.free()


func _test_furniture_surface_blocks() -> void:
	_stand_player(Vector3(0.0, 0.0, 6.0))
	var table := _box_body(Vector3(1.6, 0.75, 1.0), Vector3(0.0, 0.375, 0.0))
	table.set_meta(&"furniture_surface", &"mesa_reuniones")
	await _assert_valid(CHAIR, Vector3(0.0, 0.75, 0.0), false, "a chair on a table top is red")
	table.free()


## A21-003: a model whose origin is a footprint corner; the footprint grows towards +x/+z.
## At the -x floor edge, probes around the origin hang past it although the whole footprint
## stands on the floor. At the +x edge, they stay on the floor while half the model is in the air.
func _test_support_follows_the_model_centre() -> void:
	var edge := FLOOR_SIZE.x * 0.5
	var inside := Vector3(-edge + 0.05, 0.0, 0.0)
	_stand_player(inside + Vector3(0.0, 0.0, 3.0))
	await _assert_valid(CORNER_ORIGIN, inside, true,
		"a corner-origin model whose footprint is on the floor is valid")
	var overhang := Vector3(edge - CHAIR_SIZE.x * 0.5, 0.0, 0.0)
	_stand_player(overhang + Vector3(0.0, 0.0, 3.0))
	await _assert_valid(CORNER_ORIGIN, overhang, false,
		"a corner-origin model with half its footprint past the edge is red")


## The user's meeting setup: looking at the table, the player drops a chair between
## themselves and the table. The chair must face the table, not the player, and the
## player can still turn it.
func _test_chair_faces_the_nearest_table() -> void:
	var table := _table(Vector3.ZERO)
	_stand_player(Vector3(0.0, 0.0, 4.0))
	_player.global_rotation.y = 0.0
	var seat := Vector3(0.0, 0.0, 1.1)
	await _preview(CHAIR, seat)
	_check(_placement.valid, "a chair beside the table is valid")
	_check_yaw(PI, "a chair dropped in front of the table faces it")
	_placement.rotate_preview(1)
	await _settle()
	_placement._physics_process(0.0)
	_check_yaw(PI * 1.5, "the player can still turn the chair by a quarter")
	_placement.cancel()
	# Beside the table's short end, the chair turns towards that end.
	await _preview(CHAIR, Vector3(1.4, 0.0, 0.0))
	_check_yaw(-PI * 0.5, "a chair at the table's end faces the end")
	_placement.cancel()
	table.free()


func _test_chair_far_from_a_table_follows_the_view() -> void:
	var table := _table(Vector3.ZERO)
	_stand_player(Vector3(0.0, 0.0, 7.0))
	_player.global_rotation.y = 0.0
	await _preview(CHAIR, Vector3(0.0, 0.0, 4.0))
	_check_yaw(0.0, "a chair far from any table keeps the player's view yaw")
	_placement.cancel()
	table.free()


func _test_chair_ignores_a_table_on_another_floor() -> void:
	var table := _table(Vector3(0.0, -3.0, 0.0))
	_stand_player(Vector3(0.0, 0.0, 4.0))
	_player.global_rotation.y = 0.0
	await _preview(CHAIR, Vector3(0.0, 0.0, 1.1))
	_check_yaw(0.0, "a table on the floor below does not turn the chair")
	_placement.cancel()
	table.free()


## A placed meeting table as the map mounts it: a body tagged with its product id.
func _table(at: Vector3) -> StaticBody3D:
	var table := _box_body(TABLE_SIZE, at + Vector3.UP * TABLE_SIZE.y * 0.5)
	table.set_meta(&"furniture_surface", &"mesa_reuniones")
	return table


func _preview(product: StringName, floor_point: Vector3) -> void:
	_placement.start(1, product)
	_aim_at(floor_point)
	await _settle()
	_placement._physics_process(0.0)


func _check_yaw(expected: float, label: String) -> void:
	var yaw: float = _placement.preview.global_rotation.y
	_check(is_zero_approx(angle_difference(yaw, expected)),
		"%s (yaw %.2f, expected %.2f)" % [label, yaw, expected])


func _assert_valid(product: StringName, floor_point: Vector3, expected: bool, label: String) -> void:
	_placement.start(1, product)
	_aim_at(floor_point)
	await _settle()
	_placement._physics_process(0.0)
	_check(_placement.valid == expected, "%s (valid=%s)" % [label, _placement.valid])
	_placement.cancel()


func _build_world() -> void:
	_world = Node3D.new()
	_world.set_script(_stub_map_script())
	root.add_child(_world)
	var ground := _box_body(FLOOR_SIZE, Vector3(0.0, -FLOOR_SIZE.y * 0.5, 0.0))
	ground.name = "Floor"
	_player = _capsule_body(CharacterBody3D.new(), Vector3.ZERO) as CharacterBody3D
	_player.name = "Player"
	_camera = Camera3D.new()
	_player.add_child(_camera)
	_camera.position = Vector3.UP * EYE_HEIGHT
	_placement = PlacementScript.new()
	_world.add_child(_placement)
	_placement.setup(_world, _player, _camera)


func _stand_player(at: Vector3) -> void:
	_player.global_position = at


func _aim_at(point: Vector3) -> void:
	_camera.look_at(point, Vector3.UP)


func _capsule_body(body: PhysicsBody3D, at: Vector3) -> PhysicsBody3D:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = CAPSULE_RADIUS
	capsule.height = CAPSULE_HEIGHT
	shape.shape = capsule
	shape.position = Vector3.UP * CAPSULE_HEIGHT * 0.5
	body.add_child(shape)
	_world.add_child(body)
	body.global_position = at
	return body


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


## The placement only needs these map methods; every spot counts as indoors here.
func _stub_map_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = """extends Node3D

const CHAIR_SIZE := Vector3(%s, %s, %s)


func make_furniture(parent: Node3D, product: StringName, at: Vector3, _preview := false) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.position = at
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = CHAIR_SIZE
	mesh.mesh = box
	mesh.position = Vector3(0.0, CHAIR_SIZE.y * 0.5, 0.0)
	if product == &"corner_origin":
		mesh.position += Vector3(CHAIR_SIZE.x * 0.5, 0.0, CHAIR_SIZE.z * 0.5)
	holder.add_child(mesh)
	return holder


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inverse := node.global_transform.affine_inverse()
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var piece := inverse * mesh.global_transform * mesh.get_aabb()
		box = piece if first else box.merge(piece)
		first = false
	return box


func bounds_excluding(node: Node3D, _prefixes: Array[String]) -> AABB:
	return _bounds(node)


func set_screen_mounted(_model: Node3D, _wall: bool) -> void:
	pass


func encloses_furniture(_pose: Transform3D, _bounds_box: AABB) -> bool:
	return true
""" % [CHAIR_SIZE.x, CHAIR_SIZE.y, CHAIR_SIZE.z]
	script.reload()
	return script


func _settle() -> void:
	for frame in SETTLE_FRAMES:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", label)
