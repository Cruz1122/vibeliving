extends SceneTree
## Long sleeves end at the wrist, so the whole hand shows under the cuff
## (they were modeled down to the knuckles and left a stub of hand), and they end
## there all around the forearm (the inner side rose up the arm and showed skin).
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_cuffs.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for spec: Array in [["male", 3], ["male", 4], ["male", 5], ["male", 6], ["male", 7], ["female", 2], ["female", 7]]:
		var avatar := Avatar.new()
		root.add_child(avatar)
		var look := Avatar.normalize({"sex": spec[0], "top": spec[1]})
		avatar.build(look)
		_check(Avatar.wears_long_sleeves(look), "%s top %d has long sleeves" % spec)
		var skeleton: Skeleton3D = avatar.find_children("*", "Skeleton3D", true, false)[0]
		var wrist := -INF
		for bone in skeleton.get_bone_count():
			if skeleton.get_bone_name(bone).begins_with("hand"):
				wrist = maxf(wrist, skeleton.get_bone_global_rest(bone).origin.y)
		var top: MeshInstance3D = avatar.find_children("top_*", "MeshInstance3D", true, false)[0]
		var cuff := INF
		for surface in top.mesh.get_surface_count():
			var arrays := top.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			if bones.is_empty():
				continue
			var per := bones.size() / vertices.size()
			for v in vertices.size():
				var arm := 0.0
				var hand := 0.0
				for k in per:
					var name := String(top.skin.get_bind_name(bones[v * per + k]))
					if name.begins_with("forearm") or name.begins_with("hand"):
						arm += weights[v * per + k]
					if name.begins_with("hand"):
						hand += weights[v * per + k]
				if arm > 0.5:
					var y := (top.transform * vertices[v]).y
					cuff = minf(cuff, y)
					if y < wrist + 0.1:
						_check(hand < 0.001, "%s top %d: the cuff follows the forearm, not the hand" % spec)
		_check(cuff >= wrist, "%s top %d: the sleeve ends at the wrist (%.3f vs %.3f)" % [spec[0], spec[1], cuff, wrist])
		var rim := _cuff_rim(top, wrist)
		_check(rim.size() >= 8, "%s top %d: the cuff's edge is found (%d points)" % [spec[0], spec[1], rim.size()])
		for point in rim:
			_check(point.y - wrist < CUFF_LEVEL, "%s top %d: the cuff ends level at the wrist, also facing the body (%.3f m up at x %.3f z %.3f)" \
				% [spec[0], spec[1], point.y - wrist, point.x, point.z])
		# The arm under the sleeve is hidden: it poked through the sleeve's inner side.
		var body := avatar.get("_body") as MeshInstance3D
		var crown := (avatar.get("_body_mesh") as Mesh).get_aabb().end.y
		var arrays := body.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var shown: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var arm_faces := 0
		for offset in range(0, shown.size(), 3):
			var arm := true
			for k in 3:
				var point := points[shown[offset + k]]
				arm = arm and absf(point.x) > Avatar.ARM_SIDE and point.y > wrist + Avatar.ARM_HIDE_ABOVE_WRIST + 0.01 \
					and point.y < crown - Avatar.ARM_HIDE_BELOW_CROWN
			if arm:
				arm_faces += 1
		_check(arm_faces == 0, "%s top %d: no arm skin is drawn under the sleeve (%d faces)" % [spec[0], spec[1], arm_faces])
		_check_cuff_band(top, spec)
		_check(_across_elbow(skeleton, top) == 0, "%s top %d: no stiff triangle spans the elbow (it opened the sleeve's seam)" % spec)
		var stretch := _worst_stretch(skeleton, top)
		_check(stretch < 0.12, "%s top %d: no cloth stretches into shards with the elbows bent (%.2f m)" % [spec[0], spec[1], stretch])
		avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_cuffs")
	quit(0)


## Sleeve triangles that reach from above the elbow's bend to below it.
static func _across_elbow(skeleton: Skeleton3D, top: MeshInstance3D) -> int:
	var elbow := skeleton.get_bone_global_rest(skeleton.find_bone("forearm.L")).origin.y
	var found := 0
	for surface in top.mesh.get_surface_count():
		var arrays := top.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per := bones.size() / vertices.size()
		for i in range(0, indices.size(), 3):
			var low := INF
			var high := -INF
			var forearm := 0.0
			for k in 3:
				var v := indices[i + k]
				var y := (top.transform * vertices[v]).y
				low = minf(low, y)
				high = maxf(high, y)
				for j in per:
					if String(top.skin.get_bind_name(bones[v * per + j])).begins_with("forearm"):
						forearm += weights[v * per + j]
			if forearm > 0.5 and low < elbow - Avatar.ELBOW_BEND - 0.002 and high > elbow + Avatar.ELBOW_BEND + 0.002:
				found += 1
	return found


