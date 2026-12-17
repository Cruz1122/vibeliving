extends SceneTree
## Long sleeves end at the wrist, so the whole hand shows under the cuff
## (they were modeled down to the knuckles and left a stub of hand).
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
		avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_cuffs")
	quit(0)
