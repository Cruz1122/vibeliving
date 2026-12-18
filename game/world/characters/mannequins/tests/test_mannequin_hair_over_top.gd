extends SceneTree
## Long hair lies over the top it is worn with: seen from behind, the shoulders
## of the blouse and the other tops covered the ends of the long hair, and they
## looked cut off. No end of the hair over the back may sit deeper than
## HIDDEN_MAX inside any top.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_hair_over_top.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

## Over the back, between the shoulder blades and out to the arms.
const BACK_HALF_WIDTH := 0.16
const HIDDEN_MAX := 0.045

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for hair: int in Avatar.HAIR["female"]:
		for top: int in Avatar.options("female", "top"):
			var avatar := Avatar.new()
			root.add_child(avatar)
			var look := Avatar.normalize({"sex": "female"})
			look["hair"] = hair
			look["top"] = top
			avatar.build(look)
			var deepest := _deepest_hidden(avatar)
			if OS.has_environment("HAIR_OVER_TOP_VERBOSE"):
				print("hair %d top %d: %.3f" % [hair, top, deepest])
			_check(deepest <= HIDDEN_MAX,
				"hair %d with top %d: an end sits %.3f inside the top" % [hair, top, deepest])
			avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_hair_over_top")
	quit(0)


## How far the hair's ends over the back sit inside the worn top, looked at from
## straight behind (body space).
func _deepest_hidden(avatar: Node3D) -> float:
	var body := avatar.get("_body") as MeshInstance3D
	var to_body := _relative(body, avatar).affine_inverse()
	var top := avatar.find_children("top_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var faces := top.mesh.get_faces()
	var top_to_body := to_body * _relative(top, avatar)
	for i in faces.size():
		faces[i] = top_to_body * faces[i]
	var cloth := TriangleMesh.new()
	cloth.create_from_faces(faces)
	var hair := avatar.find_children("hair_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var hair_to_body := to_body * _relative(hair, avatar)
	var crown := (avatar.get("_body_mesh") as Mesh).get_aabb().end.y
	var deepest := 0.0
	for surface in hair.mesh.get_surface_count():
		for vertex: Vector3 in hair.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point := hair_to_body * vertex
			if point.y > crown - 0.30 or point.z > 0.04 or absf(point.x) > BACK_HALF_WIDTH:
				continue
			var hit := cloth.intersect_ray(Vector3(point.x, point.y, -1.0), Vector3.BACK)
			if not hit.is_empty():
				deepest = maxf(deepest, point.z - (hit["position"] as Vector3).z)
	return deepest


static func _relative(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while node != ancestor:
		xf = node.transform * xf
		node = node.get_parent() as Node3D
	return xf
