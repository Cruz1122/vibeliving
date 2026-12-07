extends RefCounted
## Dresses an instance of R3's modular rigged characters (rigged_male.glb /
## rigged_female.glb, skeleton Rig_Humano): every outfit option is a mesh named
## <selector>_<value> (top_N, bottom_N, hair_N, glasses_N, shoes_N) and the body is
## split into skin parts named after the clothes that cover them (skin, skin_shirt,
## skin_shirt_sleeve, skin_pants, ...). Shared by the cinematics (ending_stage.gd and
## the stages that extend it) and the character creator (character_creator/), so
## both dress people exactly the same way. Static helpers only: no state but a
## material cache.
##
## Outfit keys: sex ("male"/"female"), top (1-8 male, 1-2 female), bottom (1-8
## trousers, 9-10 female skirts), hair (1-4 male, 1-2 female), glasses (0 none, 1-3),
## shoes (0 barefoot, 1 sneakers, 2 dress shoes), skin (1-5) and, optional,
## hair_color / top_color / bottom_color (a plain color instead of the print) and
## shoes_color (tint of the sneakers' canvas, SNEAKER_CANVAS by default), and
## face: {brows, eyes, mouth} piece ids (DEFAULT_FACE when missing; see put_face).

## The 5 skin tones of the rig ('Tono de piel' 1-5, linear RGB of its driver).
const SKIN_TONES: Array[Color] = [Color(0.9, 0.7, 0.55), Color(0.65, 0.425, 0.27), Color(0.4, 0.225, 0.125),
	Color(0.215, 0.103, 0.052), Color(0.082, 0.035, 0.019)]
## Default tint of the sneakers' off-white canvas (multiplies its print): dark
## slate, so the shoes never read as bare feet under warm lights.
const SNEAKER_CANVAS := Color(0.24, 0.27, 0.34)
## Default skin tone of the protagonist (the intro's).
const DEFAULT_SKIN := 3
## Face: R3's heads have a nose but no eyes, brows or mouth, so every rigged person
## wears separate low-poly pieces on the head bone (put_face). The look's "face" key
## picks one id per part; more ids can be added to FACE_PIECES (and _face_piece).
const DEFAULT_FACE := {"brows": "neutral", "eyes": "punto", "mouth": "sonrisa"}
const FACE_PIECES := {
	"brows": ["neutral"],
	"eyes": ["punto"],
	"mouth": ["sonrisa"],
}
## The protagonist's default clothes per sex (the character creator only lets the
## player pick the sex and the hair). Male: the intro's look (hoodie top 4, blue
## jeans bottom 1, rectangular glasses 1, sneakers 1, curly hair 4). Female: the
## matching default of the female rig (long-sleeved blouse top 2 tinted the hoodie's
## purple, blue jeans bottom 1, glasses 1, sneakers 1, long hair 2): the female rig
## has no hoodie, so a long-sleeved top in its color keeps the protagonist recognizable.
const DEFAULT_LOOKS := {
	"male": {"sex": "male", "top": 4, "bottom": 1, "hair": 4, "glasses": 1, "shoes": 1, "skin": DEFAULT_SKIN,
		"face": DEFAULT_FACE},
	"female": {"sex": "female", "top": 2, "bottom": 1, "hair": 2, "glasses": 1, "shoes": 1, "skin": DEFAULT_SKIN,
		"top_color": Color(0.36, 0.24, 0.55), "face": DEFAULT_FACE},
}
## Ink of the face pieces (#1F192A).
const FACE_INK := Color(0.122, 0.098, 0.165)
## Placement measured on the male head (Blender prototype faces3d.py), relative to
## the nose tip: eyes x +-0.068 / y +0.0155, brows y +0.0515, mouth y -0.0625. Other
## heads scale it by their nose-to-crown height over the male's (MALE_CROWN).
const FACE_EYE_X := 0.068
const FACE_EYE_Y := 0.0155
const FACE_BROW_Y := 0.0515
const FACE_MOUTH_Y := -0.0625
const MALE_CROWN := 0.2077
## Hair options of each rig (hair_N meshes), with the names the creator shows.
const HAIR_NAMES := {
	"male": {1: "Corto", 2: "Copete", 3: "Puntas rubias", 4: "Rizado"},
	"female": {1: "Melena", 2: "Largo"},
}

static var _skin_mats: Dictionary = {}  # tone -> StandardMaterial3D
static var _heads: Dictionary = {}  # head mesh instance id -> {tris, nose, scale}
static var _ink: StandardMaterial3D


