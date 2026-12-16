extends SceneTree
## The mannequin's face pieces, for every emotion and every single piece:
## - every piece sits on the skin: it neither floats off nor sinks in;
## - with glasses the brows sit above the frame (it used to hide them), also
##   when the glasses change after the face was built.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_face_fit.gd

const Avatar := preload("res://game/world/characters/mannequins/mannequin_avatar.gd")
const Face := preload("res://game/world/characters/mannequins/mannequin_face.gd")

const SINK_LIMIT := -0.003
const FLOAT_LIMIT := 0.010

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _run() -> void:
	for sex: String in ["male", "female"]:
		for glasses: int in [0, 1, 2, 3]:
			var look := Avatar.normalize({"sex": sex})
			look["glasses"] = glasses
			var avatar := Avatar.new()
			root.add_child(avatar)
			avatar.build(look)
			for emotion: String in Face.emotion_ids():
				avatar.set_face(Face.emotion(emotion))
				_check_face(avatar, "%s glasses %d %s" % [sex, glasses, emotion], glasses != 0)
			# Every single piece too: some (uniceja, conejo...) are in no emotion.
			for part: String in ["brows", "eyes", "mouth"]:
				for id: String in {"brows": Face.BROWS, "eyes": Face.EYES, "mouth": Face.MOUTHS}[part]:
					var parts := {"brows": "neutral", "eyes": "punto", "mouth": "meh"}
					parts[part] = id
					avatar.set_face(parts)
					_check_face(avatar, "%s glasses %d %s %s" % [sex, glasses, part, id], glasses != 0)
			avatar.free()
		# Glasses put on after the face was built (the wardrobe) lift the brows too.
		var later := Avatar.new()
		root.add_child(later)
		var bare := Avatar.normalize({"sex": sex})
		bare["glasses"] = 0
		later.build(bare)
		var with_glasses := bare.duplicate(true)
		with_glasses["glasses"] = 1
		later.dress(with_glasses)
		_check_face(later, "%s glasses put on later" % sex, true)
		later.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_face_fit")
	quit(0)


func _check_face(avatar: Node3D, label: String, has_glasses: bool) -> void:
	var skeleton := avatar.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var face := skeleton.get_node_or_null(^"Face") as BoneAttachment3D
	_check(face != null and face.bone_name == "head", "%s: the face hangs from the head bone" % label)
	if face == null:
		return
	var body := avatar.get("_body") as MeshInstance3D
	var skin := TriangleMesh.new()
	skin.create_from_faces(body.mesh.get_faces())
	var crown := body.mesh.get_aabb().end.y
	var center := Vector3(0.0, crown - 0.13, -0.008)
	var to_body := body.global_transform.affine_inverse()
	var frame_top := -INF
	if has_glasses:
		var glasses := avatar.find_children("glasses_*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		frame_top = (to_body * glasses.global_transform * glasses.mesh.get_aabb()).end.y
	var count := 0
	for mesh: MeshInstance3D in face.find_children("Face*", "MeshInstance3D", true, false):
		count += 1
		var xf := to_body * mesh.global_transform
		var box := xf * mesh.mesh.get_aabb()
		# Mean gap of the piece's vertices to the skin, along the head's radius (the
		# middle of a curved stroke's box lies inside the head, its vertices do not).
		var gaps := 0.0
		var hits := 0
		for vertex: Vector3 in mesh.mesh.get_faces():
			var point := xf * vertex
			var radial := (point - center).normalized()
			var hit := skin.intersect_ray(center + radial * 0.5, -radial)
			if not hit.is_empty():
				gaps += (point - (hit["position"] as Vector3)).dot(radial)
				hits += 1
		_check(hits > 0, "%s: %s lies over the head" % [label, mesh.name])
		if hits > 0:
			var gap := gaps / hits
			_check(gap >= SINK_LIMIT and gap <= FLOAT_LIMIT,
				"%s: %s sits on the skin (%.1f mm)" % [label, mesh.name, gap * 1000.0])
		if has_glasses and String(mesh.name).begins_with("FaceBrow"):
			_check(box.position.y >= frame_top,
				"%s: %s is above the glasses frame (%.3f < %.3f)" % [label, mesh.name, box.position.y, frame_top])
	# Two brows (or one unibrow), two eyes and a mouth.
	var expected := 4 if (avatar.get_face().get("brows", "") == "uniceja") else 5
	_check(count >= expected, "%s: eyes, brows and mouth are drawn (%d pieces)" % [label, count])
