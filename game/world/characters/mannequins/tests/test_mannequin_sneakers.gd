extends SceneTree
## Both sneakers are the same shoe, mirrored, and their rubber meets the canvas in
## a level line: the imported pair had two different shoes and a jagged line of grey
## teeth where the sole met the canvas. Each shoe follows its own foot, the canvas
## keeps the material the cinematics tint, and no bare foot shows under them.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_sneakers.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const SneakerMesh := preload("res://game/world/characters/mannequins/sneaker_mesh.gd")

const SNEAKERS := 1
const MIRROR_TOLERANCE := 0.0005
const LINE_TOLERANCE := 0.0005
## Lowest drawn skin with bare legs (skirt): only the ankle, going into the shoe.
const LOWEST_SKIN := 0.10

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for sex: String in ["male", "female"]:
		var avatar := Avatar.new()
		root.add_child(avatar)
		var look := Avatar.normalize({"sex": sex})
		look["shoes"] = SNEAKERS
		if sex == "female":
			look["bottom"] = 9
		avatar.build(look)
		var shoes := avatar.find_children("shoes_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_check_mirrored(sex, shoes.mesh)
		_check_sole_line(sex, shoes.mesh)
		_check_bones(sex, shoes)
		_check(String(shoes.mesh.surface_get_material(0).resource_name).begins_with("Lona"),
			"%s: the canvas comes first, with the material the cinematics tint" % sex)
		if sex == "female":
			_check_feet_covered(avatar)
		avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_sneakers")
	quit(0)


## Every corner of the left shoe has its mirror image on the right one, and back.
func _check_mirrored(sex: String, mesh: Mesh) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for surface in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if point.x > 0.0:
				left.append(point)
			else:
				right.append(point)
	for pair in [[left, right], [right, left]]:
		for point: Vector3 in pair[0]:
			var mirrored := Vector3(-point.x, point.y, point.z)
			var nearest := INF
			for other: Vector3 in pair[1]:
				nearest = minf(nearest, other.distance_to(mirrored))
			if nearest > MIRROR_TOLERANCE:
				_check(false, "%s: %s has no mirror image on the other shoe" % [sex, point])
				return


## The rubber stays below the sole's lip and the canvas above it, all around.
func _check_sole_line(sex: String, mesh: Mesh) -> void:
	var lip := SneakerMesh.SOLE_TOP + 0.003
	var rubber_top := -INF
	for point: Vector3 in mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]:
		rubber_top = maxf(rubber_top, point.y)
	var canvas_bottom := INF
	for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		canvas_bottom = minf(canvas_bottom, point.y)
	_check(absf(rubber_top - lip) < LINE_TOLERANCE, "%s: the rubber reaches %.3f, not the lip at %.3f" % [sex, rubber_top, lip])
	_check(absf(canvas_bottom - lip) < LINE_TOLERANCE, "%s: the canvas starts at %.3f, not the lip at %.3f" % [sex, canvas_bottom, lip])


## Each shoe follows only its own foot's bone.
func _check_bones(sex: String, shoes: MeshInstance3D) -> void:
	for surface in shoes.mesh.get_surface_count():
		var arrays := shoes.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per := bones.size() / points.size()
		for i in points.size():
			var foot := "foot.L" if points[i].x > 0.0 else "foot.R"
			var bind := String(shoes.skin.get_bind_name(bones[i * per]))
			if bind != foot or not is_equal_approx(weights[i * per], 1.0):
				_check(false, "%s: %s follows %s, not %s alone" % [sex, points[i], bind, foot])
				return


## With bare legs, no skin below the ankle is drawn: the shoes hide the whole foot.
func _check_feet_covered(avatar: Node3D) -> void:
	var body := avatar.get("_body") as MeshInstance3D
	var to_rig := _relative(avatar.get("_skeleton") as Node3D, avatar).affine_inverse() * _relative(body, avatar)
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var lowest := INF
	for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		lowest = minf(lowest, (to_rig * points[index]).y)
	_check(lowest >= LOWEST_SKIN, "female: skin drawn down to %.3f, inside the shoes" % lowest)


static func _relative(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while node != ancestor:
		xf = node.transform * xf
		node = node.get_parent() as Node3D
	return xf
