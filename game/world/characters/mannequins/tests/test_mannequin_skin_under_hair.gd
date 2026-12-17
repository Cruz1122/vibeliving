extends SceneTree
## No drawn skin touches or crosses the hair: under the long hair and the buns a
## point of the cheek below the ear lay on the strands, and the hair's edge showed
## a skin-coloured notch there.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_skin_under_hair.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for sex: String in ["male", "female"]:
		for id: int in Avatar.HAIR[sex]:
			var avatar := Avatar.new()
			root.add_child(avatar)
			var look := Avatar.normalize({"sex": sex})
			look["hair"] = id
			avatar.build(look)
			for point in _touching(avatar):
				_check(false, "%s hair %d: skin at %s touches or crosses the hair" % [sex, id, point])
			avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_skin_under_hair")
	quit(0)


## Drawn head points closer than SKIN_TOUCHING to the hair over them, or out
## through it (body space), looked for along the line from the head's centre.
func _touching(avatar: Node3D) -> Array[Vector3]:
	var body := avatar.get("_body") as MeshInstance3D
	var hair := avatar.find_children("hair_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var to_body := _relative(body, avatar).affine_inverse() * _relative(hair, avatar)
	var faces := hair.mesh.get_faces()
	for i in faces.size():
		faces[i] = to_body * faces[i]
	var strands := TriangleMesh.new()
	strands.create_from_faces(faces)
	var crown := (avatar.get("_body_mesh") as Mesh).get_aabb().end.y
	var center := Vector3(0, crown - 0.13, -0.008)
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var drawn := {}
	for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		drawn[index] = true
	var found: Array[Vector3] = []
	for index: int in drawn:
		var point := vertices[index]
		if point.y < crown - 0.34:
			continue
		var radial := (point - center).normalized()
		var over := strands.intersect_ray(point, radial)
		if not over.is_empty():
			if point.distance_to(over["position"]) < Avatar.SKIN_TOUCHING:
				found.append(point)
			continue
		var under := strands.intersect_ray(point, -radial)
		if not under.is_empty() and point.distance_to(under["position"]) < 0.015:
			found.append(point)
	return found


static func _relative(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while node != ancestor:
		xf = node.transform * xf
		node = node.get_parent() as Node3D
	return xf
