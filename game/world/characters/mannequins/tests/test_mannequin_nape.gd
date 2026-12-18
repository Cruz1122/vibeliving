extends SceneTree
## The male hair lies on the back of the head: the mullet's back stood off the
## nape and a strand hung 1.5 cm lower on one side, dangling like a loose tail, and
## a corner of the head beside its edge rose over the hair in a skin-coloured tick.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_nape.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

## The back's lowest reach, column by column, matches its mirror's.
const TAIL_UNEVEN_MAX := 0.006
const TAIL_COLUMN := 0.01
## Only the ends that hang below the back of the skull.
const TAIL_FROM := 0.12
## Below the crown's volume the back lies at most this far off the skin.
const NAPE_GAP_MAX := 0.010
const NAPE_BELOW_CROWN := 0.10
## Bare skin this close to the hair stays below it.
const BESIDE := 0.005
const BELOW_HAIR := 0.001

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for id: int in Avatar.HAIR["male"]:
		var avatar := Avatar.new()
		root.add_child(avatar)
		var look := Avatar.normalize({"sex": "male"})
		look["hair"] = id
		avatar.build(look)
		var crown := (avatar.get("_body_mesh") as Mesh).get_aabb().end.y
		var points := _hair_points(avatar)
		_check_even_tail(id, points, crown)
		_check_nape(id, avatar, crown)
		_check_skin_beside(id, avatar, points, crown)
		avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_nape")
	quit(0)


func _check_even_tail(id: int, points: PackedVector3Array, crown: float) -> void:
	var lowest := {}
	for point in points:
		if point.z < -0.02:
			var column := roundi(point.x / TAIL_COLUMN)
			lowest[column] = maxf(float(lowest.get(column, 0.0)), crown - point.y)
	for column: int in lowest:
		var mirror := float(lowest.get(-column, 0.0))
		var own := float(lowest[column])
		if own > TAIL_FROM and own - mirror > TAIL_UNEVEN_MAX:
			_check(false, "hair %d: at x %.2f the back reaches %.3f below the crown, %.3f past its mirror" % [id, column * TAIL_COLUMN, own, own - mirror])


## Seen from straight behind, the hair's inner side below the crown's volume.
func _check_nape(id: int, avatar: Node3D, crown: float) -> void:
	var skin := (avatar.get("_body") as MeshInstance3D).mesh.generate_triangle_mesh()
	var strands := _strands(avatar)
	var x := -0.06
	while x <= 0.061:
		var y := crown - NAPE_BELOW_CROWN
		while y > crown - 0.26:
			var back := skin.intersect_ray(Vector3(x, y, -0.5), Vector3.BACK)
			if not back.is_empty():
				var on_skin: Vector3 = back["position"]
				var inner := strands.intersect_ray(on_skin + Vector3(0, 0, -0.0001), Vector3.FORWARD)
				if not inner.is_empty():
					var gap := on_skin.z - (inner["position"] as Vector3).z
					_check(gap <= NAPE_GAP_MAX, "hair %d: %.3f off the nape at x %.2f, %.2f below the crown" % [id, gap, x, crown - y])
			y -= 0.01
		x += 0.02


## A drawn head vertex bare of hair but close beside it is no farther out from the
## head's centre than that hair.
func _check_skin_beside(id: int, avatar: Node3D, points: PackedVector3Array, crown: float) -> void:
	var body := avatar.get("_body") as MeshInstance3D
	var strands := _strands(avatar)
	var center := Vector3(0, crown - 0.13, -0.008)
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var drawn := {}
	for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		drawn[index] = true
	for index: int in drawn:
		var point := vertices[index]
		if point.y < crown - 0.34 or not strands.intersect_ray(point, (point - center).normalized()).is_empty():
			continue
		for hair in points:
			if hair.distance_to(point) < BESIDE and point.distance_to(center) > hair.distance_to(center) - BELOW_HAIR:
				_check(false, "hair %d: the head at %s rises past the hair's edge at %s" % [id, point, hair])
				break


func _hair_points(avatar: Node3D) -> PackedVector3Array:
	var hair := avatar.find_children("hair_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var to_body := _relative(avatar.get("_body") as Node3D, avatar).affine_inverse() * _relative(hair, avatar)
	var points := PackedVector3Array()
	for surface in hair.mesh.get_surface_count():
		for vertex: Vector3 in hair.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			points.append(to_body * vertex)
	return points


func _strands(avatar: Node3D) -> TriangleMesh:
	var hair := avatar.find_children("hair_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var to_body := _relative(avatar.get("_body") as Node3D, avatar).affine_inverse() * _relative(hair, avatar)
	var faces := hair.mesh.get_faces()
	for i in faces.size():
		faces[i] = to_body * faces[i]
	var strands := TriangleMesh.new()
	strands.create_from_faces(faces)
	return strands


static func _relative(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while node != ancestor:
		xf = node.transform * xf
		node = node.get_parent() as Node3D
	return xf
