extends SceneTree
## The ears hide under hair that covers them and stay whole otherwise.
## Female bob (1), long (2) and double buns (5) cover the ears: the ears are
## pressed flat under the hair (standing, they showed through it like
## headphones; dropped, they left a hole beside the cheek). The
## ponytail (4) and the braids (6) hang behind, so with them, with no hair and
## with every male hair the ears stay whole (dropping them opened holes).
## Over hidden ears the glasses' temples run under the hair: on top of it they
## stuck out past its sides.
## godot --headless --path . -s res://game/world/characters/mannequins/tests/test_mannequin_ears.gd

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
		for hair: int in Avatar.options(sex, "hair"):
			var look := Avatar.normalize({"sex": sex})
			look["hair"] = hair
			look["glasses"] = 1 + hair % 3
			var avatar := Avatar.new()
			root.add_child(avatar)
			avatar.build(look)
			var ears := _ear_reach(avatar)
			var hidden: bool = Avatar.hair_hides_ears(sex, hair)
			_check(hidden == (sex == "female" and hair in [1, 2, 5]),
				"%s hair %d: the rule hides the ears only under bob, long hair and buns" % [sex, hair])
			if hidden:
				# The ear's root just inside EAR_SIDE poked through the strands as specks.
				var widest := _band_width(avatar)
				_check(widest <= Avatar.EAR_TUCK + 0.0001,
					"%s hair %d: nothing stands out at the ears (%.4f)" % [sex, hair, widest])
				_check(_pressed_ear_faces(avatar) > 0,
					"%s hair %d: the ears lie flat, so no hole opens by the cheek" % [sex, hair])
				# Fitted over the hidden ears, the hair bulged out like headphones.
				var side := _hair_side(avatar)
				_check(side < MAX_HAIR_SIDE, "%s hair %d: the hair lies flat over the ears (%.3f)" % [sex, hair, side])
				var temple := _temple_side(avatar)
				_check(temple < MAX_TEMPLE_SIDE, "%s hair %d: the temples run under the hair (%.3f)" % [sex, hair, temple])
			else:
				_check(_temple_side(avatar) > Avatar.TEMPLE_SIDE, "%s hair %d: the temples reach the ears" % [sex, hair])
				_check(ears["faces"] > 0, "%s hair %d: the ears are drawn" % [sex, hair])
				_check(float(ears["reach"]) > Avatar.EAR_SIDE + 0.01,
					"%s hair %d: the ears are not squashed (reach %.3f)" % [sex, hair, ears["reach"]])
			avatar.free()
	if _failures > 0:
		quit(1)
		return
	print("PASS test_mannequin_ears")
	quit(0)


## The hair's widest point beside the head at ear height (body space).
const MAX_HAIR_SIDE := 0.155
func _hair_side(avatar: Node3D) -> float:
	var body := avatar.get("_body") as MeshInstance3D
	var crown := (avatar.get("_body_mesh") as Mesh).get_aabb().end.y
	var hair := (avatar.get("_equipped") as Dictionary)["hair"] as MeshInstance3D
	var to_body := body.global_transform.affine_inverse() * hair.global_transform
	var widest := 0.0
	for vertex in hair.mesh.get_faces():
		var point := to_body * vertex
		if point.y > crown - Avatar.EAR_BAND.y and point.y < crown - Avatar.EAR_BAND.x and absf(point.z) < 0.03:
			widest = maxf(widest, absf(point.x))
	return widest


## The glasses' widest point behind the tuck, where the hair covers the head.
const MAX_TEMPLE_SIDE := 0.135
func _temple_side(avatar: Node3D) -> float:
	var body := avatar.get("_body") as MeshInstance3D
	var glasses := (avatar.get("_equipped") as Dictionary)["glasses"] as MeshInstance3D
	var to_body := body.global_transform.affine_inverse() * glasses.global_transform
	var widest := 0.0
	for vertex in glasses.mesh.get_faces():
		var point := to_body * vertex
		if point.z < Avatar.TEMPLE_TUCK:
			widest = maxf(widest, absf(point.x))
	return widest


## The widest drawn body vertex in the ear band.
func _band_width(avatar: Node3D) -> float:
	var arrays := (avatar.get("_body") as MeshInstance3D).mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var crown := (avatar.get("_body_mesh") as ArrayMesh).get_aabb().end.y
	var widest := 0.0
	for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
		var point := vertices[index]
		if point.y > crown - Avatar.EAR_BAND.y and point.y < crown - Avatar.EAR_BAND.x:
			widest = maxf(widest, absf(point.x))
	return widest


## Drawn body faces with a corner laid at EAR_TUCK, where hidden ears are pressed.
func _pressed_ear_faces(avatar: Node3D) -> int:
	var arrays := (avatar.get("_body") as MeshInstance3D).mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := 0
	for offset in range(0, indices.size(), 3):
		for k in 3:
			if absf(absf(vertices[indices[offset + k]].x) - Avatar.EAR_TUCK) < 0.00001:
				faces += 1
				break
	return faces


## Body faces wholly in the ear band, and how far out the drawn ears reach.
func _ear_reach(avatar: Node3D) -> Dictionary:
	var body := avatar.get("_body") as MeshInstance3D
	var source := avatar.get("_body_mesh") as ArrayMesh
	var crown := source.get_aabb().end.y
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := 0
	var reach := 0.0
	for offset in range(0, indices.size(), 3):
		var inside := true
		for k in 3:
			var point := vertices[indices[offset + k]]
			if point.y > crown - Avatar.EAR_BAND.y and point.y < crown - Avatar.EAR_BAND.x \
					and absf(point.x) > Avatar.EAR_SIDE:
				reach = maxf(reach, absf(point.x))
			else:
				inside = false
		if inside:
			faces += 1
	return {"faces": faces, "reach": reach}