## Default look of the protagonist for `sex` ("male" / "female").
static func default_look(sex: String) -> Dictionary:
	return (DEFAULT_LOOKS.get(sex, DEFAULT_LOOKS["male"]) as Dictionary).duplicate(true)


## Hair values the rig of `sex` offers (sorted), from HAIR_NAMES.
static func hair_options(sex: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for value: int in (HAIR_NAMES.get(sex, HAIR_NAMES["male"]) as Dictionary):
		out.append(value)
	out.sort()
	return out


## Values of `selector` (top, bottom, hair, ...) present as meshes in a rig instance.
static func options_in(holder: Node, selector: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	for node in holder.find_children(selector + "_*", "MeshInstance3D", true, false):
		var parts := String(node.name).split("_")
		if parts.size() == 2 and parts[1].is_valid_int() and not out.has(int(parts[1])):
			out.append(int(parts[1]))
	out.sort()
	return out


## Shows only the outfit's meshes of a modular rig instance and paints its skin:
## one top_N / bottom_N / hair_N / glasses_N / shoes_N each, and the skin parts whose
## covering clothes are not worn (the body's MASK modifiers in the .blend).
static func dress(holder: Node, outfit: Dictionary) -> void:
	var sex := String(outfit.get("sex", "male"))
	var top := int(outfit.get("top", 1))
	var bottom := int(outfit.get("bottom", 1))
	var shoes := int(outfit.get("shoes", 1))
	var worn := {"top": top, "bottom": bottom, "hair": int(outfit.get("hair", 1)), "glasses": int(outfit.get("glasses", 0)), "shoes": shoes}
	var masks := {
		"shirt": top > 0,
		"sleeve": (top >= 3 and top <= 7) if sex == "male" else top == 2,
		"pants": bottom > 0 and bottom <= 8,
		"skirt": bottom > 8,
		"shoes": shoes > 0,
	}
	var skin := skin_material(int(outfit.get("skin", DEFAULT_SKIN)))
	for node in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var parts := String(mesh.name).split("_")
		if parts[0] == "skin":
			var shown := true
			for i in range(1, parts.size()):
				shown = shown and not bool(masks.get(parts[i], false))
			mesh.visible = shown
			mesh.material_override = skin
		elif worn.has(parts[0]) and parts.size() == 2:
			mesh.visible = int(parts[1]) == int(worn[parts[0]])
			mesh.material_override = null
			if parts[0] == "shoes":
				if mesh.visible:
					paint_shoes(mesh, outfit.get("shoes_color", SNEAKER_CANVAS))
				continue
			var paint_key := parts[0] + "_color"
			if mesh.visible and outfit.has(paint_key):
				# A plain color instead of the print (hair, or a plain top / trousers).
				var paint := StandardMaterial3D.new()
				paint.albedo_color = outfit[paint_key]
				paint.roughness = 0.9
				mesh.material_override = paint
	put_face(holder, outfit.get("face", DEFAULT_FACE))


## Puts face `face` ({brows, eyes, mouth} ids, DEFAULT_FACE for missing parts) on a
## rig instance: a BoneAttachment3D "Face" on the head bone of Rig_Humano holding one
## MeshInstance3D per piece (FaceEyeL/R, FaceBrowL/R, FaceMouth), so they follow the
## animation. The pieces are placed per rig: the nose tip is found in the head mesh
## ("skin") and each piece is raycast onto the face surface and pushed slightly out,
## so they sit on the face of either head. With glasses on, the eyes move to the
## middle of the lenses and the brows just above the frame (R3's frames sit higher
## than the prototype's eyes, which would otherwise peek out under them). Returns the Face node (null without a
## skeleton). Re-dressing replaces the previous face.
static func put_face(holder: Node, face: Dictionary = DEFAULT_FACE) -> Node3D:
	var skeletons := holder.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var skeleton := skeletons[0] as Skeleton3D
	var bone := skeleton.find_bone("head")
	var old := skeleton.get_node_or_null(^"Face")
	if old != null:
		skeleton.remove_child(old)
		old.free()
	if bone < 0:
		return null
	var head := _head_of(holder, skeleton)
	if head.is_empty():
		return null
	var mount := BoneAttachment3D.new()
	mount.name = "Face"
	mount.bone_name = "head"
	skeleton.add_child(mount)
	var inner := Node3D.new()
	inner.name = "Rest"
	# Children live in the skeleton's rest space, whatever the bone's axes.
	inner.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
	mount.add_child(inner)
	head = head.duplicate()
	head["eye_y"] = (head["nose"] as Vector3).y + FACE_EYE_Y * float(head["scale"])
	head["brow_y"] = (head["nose"] as Vector3).y + FACE_BROW_Y * float(head["scale"])
	for node in holder.find_children("glasses_*", "MeshInstance3D", true, false):
		var glasses := node as MeshInstance3D
		if glasses.visible and glasses.mesh != null:
			var frame := _relative(glasses, skeleton) * glasses.mesh.get_aabb()
			head["eye_y"] = frame.get_center().y - 0.002
			head["brow_y"] = frame.end.y + 0.009
			break
	var ids := DEFAULT_FACE.merged(face, true)
	for part: String in ["brows", "eyes", "mouth"]:
		var id := String(ids[part])
		if not (FACE_PIECES[part] as Array).has(id):
			id = String(DEFAULT_FACE[part])
		_face_piece(inner, head, part, id)
	mount.set_meta(&"face", ids)
	return mount


## The face ids worn by a rig instance ({} without a face).
static func face_of(holder: Node) -> Dictionary:
	for node in holder.find_children("Face", "BoneAttachment3D", true, false):
		return (node.get_meta(&"face", {}) as Dictionary).duplicate()
	return {}


static func _face_piece(at: Node3D, head: Dictionary, part: String, id: String) -> void:
	var nose: Vector3 = head["nose"]
	var k: float = head["scale"]
	match part + ":" + id:
		"eyes:punto":
			for side: float in [-1.0, 1.0]:
				var x := nose.x + side * FACE_EYE_X * k
				var y: float = head["eye_y"]
				var eye := MeshInstance3D.new()
				var ball := SphereMesh.new()
				ball.radius = 0.011 * k
				ball.height = 0.022 * k
				ball.radial_segments = 10
				ball.rings = 5
				eye.mesh = ball
				eye.scale = Vector3(1, 1, 0.6)
				eye.position = Vector3(x, y, _surface(head, x, y) + 0.003 * k)
				_ink_piece(at, eye, "FaceEye" + ("L" if side > 0.0 else "R"))
		"brows:neutral":
			for side: float in [-1.0, 1.0]:
				var x := nose.x + side * FACE_EYE_X * k
				var y: float = head["brow_y"]
				var brow := MeshInstance3D.new()
				var bar := BoxMesh.new()
				bar.size = Vector3(0.040, 0.008, 0.010) * k
				brow.mesh = bar
				# Follows the forehead's curve around the head.
				var slope := (_surface(head, x + 0.01, y) - _surface(head, x - 0.01, y)) / 0.02
				brow.rotation.y = -atan(slope)
				brow.position = Vector3(x, y, _surface(head, x, y) + 0.003 * k)
				_ink_piece(at, brow, "FaceBrow" + ("L" if side > 0.0 else "R"))
		"mouth:sonrisa":
			var pts := PackedVector3Array()
			var n := 9
			for i in n:
				var u := 2.0 * i / (n - 1) - 1.0
				var x := nose.x + u * 0.030 * k
				var y := nose.y + (FACE_MOUTH_Y + 0.004 - 0.016 * (1.0 - u * u)) * k
				pts.append(Vector3(x, y, _surface(head, x, y) + 0.004 * k))
			var mouth := MeshInstance3D.new()
			mouth.mesh = _tube(pts, 0.0045 * k)
			_ink_piece(at, mouth, "FaceMouth")


static func _ink_piece(at: Node3D, mesh: MeshInstance3D, piece_name: String) -> void:
	if _ink == null:
		_ink = StandardMaterial3D.new()
		_ink.albedo_color = FACE_INK
		_ink.roughness = 0.35
	mesh.name = piece_name
	mesh.material_override = _ink
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.add_child(mesh)


## A low-poly tube (6 sides, capped by its ends' rings) through `pts`.
static func _tube(pts: PackedVector3Array, radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var rings: Array[PackedVector3Array] = []
	for i in pts.size():
		var tangent := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := tangent.cross(Vector3.BACK).normalized()
		var up := side.cross(tangent).normalized()
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * j / sides
			ring.append(pts[i] + (side * cos(a) + up * sin(a)) * radius)
		rings.append(ring)
	for i in pts.size() - 1:
		for j in sides:
			var j2 := (j + 1) % sides
			for v: Vector3 in [rings[i][j], rings[i + 1][j2], rings[i + 1][j], rings[i][j], rings[i][j2], rings[i + 1][j2]]:
				st.add_vertex(v)
	for end: int in [0, pts.size() - 1]:
		for j in range(1, sides - 1):
			var cap := [rings[end][0], rings[end][j + 1], rings[end][j]] if end == 0 else [rings[end][0], rings[end][j], rings[end][j + 1]]
			for v: Vector3 in cap:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Front triangles of the head mesh ("skin") in skeleton space, the nose tip and the
## scale of the head against the male's, cached per mesh resource.
static func _head_of(holder: Node, skeleton: Skeleton3D) -> Dictionary:
	var skin: MeshInstance3D = null
	for node in holder.find_children("skin", "MeshInstance3D", true, false):
		skin = node
		break
	if skin == null or skin.mesh == null:
		return {}
	var key := skin.mesh.get_instance_id()
	if _heads.has(key):
		return _heads[key]
	var xf := _relative(skin, skeleton)
	var neck := skeleton.get_bone_global_rest(skeleton.find_bone("head")).origin.y
	var tris := PackedVector3Array()
	var nose := Vector3(0, 0, -INF)
	var crown := -INF
	for s in skin.mesh.get_surface_count():
		var arrays := skin.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var world := PackedVector3Array()
		world.resize(verts.size())
		for i in verts.size():
			var v := xf * verts[i]
			world[i] = v
			if v.y > neck:
				crown = maxf(crown, v.y)
				if absf(v.x) < 0.012 and v.z > nose.z:
					nose = v
		if index.is_empty():
			index.resize(world.size())
			for i in world.size():
				index[i] = i
		for i in range(0, index.size() - 2, 3):
			var a := world[index[i]]
			var b := world[index[i + 1]]
			var c := world[index[i + 2]]
			if a.y > neck and a.z > 0.0 and b.z > 0.0 and c.z > 0.0:
				tris.append_array([a, b, c])
	if nose.z == -INF:
		return {}
	var head := {"tris": tris, "nose": nose, "scale": clampf((crown - nose.y) / MALE_CROWN, 0.7, 1.3)}
	_heads[key] = head
	return head


## Depth (z) of the face surface at (x, y) in skeleton space: the frontmost hit of a
## ray along -z (the nose's depth minus 3 cm if nothing is hit).
static func _surface(head: Dictionary, x: float, y: float) -> float:
	var tris: PackedVector3Array = head["tris"]
	var best := -INF
	var from := Vector3(x, y, 1.0)
	for i in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.FORWARD, tris[i], tris[i + 1], tris[i + 2])
		if hit != null and (hit as Vector3).z > best:
			best = (hit as Vector3).z
	return best if best > -INF else (head["nose"] as Vector3).z - 0.03


## Transform of `node` in the space of `space` (works outside the tree).
static func _relative(node: Node3D, space: Node3D) -> Transform3D:
	return _to_root(space).affine_inverse() * _to_root(node)


static func _to_root(node: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != null:
		if node is Node3D:
			t = (node as Node3D).transform * t
		node = node.get_parent()
	return t


## Tints the canvas of the sneakers (shoes_1, "Lona y cordones"): its print is
## off-white (E0DBCF), which under the warm cinematic lights read as bare skin
## feet. The rubber sole and the leather of the dress shoes keep their material.
static func paint_shoes(mesh: MeshInstance3D, canvas: Color) -> void:
	for s in mesh.mesh.get_surface_count():
		var current := mesh.get_surface_override_material(s)
		if current != null and current.resource_name.begins_with("Lona"):
			(current as BaseMaterial3D).albedo_color = canvas
			continue
		var mat := mesh.mesh.surface_get_material(s) as BaseMaterial3D
		if mat == null or not mat.resource_name.begins_with("Lona"):
			continue
		var tinted := mat.duplicate() as BaseMaterial3D
		tinted.albedo_color = canvas
		mesh.set_surface_override_material(s, tinted)


## sRGB color of skin tone `tone` (1-5).
static func skin_color(tone: int) -> Color:
	return SKIN_TONES[clampi(tone, 1, 5) - 1].linear_to_srgb()


## The shared material of skin tone `tone` (1-5).
static func skin_material(tone: int) -> StandardMaterial3D:
	if not _skin_mats.has(tone):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = skin_color(tone)
		mat.roughness = 0.8
		_skin_mats[tone] = mat
	return _skin_mats[tone]
