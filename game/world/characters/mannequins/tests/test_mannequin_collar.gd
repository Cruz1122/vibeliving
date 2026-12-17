extends SceneTree
## The hoodie's neckline is drawn in to the neck, and the neck inside it stays
## drawn on every build: the neckline's height was set on the garment only when
## its mesh was first fitted, so an avatar rebuilt from the cache (every change
## in the creator) hid the neck inside the neckline and left dark gaps there.
## No neckline face keeps a corner inside the neck: the sunken lining cut through
## the skin as dark tips. Under every top, each neck face that reaches into the
## neckline stays drawn: cut jagged, the neck's notches showed the dark inside.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_collar.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	var drawn: Array[int] = []
	for build in 2:
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.build(Avatar.normalize({"sex": "male"}))
		var top := (avatar.get("_equipped") as Dictionary)["top"] as MeshInstance3D
		_check(String(top.get_meta(&"source_path", "")).contains("hoodie"), "the male default top is the hoodie")
		_check(top.has_meta(&"collar_y"), "build %d: the hoodie knows its neckline's height" % build)
		var body := avatar.get("_body") as MeshInstance3D
		var sunk := _sunk_corners(avatar, top, body)
		_check(sunk == 0, "build %d: %d neckline corners sink into the neck" % [build, sunk])
		drawn.append((body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
		avatar.free()
	_check(drawn[0] == drawn[1], "a rebuilt avatar draws the same neck (%d vs %d indices)" % [drawn[0], drawn[1]])
	for sex: String in ["male", "female"]:
		var avatar := Avatar.new()
		root.add_child(avatar)
		avatar.build(Avatar.normalize({"sex": sex}))
		var missing := _missing_neck(avatar)
		_check(missing == 0, "%s: %d neck faces reaching the neckline are cut away" % [sex, missing])
		avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_collar")
	quit(0)


## Drawn corners of the hoodie's neckline band that lie inside the neck.
func _sunk_corners(avatar: Node3D, top: MeshInstance3D, body: MeshInstance3D) -> int:
	var neck := (avatar.get("_body_mesh") as ArrayMesh).generate_triangle_mesh()
	var to_body := body.global_transform.affine_inverse() * top.global_transform
	var band := float(top.get_meta(&"collar_y", INF))
	var sunk := 0
	for vertex: Vector3 in top.mesh.get_faces():
		var point := to_body * vertex
		var out := Vector2(point.x, point.z)
		if point.y <= band or out.length() > Avatar.COLLAR_REACH or out.length() < 0.001:
			continue
		var hit := neck.intersect_ray(Vector3(0.0, point.y, 0.0), Vector3(point.x, 0.0, point.z).normalized())
		if not hit.is_empty() and out.length() < Vector2(hit["position"].x, hit["position"].z).length():
			sunk += 1
	return sunk


## Source neck faces within the neckline's reach, with a corner above it, that
## the drawn body leaves out.
func _missing_neck(avatar: Node3D) -> int:
	var top := (avatar.get("_equipped") as Dictionary)["top"] as MeshInstance3D
	if not top.has_meta(&"collar_y"):
		return -1
	var band := float(top.get_meta(&"collar_y"))
	var source := (avatar.get("_body_mesh") as ArrayMesh).surface_get_arrays(0)
	var vertices: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var drawn := {}
	var shown: PackedInt32Array = (avatar.get("_body") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	for offset in range(0, shown.size(), 3):
		drawn[Vector3i(shown[offset], shown[offset + 1], shown[offset + 2])] = true
	var missing := 0
	for offset in range(0, indices.size(), 3):
		var inside := true
		var reaches := false
		for k in 3:
			var point := vertices[indices[offset + k]]
			inside = inside and Vector2(point.x, point.z).length() < Avatar.COLLAR_REACH
			reaches = reaches or point.y > band
		if inside and reaches and not drawn.has(Vector3i(indices[offset], indices[offset + 1], indices[offset + 2])):
			missing += 1
	return missing