## How much the longest edge of the top grows (m) with the arms on a keyboard.
static func _worst_stretch(skeleton: Skeleton3D, top: MeshInstance3D) -> float:
	for side: String in ["L", "R"]:
		for turn: Array in [["upper_arm.", -30.0], ["forearm.", -80.0]]:
			var bone := skeleton.find_bone(turn[0] + side)
			var up := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(bone, up.inverse() * Quaternion(Vector3.RIGHT, deg_to_rad(turn[1])) * up * skeleton.get_bone_pose_rotation(bone))
	var moves: Array[Transform3D] = []
	for i in top.skin.get_bind_count():
		moves.append(skeleton.get_bone_global_pose(skeleton.find_bone(top.skin.get_bind_name(i))) * top.skin.get_bind_pose(i))
	var worst := 0.0
	for surface in top.mesh.get_surface_count():
		var arrays := top.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per := bones.size() / vertices.size()
		var posed := PackedVector3Array()
		for v in vertices.size():
			var point := Vector3.ZERO
			for k in per:
				point += (moves[bones[v * per + k]] * vertices[v]) * weights[v * per + k]
			posed.append(point)
		for i in range(0, indices.size(), 3):
			for k in 3:
				var a := indices[i + k]
				var b := indices[i + (k + 1) % 3]
				worst = maxf(worst, posed[a].distance_to(posed[b]) - vertices[a].distance_to(vertices[b]))
	return worst


## Highest an open edge of the sleeve may end over the wrist: no higher than the top of
## the sewn band, which covers it (_check_cuff_band holds the visible rim level).
const CUFF_LEVEL := 0.041


## The sleeves' open edge near the wrist: points on edges of a single triangle that
## follow the forearm (the hem's points, which follow the body, are left out).
func _cuff_rim(top: MeshInstance3D, wrist: float) -> Array[Vector3]:
	var rim: Array[Vector3] = []
	for surface in top.mesh.get_surface_count():
		var arrays := top.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if bones.is_empty():
			continue
		var per := bones.size() / vertices.size()
		var key := func(i: int) -> Vector3i: return Vector3i((vertices[i] * 10000.0).round())
		var uses := {}
		for offset in range(0, indices.size(), 3):
			for k in 3:
				var edge := [key.call(indices[offset + k]), key.call(indices[offset + (k + 1) % 3])]
				edge.sort()
				uses[edge] = int(uses.get(edge, 0)) + 1
		for offset in range(0, indices.size(), 3):
			for k in 3:
				var ends := [indices[offset + k], indices[offset + (k + 1) % 3]]
				var edge := [key.call(ends[0]), key.call(ends[1])]
				edge.sort()
				if uses[edge] != 1:
					continue
				for v: int in ends:
					var arm := 0.0
					for j in per:
						var name := String(top.skin.get_bind_name(bones[v * per + j]))
						if name.begins_with("forearm") or name.begins_with("hand"):
							arm += weights[v * per + j]
					var point := top.transform * vertices[v]
					if arm > 0.5 and point.y < wrist + 0.1:
						rim.append(point)
	return rim


## The end of each sleeve is one closed, even band: the modeled pleat left a fold and
## gaps at the rim, different on each arm. Its lowest points make a full, level ring
## whose distance to the middle never jumps.
func _check_cuff_band(top: MeshInstance3D, spec: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var arm := PackedVector3Array()
		var low := INF
		for surface in top.mesh.get_surface_count():
			var arrays := top.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / vertices.size()
			for v in vertices.size():
				var share := 0.0
				for k in per:
					if String(top.skin.get_bind_name(bones[v * per + k])).begins_with("forearm"):
						share += weights[v * per + k]
				var point := top.transform * vertices[v]
				if share > 0.5 and point.x * side > 0.0:
					arm.append(point)
					low = minf(low, point.y)
		var ring: Array[Vector3] = []
		var center := Vector3.ZERO
		for point in arm:
			if point.y < low + 0.0005:
				ring.append(point)
				center += point
		_check(ring.size() == Avatar.CUFF_BAND_SIDES, "%s top %d: the cuff ends on one level ring (%d points)" % [spec[0], spec[1], ring.size()])
		center /= ring.size()
		ring.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return atan2(a.z - center.z, a.x - center.x) < atan2(b.z - center.z, b.x - center.x))
		var step := 0.0
		for i in ring.size():
			step = maxf(step, absf(ring[i].distance_to(center) - ring[(i + 1) % ring.size()].distance_to(center)))
		_check(step < 0.004, "%s top %d: no tab sticks out of the cuff (%.4f)" % [spec[0], spec[1], step])
