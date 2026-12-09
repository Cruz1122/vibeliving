extends SceneTree
## CoplanarParts moves or shrinks only the named parts, around their own centre.
## Run: godot --headless --path . -s res://game/world/tests/test_coplanar_parts.gd

const Parts := preload("res://game/world/visuals/coplanar_parts.gd")
const ASSETS := "res://game/world/environment/playtest_assets/"

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_scale_keeps_the_centre()
	_test_position_nudge()
	_test_real_assets()
	if _failures.is_empty():
		print("[test_coplanar_parts] PASS: targeted parts move or shrink around themselves.")
		quit(0)
		return
	for failure in _failures:
		print("[test_coplanar_parts] FAIL: %s" % failure)
	quit(1)


func _test_scale_keeps_the_centre() -> void:
	var model := Node3D.new()
	root.add_child(model)
	var frame := Node3D.new()
	frame.name = "Marcos"
	model.add_child(frame)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = Vector3(2.0, 2.0, 1.0)
	mesh.position = Vector3(0.5, 0.25, 0.0)
	frame.add_child(mesh)
	var before := mesh.global_transform * mesh.get_aabb().get_center()
	Parts.apply(model, &"d2")
	_check(frame.scale.is_equal_approx(Vector3(0.999, 0.999, 1.0)),
		"the frame shrinks to 99.9%% (got %s)" % frame.scale)
	var after := mesh.global_transform * mesh.get_aabb().get_center()
	_check(before.is_equal_approx(after),
		"the frame keeps its centre (%s -> %s)" % [before, after])
	model.free()


func _test_position_nudge() -> void:
	var model := Node3D.new()
	root.add_child(model)
	var pan := Node3D.new()
	pan.name = "floor_pan"
	pan.position.y = 0.5
	model.add_child(pan)
	Parts.apply(model, &"prefab_bathroom")
	_check(is_equal_approx(pan.position.y, 0.498),
		"the bathroom pan drops 2 mm (got %.4f)" % pan.position.y)
	model.free()


func _test_real_assets() -> void:
	var d2 := (load(ASSETS + "d2.glb") as PackedScene).instantiate() as Node3D
	root.add_child(d2)
	Parts.apply(d2, &"d2")
	var frame := d2.find_child("Marcos", true, false) as Node3D
	_check(frame != null and frame.scale.is_equal_approx(Vector3(0.999, 0.999, 1.0)),
		"d2's Marcos frame is scaled")
	var door := d2.find_child("Entrada principal · Perfil horizontal", true, false) as Node3D
	_check(door != null and door.scale.x < 1.0, "d2's door profile is scaled")
	d2.free()

	var bathroom := (load(ASSETS + "prefab_bathroom.glb") as PackedScene).instantiate() as Node3D
	root.add_child(bathroom)
	var pan := bathroom.find_child("floor_pan", true, false) as Node3D
	var pan_y := pan.position.y if pan != null else 0.0
	Parts.apply(bathroom, &"prefab_bathroom")
	_check(pan != null and is_equal_approx(pan.position.y, pan_y - 0.002),
		"the bathroom pan moves down at load")
	bathroom.free()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
