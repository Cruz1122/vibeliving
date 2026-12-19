extends Node3D
## One mannequin skeleton drives the body, every equipped mesh and the face.

const Face := preload("res://game/world/characters/mannequins/mannequin_face.gd")
const SneakerMesh := preload("res://game/world/characters/mannequins/sneaker_mesh.gd")
const MALE := preload("res://game/world/characters/mannequins/skinned/male_character_skinned.glb")
const FEMALE := preload("res://game/world/characters/mannequins/skinned/female_character_skinned.glb")
const WARDROBE := "res://game/world/characters/mannequins/skinned/wardrobe/"
const SLOTS := ["top", "bottom", "shoes", "glasses", "hair"]
const SKIN := [Color(0.9, 0.7, 0.55), Color(0.65, 0.425, 0.27), Color(0.4, 0.225, 0.125),
	Color(0.215, 0.103, 0.052), Color(0.082, 0.035, 0.019)]
const PANTS := ["01_blue_jeans", "02_black_jeans", "03_beige_chinos", "04_green_cargo",
	"05_athletic", "06_gray_dress", "", "08_brown"]
const LABELS := {
	"top": ["Camiseta", "Polo", "Camisa formal", "Buzo", "Suéter", "Chaqueta", "Esmoquin", "Camiseta deportiva"],
	"bottom": ["Jean azul", "Jean negro", "Chinos", "Cargo", "Deportivo", "Formal gris", "Pantalón de esmoquin",
		"Pantalón marrón", "Falda corte A", "Falda plisada"],
	"shoes": ["Tenis", "Zapatos de vestir"],
	"glasses": ["Rectangulares", "Redondos", "Aviador"],
	"skin": ["Tono 1", "Tono 2", "Tono 3", "Tono 4", "Tono 5"],
}
const MALE_TOPS := ["01_basic_t_shirt", "02_polo", "03_dress_shirt", "04_hoodie", "05_sweater", "06_jacket", "", "08_athletic_shirt"]
const HAIR := {
	"male": {1: ["01_short", "Corto"], 2: ["02_side_part", "Raya lateral"], 3: ["03_mullet", "Mullet"],
		5: ["05_flat_top", "Corona plana"], 6: ["06_receding", "Entradas"]},
	"female": {1: ["01_bob", "Bob"], 2: ["02_long", "Largo"], 4: ["04_ponytail", "Cola alta"],
		5: ["05_double_buns", "Dos moños"], 6: ["06_double_braids", "Dos trenzas"]},
}
## The tuxedo pieces (slot -> option ids); the session keeps them locked until
## the company reaches Enterprise.
const TUXEDO := {"top": [7], "bottom": [7]}
const COVER_SLOTS := ["top", "bottom", "shoes"]
const COVER_CELL := 0.05
const SCALP_CLEARANCE := 0.008
## Male hair reaches at most this high over the crown: the side part stood 10 cm
## tall like a crown. Taller caps are squashed evenly from HAIR_SQUASH_BASE below
## the crown up, so the flat top keeps its shape.
const HAIR_TOP := 0.05
const HAIR_SQUASH_BASE := 0.04
const SKIRT_HEM_MARGIN := 0.16
## Gap left between the shirt's hem and the trousers' outer surface.
const TOP_OVER_PANTS := 0.006
## How far the trousers still reach up inside the shirt's hem.
const HEM_OVERLAP := 0.05
## Below this height garment vertices follow either the arm or the torso, not both.
const TORSO_WEIGHT_TOP := 1.25
## Gap between the top of a glasses frame and the brows above it.
const BROW_OVER_FRAME := 0.009
## A face change blinks: the eyes close this long, then the new face opens.
const BLINK_SECONDS := 0.12
const BLINK_EYES := "cansados"
## Ears of the body mesh: band below the crown (from, to) and the side of the head.
const EAR_BAND := Vector2(0.14, 0.27)
## Head side at ear height is at |x| 0.12-0.13; ear points stand out past this.
const EAR_SIDE := 0.133
## Where a hidden ear is pressed to, inside the side of the head, for the hair fit.
const EAR_FLAT := 0.122
## Where the drawn ears lie under such hair: a little inside EAR_FLAT, so no
## skin peeks between the strands fitted over it.
const EAR_TUCK := 0.116
## Hair (per sex) that falls over the ears: the ears are not drawn under it.
## The ponytail and the braids (they hang behind) leave them in the open.
const EAR_COVERING_HAIR := {"male": [], "female": [1, 2, 5]}

static var _coverage: Dictionary = {}
static var _garment_colors: Dictionary = {}  # wardrobe path -> average albedo
static var _fitted_meshes: Dictionary = {}
## Double-sided copy of each garment material, shared like the meshes above.
## A copy owned by a single piece is freed with it, and freeing a piece whose
## surfaces hold such copies makes the renderer query a material already gone.
static var _double_sided: Dictionary = {}

var _skeleton: Skeleton3D
var _body: MeshInstance3D
var _body_mesh: ArrayMesh
var _animation: AnimationPlayer
var _skin_material := StandardMaterial3D.new()
var _equipped: Dictionary = {}
var _face_parts: Dictionary = {}
## What the current face was built for ([glasses id, parts]); a change rebuilds it.
var _face_key: Array = []
## Face waiting behind a blink (see blink_to_face), and the call it belongs to.
var _blink_target: Dictionary = {}
var _blink_serial := 0
## Set when the avatar leaves its World3D: see _notification.
var _left_world := false


func _notification(what: int) -> void:
	# Moved into another World3D (the creator builds its preview in a studio world,
	# then shows it in the house), the Compatibility renderer keeps drawing the
	# skinned pieces in their rest pose while the bones animate. The face rides
	# the animated head bone and sank behind the static skin. Rebinding the
	# skeleton once the move is done skins them again.
	if what == NOTIFICATION_EXIT_WORLD:
		_left_world = true
	elif what == NOTIFICATION_ENTER_WORLD and _left_world:
		_left_world = false
		_rebind_skins.call_deferred()


func _rebind_skins() -> void:
	if _skeleton == null or not is_inside_tree():
		return
	for piece: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", false, false):
		if piece.skin != null:
			var path := piece.skeleton
			piece.skeleton = NodePath()
			piece.skeleton = path


static func options(sex: String, slot: String) -> Dictionary:
	var labels: Dictionary = {}
	if slot in ["hair", "glasses", "shoes"]:
		labels[0] = "Sin peinado" if slot == "hair" else ("Sin lentes" if slot == "glasses" else "Descalzo")
	if slot == "hair":
		for id: int in HAIR[sex]:
			labels[id] = HAIR[sex][id][1]
		return labels
	var names: Array = LABELS[slot]
	var limit := names.size() if slot != "bottom" or sex == "female" else 8
	for id in range(1, limit + 1):
		if slot == "top" and sex == "female":
			continue
		labels[id] = names[id - 1]
	if slot == "top" and sex == "female":
		labels.merge({1: "Camiseta", 2: "Blusa", 7: "Esmoquin"})
	return labels


static func normalize(look: Dictionary) -> Dictionary:
	var sex := "female" if look.get("sex") == "female" else "male"
	var values := {"mannequin": true, "sex": sex, "top": 2 if sex == "female" else 4, "bottom": 1, "shoes": 1,
		"glasses": 1, "hair": 2 if sex == "female" else 1, "skin": 3,
		"face": {"brows": "neutral", "eyes": "punto", "mouth": "sonrisa"}}
	for slot: String in SLOTS + ["skin"]:
		var value := int(look.get(slot, values[slot]))
		if options(sex, slot).has(value):
			values[slot] = value
	for key in ["hair_color", "top_color", "bottom_color"]:
		if look.get(key) is Color:
			values[key] = look[key]
	if look.get("face") is Dictionary:
		values["face"] = values["face"].merged(look["face"], true)
	return values


static func skin_color(tone: int) -> Color:
	return SKIN[clampi(tone, 1, SKIN.size()) - 1].linear_to_srgb()


static func wears_long_sleeves(look: Dictionary) -> bool:
	var top := int(look["top"])
	return top == 7 or (top == 2 if look["sex"] == "female" else top in [3, 4, 5, 6])


## The dominant colour of the garment worn in [param slot]: its tint when the
## look sets one, otherwise the average of its albedo texture times its albedo
## colour. The first-person sleeves use it, since their UVs do not match the
## garment's texture. Returns [param fallback] when nothing is worn there.
static func garment_color(look: Dictionary, slot: String, fallback: Color) -> Color:
	if look.get(slot + "_color") is Color:
		return look[slot + "_color"]
	var path := wardrobe_path(String(look.get("sex", "male")), slot, int(look.get(slot, 0)))
	if path.is_empty():
		return fallback
	if not _garment_colors.has(path):
		_garment_colors[path] = _average_albedo(path, fallback)
	return _garment_colors[path]


static func _average_albedo(path: String, fallback: Color) -> Color:
	var scene := load(path) as PackedScene
	if scene == null:
		return fallback
	var source := scene.instantiate()
	var color := fallback
	var meshes := source.find_children("*", "MeshInstance3D", true, false)
	if not meshes.is_empty():
		var piece := meshes[0] as MeshInstance3D
		# Garments also carry small trims (a hoodie cord): the fabric is the largest surface.
		var fabric := 0
		for surface in piece.mesh.get_surface_count():
			if piece.mesh.surface_get_array_len(surface) > piece.mesh.surface_get_array_len(fabric):
				fabric = surface
		var material := piece.get_active_material(fabric) as BaseMaterial3D
		if material != null:
			color = material.albedo_color
			if material.albedo_texture != null:
				var image := material.albedo_texture.get_image()
				if image != null:
					if image.is_compressed():
						image.decompress()
					image.resize(16, 16, Image.INTERPOLATE_BILINEAR)
					var sum := Color(0, 0, 0, 0)
					for y in 16:
						for x in 16:
							sum += image.get_pixel(x, y)
					color *= sum / 256.0
			color.a = 1.0
	source.free()
	return color


static func wardrobe_path(sex: String, slot: String, id: int) -> String:
	if id == 0:
		return ""
	var group := "women" if sex == "female" else "men"
	var clothing := "clothing_low_poly__" + group + "__"
	var filename: String
	match slot:
		"top":
			if id == 7:
				filename = clothing + "tuxedo__tuxedo_jacket"
			elif sex == "female":
				filename = clothing + "tops__womens_top_" + ("01_basic_t_shirt" if id == 1 else "02_blouse")
			else:
				filename = clothing + "tops__mens_top_" + MALE_TOPS[id - 1]
		"bottom":
			if id == 7:
				filename = clothing + "tuxedo__tuxedo_pants"
			elif id >= 9:
				filename = clothing + ("skirts__skirt_01_a_line" if id == 9 else "skirts__skirt_02_pleated")
			else:
				filename = clothing + "pants__pants_" + PANTS[id - 1]
		"shoes":
			filename = clothing + ("footwear__sneakers" if id == 1 else "tuxedo__dress_shoes")
		"glasses":
			filename = "fitted_glasses__" + group + "__glasses_%02d_" % id + ["rectangular", "round", "aviator"][id - 1]
		"hair":
			filename = "hair__" + group + "__" + sex + "_hair_" + HAIR[sex][id][0]
	return WARDROBE + filename + ".glb"


## Builds the whole avatar in this same call.
func build(look: Dictionary) -> void:
	BuildPacer.at_once(build_paced.bind(look))


## The same build, for callers that can wait: it gives frames back while the world
## loads (see BuildPacer).
func build_paced(look: Dictionary) -> void:
	var sex: String = look["sex"]
	set_meta(&"sex", sex)
	var model := (FEMALE if sex == "female" else MALE).instantiate() as Node3D
	model.name = "Rig"
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_body = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var body_key := "body|" + sex
	if not _fitted_meshes.has(body_key):
		_fitted_meshes[body_key] = _bent_body()
	_body_mesh = _fitted_meshes[body_key]
	_body.mesh = _body_mesh
	_animation = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_skin_material.roughness = 0.8
	# Two-sided: bent wrists and fingers showed their inside and read see-through.
	_skin_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_body.material_override = _skin_material
	await _dress(look)


## Shows the face [param parts] ({brows, eyes, mouth, extras}, see mannequin_face.gd).
func set_face(parts: Dictionary) -> void:
	_face_parts = parts.duplicate(true)
	_refresh_face()


## Changes to the face [param parts] with a blink: the eyes close (the old brows and
## mouth stay), and after BLINK_SECONDS the new face opens. A newer call replaces a
## pending one. Same parts: nothing happens.
func blink_to_face(parts: Dictionary) -> void:
	_blink_serial += 1
	if parts == _face_parts and _blink_target.is_empty():
		return
	_blink_target = parts.duplicate(true)
	var closed := _face_parts.duplicate(true)
	closed["eyes"] = BLINK_EYES
	set_face(closed)
	if not is_inside_tree():
		_open_blink(_blink_serial)
		return
	var serial := _blink_serial
	get_tree().create_timer(BLINK_SECONDS, false).timeout.connect(_open_blink.bind(serial))


func _open_blink(serial: int) -> void:
	if serial != _blink_serial or _blink_target.is_empty():
		return
	var target := _blink_target
	_blink_target = {}
	set_face(target)


## The face parts the avatar wears.
func get_face() -> Dictionary:
	return _face_parts.duplicate(true)


## Rebuilds the face on the head bone when its parts or the glasses changed: the
## brows sit above a glasses frame, which otherwise hides them.
func _refresh_face() -> void:
	var glasses := _equipped.get("glasses") as MeshInstance3D
	var key := [int(glasses.get_meta(&"variant")) if glasses != null else 0, _face_parts]
	if key == _face_key:
		return
	_face_key = key
	var old := _skeleton.get_node_or_null(^"Face")
	if old != null:
		_skeleton.remove_child(old)
		old.free()
	var brow_floor := -INF
	if glasses != null:
		var to_body := _relative(_body, self).affine_inverse() * _relative(glasses, self)
		brow_floor = (to_body * glasses.mesh.get_aabb()).end.y + BROW_OVER_FRAME
	var face := Face.apply(_body, _face_parts, true, brow_floor)
	if face == null:
		return
	var head := BoneAttachment3D.new()
	head.name = "Face"
	head.bone_name = "head"
	_skeleton.add_child(head)
	var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone("head"))
	_body.remove_child(face)
	head.add_child(face)
	face.transform = rest.affine_inverse() * (_skeleton.global_transform.affine_inverse() * _body.global_transform)
	for mesh: MeshInstance3D in face.find_children("*", "MeshInstance3D", true, false):
		mesh.add_to_group(&"mannequin_attachment")


## Changes the look in this same call: whoever uses it finds the avatar dressed.
func dress(look: Dictionary) -> void:
	BuildPacer.at_once(_dress.bind(look))


func _dress(look: Dictionary) -> void:
	_skin_material.albedo_color = skin_color(int(look["skin"]))
	var coverage_changed := false
	for slot: String in SLOTS:
		var id := int(look[slot])
		var tint: Variant = look.get(slot + "_color")
		var old := _equipped.get(slot) as MeshInstance3D
		if not is_instance_valid(old) and id == 0:
			continue
		if is_instance_valid(old):
			if old.get_meta(&"variant") == id and old.get_meta(&"tint", Color.TRANSPARENT) == (tint if tint is Color else Color.TRANSPARENT):
				continue
			old.free()
			_equipped.erase(slot)
		coverage_changed = coverage_changed or slot in COVER_SLOTS or slot == "hair"
		if id == 0:
			continue
		await BuildPacer.breathe()
		var path := wardrobe_path(look["sex"], slot, id)
		var scene := load(path) as PackedScene
		if scene == null:
			continue
		await BuildPacer.breathe()
		var source := scene.instantiate()
		var piece := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var original_rig := piece.get_node(piece.skeleton) as Skeleton3D
		var local := _relative(original_rig, source).affine_inverse() * _relative(piece, source)
		piece.get_parent().remove_child(piece)
		piece.owner = null
		_skeleton.add_child(piece)
		piece.transform = local
		piece.skeleton = piece.get_path_to(_skeleton)
		piece.name = "%s_%d" % [slot, id]
		piece.set_meta(&"variant", id)
		piece.set_meta(&"source_path", path)
		if tint is Color:
			var material := StandardMaterial3D.new()
			material.albedo_color = tint
			# The wardrobe is double-sided: a culled tint opened holes in long hair.
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			piece.material_override = material
			piece.set_meta(&"tint", tint)
		var skirt := slot == "bottom" and id >= 9
		if slot == "hair":
			if not _fitted_meshes.has(path):
				_fitted_meshes[path] = await _fit_hair(piece, look["sex"] == "female")
			piece.mesh = _fitted_meshes[path]
		if slot == "top" or slot == "bottom":
			var weights_key := path + "#torso_weights"
			if not _fitted_meshes.has(weights_key):
				_fitted_meshes[weights_key] = await _drop_arm_weights(piece, slot == "bottom")
			piece.mesh = _fitted_meshes[weights_key]
			if slot == "top" and wears_long_sleeves(look):
				var cuffs_key := path + "#cuffs"
				if not _fitted_meshes.has(cuffs_key):
					_fitted_meshes[cuffs_key] = await _lift_cuffs(piece)
				piece.mesh = _fitted_meshes[cuffs_key]
				piece.set_meta(&"long_sleeves", true)
			if slot == "top" and path.contains("hoodie"):
				var collar_key := path + "#collar"
				if not _fitted_meshes.has(collar_key):
					_fitted_meshes[collar_key] = await _hug_collar(piece)
				piece.mesh = _fitted_meshes[collar_key]
				# Kept on the cached mesh: set on the piece only when first fitted, a
				# rebuilt avatar lost it and hid the neck inside the neckline.
				piece.set_meta(&"collar_y", piece.mesh.get_meta(&"collar_y"))
			elif slot == "top":
				# Every neckline keeps the neck inside it: cut at the fabric's edge,
				# the neck left a notch where the top's dark inside showed.
				piece.set_meta(&"collar_y", _highest(piece) - COLLAR_BAND)
		if slot == "shoes" and id == 1:
			# One even shoe on both feet (SneakerMesh) instead of the imported pair.
			var sneakers_key := path + "#sneakers"
			if not _fitted_meshes.has(sneakers_key):
				_fitted_meshes[sneakers_key] = SneakerMesh.build(piece.mesh)
			piece.mesh = _fitted_meshes[sneakers_key]
		await BuildPacer.breathe()
		if slot in COVER_SLOTS:
			if not _coverage.has(path):
				_coverage[path] = await _covered_faces(piece, skirt)
			piece.set_meta(&"covered_faces", _coverage[path])
		if slot == "top":
			_make_double_sided(piece)
		_equipped[slot] = piece
		source.free()
	await BuildPacer.breathe()
	await _layer_top()
	await _tuck_temples()
	if coverage_changed:
		await _mask_body()
	if look.get("face") is Dictionary:
		_face_parts = (look["face"] as Dictionary).duplicate(true)
	await BuildPacer.breathe()
	_refresh_face()


## Under hair that covers the ears, the glasses' temples ran over it and their
## ends stuck out past it. From the hinge they bend in and run under the hair.
const TEMPLE_HINGE := 0.11
const TEMPLE_TUCK := 0.06
const TEMPLE_SIDE := 0.145
const TEMPLE_OUTER := 0.162
const TEMPLE_UNDER_HAIR := 0.006
static var _tucked: Dictionary = {}  # "glasses path|hair path" -> ArrayMesh
func _tuck_temples() -> void:
	var glasses := _equipped.get("glasses") as MeshInstance3D
	if glasses == null:
		return
	if not glasses.has_meta(&"source_mesh"):
		glasses.set_meta(&"source_mesh", glasses.mesh)
	var source := glasses.get_meta(&"source_mesh") as Mesh
	var hair := _equipped.get("hair") as MeshInstance3D
	if hair == null or not hair_hides_ears(String(get_meta(&"sex", "")), int(hair.get_meta(&"variant", 0))):
		glasses.mesh = source
		return
	var key := "%s|%s" % [glasses.get_meta(&"source_path", ""), hair.get_meta(&"source_path", "")]
	if not _tucked.has(key):
		_tucked[key] = await _tucked_temples(glasses, source, hair)
	glasses.mesh = _tucked[key]


func _tucked_temples(glasses: MeshInstance3D, source: Mesh, hair: MeshInstance3D) -> ArrayMesh:
	var to_hair_body := _relative(_body, self).affine_inverse() * _relative(hair, self)
	var shell := ArrayMesh.new()
	for surface in hair.mesh.get_surface_count():
		var arrays := hair.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			vertices[i] = to_hair_body * vertices[i]
		shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, [vertices, null, null, null, null, null,
			null, null, null, null, null, null, arrays[Mesh.ARRAY_INDEX]])
	var cover := shell.generate_triangle_mesh()
	var scalp := _scalp(_body_mesh.get_aabb().end.y, true)
	var to_body := _relative(_body, self).affine_inverse() * _relative(glasses, self)
	var to_glasses := to_body.affine_inverse()
	return await _refit_mesh(source, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		if absf(point.x) <= TEMPLE_SIDE or point.z >= TEMPLE_HINGE:
			return vertex
		var side := signf(point.x)
		var from := Vector3(side * 0.4, point.y, point.z)
		var target := NAN
		var hit := cover.intersect_ray(from, Vector3(-side, 0.0, 0.0))
		if not hit.is_empty():
			target = absf((hit["position"] as Vector3).x) - TEMPLE_UNDER_HAIR
		else:
			hit = scalp.intersect_ray(from, Vector3(-side, 0.0, 0.0))
			if hit.is_empty():
				return vertex
			target = absf((hit["position"] as Vector3).x) + 0.002
		var bend := 1.0 - smoothstep(TEMPLE_TUCK, TEMPLE_HINGE, point.z)
		point.x += side * minf(0.0, target - TEMPLE_OUTER) * bend
		return to_glasses * point)


## Keeps the equipped top over the trousers (a skirt or no bottom needs nothing).
static var _layered: Dictionary = {}  # "top path|bottom path" -> ArrayMesh
func _layer_top() -> void:
	var top := _equipped.get("top") as MeshInstance3D
	var bottom := _equipped.get("bottom") as MeshInstance3D
	for piece: MeshInstance3D in [top, bottom]:
		if piece != null and not piece.has_meta(&"source_mesh"):
			piece.set_meta(&"source_mesh", piece.mesh)
	if top == null or bottom == null or int(bottom.get_meta(&"variant")) >= 9:
		if bottom != null:
			bottom.mesh = bottom.get_meta(&"source_mesh")
			bottom.remove_meta(&"layered_key")
		return
	var key := "%s|%s" % [top.get_meta(&"source_path", ""), bottom.get_meta(&"source_path", "")]
	if top.get_meta(&"layered_key", "") == key and bottom.get_meta(&"layered_key", "") == key:
		return
	top.mesh = top.get_meta(&"source_mesh")
	bottom.mesh = bottom.get_meta(&"source_mesh")
	if not _layered.has(key):
		_layered[key] = [await _fit_top_over(top, bottom), _hide_under_top(top, bottom)]
	top.mesh = _layered[key][0]
	bottom.mesh = _layered[key][1]
	top.set_meta(&"layered_key", key)
	bottom.set_meta(&"layered_key", key)


## The trousers' waist under the shirt. The shirt follows the chest and the
## trousers the hips, so any bend made the waist poke through the hem. Drop the
## trouser faces that stay above the hem (the shirt hides them anyway).
func _hide_under_top(top: MeshInstance3D, bottom: MeshInstance3D) -> ArrayMesh:
	var lowest := (top.transform * top.mesh.get_aabb()).position.y
	var hem := _hem_profile(top, lowest)
	var source := bottom.mesh
	var out := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for offset in range(0, indices.size(), 3):
			var low := INF
			var around := Vector3.ZERO
			for k in 3:
				var point := bottom.transform * vertices[indices[offset + k]]
				low = minf(low, point.y)
				around += point
			# The hem is not level (a hoodie sits higher in front): cut the waist
			# HEM_OVERLAP under the hem right above this face, so its edge never shows.
			if low <= hem[_hem_sector(around / 3.0)] + HEM_OVERLAP:
				kept.append_array(PackedInt32Array([indices[offset], indices[offset + 1], indices[offset + 2]]))
		arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(surface, source.surface_get_material(surface))
	return out


## Around the waist, in HEM_SECTORS slices by angle: the height of the top's hem
## (its lowest vertex in the slice, among those near [param lowest]).
const HEM_SECTORS := 24
static func _hem_profile(top: MeshInstance3D, lowest: float) -> PackedFloat32Array:
	var hem := PackedFloat32Array()
	hem.resize(HEM_SECTORS)
	hem.fill(INF)
	for surface in top.mesh.get_surface_count():
		var vertices: PackedVector3Array = top.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var point := top.transform * vertex
			# The torso's hem only: sleeves and cuffs hang beside it at the same height.
			if point.y > lowest + 0.25 or absf(point.x) > 0.2:
				continue
			var sector := _hem_sector(point)
			hem[sector] = minf(hem[sector], point.y)
	for i in HEM_SECTORS:
		if is_inf(hem[i]):
			hem[i] = lowest
	return hem


static func _hem_sector(point: Vector3) -> int:
	return posmod(floori((atan2(point.x, point.z) + PI) / TAU * HEM_SECTORS), HEM_SECTORS)


## Re-seat the old cap on the current head and move buried vertices just above the
## scalp in rest space. The hair keeps its weights and still follows the head bone.
func _fit_hair(piece: MeshInstance3D, female: bool) -> ArrayMesh:
	var crown := _body_mesh.get_aabb().end.y
	var scalp := _scalp(crown, hair_hides_ears(String(get_meta(&"sex", "")), int(piece.get_meta(&"variant", 0))))
	var center := Vector3(0, crown - 0.13, -0.008)
	var to_body := _relative(_body, self).affine_inverse() * _relative(piece, self)
	var to_hair := to_body.affine_inverse()
	# Some caps float over the scalp (the side part sat ~3 cm high). Per direction
	# from the head centre, find the innermost hair point's gap to the scalp, then
	# lower the whole cap by the typical gap so it rests on the head with its volume.
	# Every step is a smooth, order-keeping map: moving neighbouring columns by
	# different amounts (15° bins) tore the caps, and clamping buried layers onto
	# one shell left coincident sheets that flickered as dark holes.
	var lower := 0.0
	var squash := 1.0
	# What still floats after lowering, per direction: [direction, gap] samples
	# blended smoothly so each part of the cap rests on the head.
	var floating: Array = []
	var settle: Dictionary = {}
	var heading: Dictionary = {}
	var top := -INF
	for surface in piece.mesh.get_surface_count():
		for vertex: Vector3 in piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			await BuildPacer.breathe()
			var point := to_body * vertex
			if female:
				point.y += _female_lift(point.y, crown)
			top = maxf(top, point.y)
			if point.y <= crown - 0.10:
				continue
			var radial := (point - center).normalized()
			var hit := scalp.intersect_ray(center + radial, -radial)
			if hit.is_empty():
				continue
			var key := _hair_bin(radial)
			var gap := (point - (hit["position"] as Vector3)).dot(radial)
			if gap < settle.get(key, INF):
				settle[key] = gap
				heading[key] = radial
	# Lower the whole cap by the gap most of its underside floats at.
	var gaps: Array = settle.values()
	gaps.sort()
	if not gaps.is_empty() and not female:
		lower = maxf(0.0, float(gaps[gaps.size() / 4]) - SCALP_CLEARANCE)
	for key in settle:
		var reach := INF if (heading[key] as Vector3).z >= 0.0 else HAIR_SETTLE_MAX
		floating.append([heading[key], clampf(float(settle[key]) - lower - SCALP_CLEARANCE, 0.0, reach)])
	top -= lower
	if not female and top > crown + HAIR_TOP:
		squash = (HAIR_TOP + HAIR_SQUASH_BASE) / (top - crown + HAIR_SQUASH_BASE)
	var torso := _body_mesh.generate_triangle_mesh() if female else null
	var fitted := await _refit_mesh(piece.mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		if female:
			point.y += _female_lift(point.y, crown)
		var hold := smoothstep(crown - 0.16, crown - 0.08, point.y)
		point.y -= lower * hold
		var rest := _floating_gap(floating, (point - center).normalized())
		if rest > 0.0:
			point -= (point - center).normalized() * rest * hold
		if not female:
			var base := crown - HAIR_SQUASH_BASE
			if point.y > base:
				point.y = base + (point.y - base) * squash
		if point.y > crown - 0.32:
			var radial := (point - center).normalized()
			var hit := scalp.intersect_ray(center + radial, -radial)
			if not hit.is_empty():
				var surface_point: Vector3 = hit["position"]
				var gap := (point - surface_point).dot(radial)
				if gap < SCALP_CLEARANCE:
					# Buried points fan out between half and the full clearance over
					# the scalp, in their old order (a smooth, rising map of the gap),
					# fading in over the neck so no seam opens at its edge.
					var lifted := SCALP_CLEARANCE * (0.5 + 0.5 * exp(2.0 * (gap - SCALP_CLEARANCE) / SCALP_CLEARANCE))
					var fade := smoothstep(crown - 0.32, crown - 0.28, minf(point.y, surface_point.y))
					point += radial * (lifted - gap) * fade
		if torso != null:
			point = _off_back(torso, point, crown)
		return to_hair * point)
	var tapered := await _taper_rim(fitted, scalp, center, crown, to_body)
	if not female:
		tapered = await _hug_nape(await _even_tail(tapered, crown, to_body), scalp, center, crown, to_body)
	if female:
		var clothes := _clothed_back("female")
		if String(piece.get_meta(&"source_path", "")).contains("02_long"):
			tapered = await _drape_back(tapered, clothes, to_body, crown)
		tapered = await _clear_clothes(tapered, clothes, to_body, crown)
	if String(piece.get_meta(&"source_path", "")).contains("double_buns"):
		return await _seat_buns(tapered, to_body)
	return tapered


## The buns floated above the fitted cap. They are the pieces apart from the
## cap (the largest connected piece); each bun drops until the median gap under
## its bottom quarter closes, so its flat underside sinks into the cap's dome
## instead of resting on one point.
const BUN_SINK := 0.004
static func _seat_buns(mesh: ArrayMesh, to_body: Transform3D) -> ArrayMesh:
	# Connected pieces over all surfaces: [surface, vertex] -> piece id.
	var points: Array[PackedVector3Array] = []
	var parent: Dictionary = {}
	var find := func(key: Vector3i) -> Vector3i:
		var root: Vector3i = key
		while parent[root] != root:
			root = parent[root]
		return root
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var placed := PackedVector3Array()
		for vertex in vertices:
			var point := to_body * vertex
			placed.append(point)
			var key := Vector3i((point * 10000.0).round())
			if not parent.has(key):
				parent[key] = key
		points.append(placed)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for offset in range(0, indices.size(), 3):
			var first: Vector3i = find.call(Vector3i((placed[indices[offset]] * 10000.0).round()))
			for k in [1, 2]:
				var other: Vector3i = find.call(Vector3i((placed[indices[offset + k]] * 10000.0).round()))
				if other != first:
					parent[other] = first
	var sizes: Dictionary = {}
	for key: Vector3i in parent:
		var root: Vector3i = find.call(key)
		sizes[root] = int(sizes.get(root, 0)) + 1
	var cap_root: Vector3i = sizes.keys()[0]
	for root: Vector3i in sizes:
		if sizes[root] > sizes[cap_root]:
			cap_root = root
	var cap_faces := PackedVector3Array()
	for surface in mesh.get_surface_count():
		for index: int in (mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array):
			var point := points[surface][index]
			if find.call(Vector3i((point * 10000.0).round())) == cap_root:
				cap_faces.append(point)
	var cap := TriangleMesh.new()
	if cap_faces.is_empty() or not cap.create_from_faces(cap_faces):
		return mesh
	# Per side of the head: the bun's height span, then the gaps under its bottom.
	var low := {-1.0: INF, 1.0: INF}
	var high := {-1.0: -INF, 1.0: -INF}
	var bun_points: Array[Vector3] = []
	for placed in points:
		for point in placed:
			if find.call(Vector3i((point * 10000.0).round())) != cap_root:
				var side := 1.0 if point.x >= 0.0 else -1.0
				low[side] = minf(low[side], point.y)
				high[side] = maxf(high[side], point.y)
				bun_points.append(point)
	var gaps := {-1.0: [], 1.0: []}
	for point in bun_points:
		var side := 1.0 if point.x >= 0.0 else -1.0
		if point.y > lerpf(low[side], high[side], 0.25):
			continue
		# From above, so the first hit is the cap's outer surface even once the
		# bun has sunk into it.
		var hit := cap.intersect_ray(Vector3(point.x, point.y + 0.3, point.z), Vector3.DOWN)
		if not hit.is_empty():
			(gaps[side] as Array).append(point.y - (hit["position"] as Vector3).y)
	var drop := {-1.0: 0.0, 1.0: 0.0}
	for side in gaps:
		var found: Array = gaps[side]
		if not found.is_empty():
			found.sort()
			drop[side] = maxf(0.0, float(found[found.size() / 2]) + BUN_SINK)
	var to_hair := to_body.affine_inverse()
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var point := points[surface][i]
			if find.call(Vector3i((point * 10000.0).round())) != cap_root:
				point.y -= drop[1.0 if point.x >= 0.0 else -1.0]
				vertices[i] = to_hair * point
		arrays[Mesh.ARRAY_VERTEX] = vertices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out


## The open edge of a cap stood its clearance off the scalp, and with the volume
## rising right behind it the edge read as a lip lifted off the head. Within
## RIM_TAPER of that edge the hair is laid down to RIM_CLEARANCE, easing back.
const RIM_TAPER := 0.022
const RIM_CLEARANCE := 0.0015
const RIM_BELOW_CROWN := 0.16
static func _taper_rim(mesh: ArrayMesh, scalp: TriangleMesh, center: Vector3, crown: float,
		to_body: Transform3D) -> ArrayMesh:
	var rim := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var edges: Dictionary = {}
		for offset in range(0, indices.size(), 3):
			for k in 3:
				var a := Vector3i((vertices[indices[offset + k]] * 10000.0).round())
				var b := Vector3i((vertices[indices[offset + (k + 1) % 3]] * 10000.0).round())
				var edge := [a, b] if a < b else [b, a]
				edges[edge] = int(edges.get(edge, 0)) + 1
		await BuildPacer.breathe()
		for edge: Array in edges:
			if edges[edge] == 1:
				for end: Vector3i in edge:
					var point := to_body * (Vector3(end) / 10000.0)
					# Only the cap's edge on the skull: strands framing the face
					# hang free beside the cheeks and keep their place.
					if point.y > crown - RIM_BELOW_CROWN:
						rim.append(point)
	if rim.is_empty():
		return mesh
	var to_hair := to_body.affine_inverse()
	return await _refit_mesh(mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		if point.y <= crown - RIM_BELOW_CROWN - RIM_TAPER:
			return vertex
		var near := INF
		for edge_point in rim:
			near = minf(near, point.distance_squared_to(edge_point))
		near = sqrt(near)
		if near >= RIM_TAPER:
			return vertex
		var radial := (point - center).normalized()
		var hit := scalp.intersect_ray(center + radial, -radial)
		if hit.is_empty():
			return vertex
		var gap := (point - (hit["position"] as Vector3)).dot(radial)
		if gap <= RIM_CLEARANCE:
			return vertex
		var eased := lerpf(RIM_CLEARANCE, gap, smoothstep(0.0, RIM_TAPER, near))
		return to_hair * (point - radial * (gap - eased)))


## The mullet's back hangs as one thin sheet below the crown, and where the head
## curves in toward the nape it stood off it by up to 1.3 cm: in profile its point
## dangled behind the neck like a loose tail. Below NAPE_FROM the hair behind the
## head is drawn in until its innermost layer lies NAPE_GAP off the skin, by one
## field blended over the directions (as the cap settles), so the sheet keeps
## its folds; it fades in over NAPE_FADE so no step shows at the top.
const NAPE_FROM := 0.08
const NAPE_FADE := 0.04
const NAPE_GAP := 0.004
const NAPE_CELL := Vector2(deg_to_rad(5.0), 0.01)
const NAPE_SPREAD := deg_to_rad(6.0)
static func _hug_nape(mesh: ArrayMesh, scalp: TriangleMesh, center: Vector3, crown: float,
		to_body: Transform3D) -> ArrayMesh:
	var innermost := {}
	var heading := {}
	for surface in mesh.get_surface_count():
		for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point := to_body * vertex
			var gap := _nape_gap(scalp, center, crown, point)
			if is_nan(gap):
				continue
			var key := Vector2i(roundi(atan2(point.x, point.z) / NAPE_CELL.x), roundi(point.y / NAPE_CELL.y))
			if gap < innermost.get(key, INF):
				innermost[key] = gap
				heading[key] = (point - center).normalized()
	var excess: Array = []
	var any := false
	for key in innermost:
		excess.append([heading[key], maxf(0.0, float(innermost[key]) - NAPE_GAP)])
		any = any or innermost[key] > NAPE_GAP
	if not any:
		return mesh
	var to_hair := to_body.affine_inverse()
	return await _refit_mesh(mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		var gap := _nape_gap(scalp, center, crown, point)
		if is_nan(gap):
			return vertex
		var radial := (point - center).normalized()
		var fade := smoothstep(crown - NAPE_FROM, crown - NAPE_FROM - NAPE_FADE, point.y)
		# Never past the rim's own clearance: a lone point must not sink in.
		var total := 0.0
		var weight := 0.0
		for sample: Array in excess:
			var angle := (sample[0] as Vector3).angle_to(radial)
			var w := exp(-angle * angle / (2.0 * NAPE_SPREAD * NAPE_SPREAD))
			total += w * float(sample[1])
			weight += w
		var pull := minf(total / weight * fade, maxf(0.0, gap - RIM_CLEARANCE))
		return to_hair * (point - radial * pull))


## The point of the mullet's back hung 1.5 cm lower on its left than on its right,
## a loose strand dangling below the rest. Behind the head, each side's lowest
## reach (per TAIL_COLUMN of width) is cut to its mirror's: the band TAIL_BAND above
## the longer end is squeezed up into the shorter one, keeping the layers' order.
const TAIL_COLUMN := 0.01
const TAIL_BAND := 0.03
static func _even_tail(mesh: ArrayMesh, crown: float, to_body: Transform3D) -> ArrayMesh:
	var lowest := {}  # column -> deepest reach below the crown
	for surface in mesh.get_surface_count():
		for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point := to_body * vertex
			if point.z > -0.02 or point.y > crown - NAPE_FROM:
				continue
			var column := roundi(point.x / TAIL_COLUMN)
			lowest[column] = maxf(float(lowest.get(column, 0.0)), crown - point.y)
	var uneven := false
	for column: int in lowest:
		var mirror := _tail_reach(lowest, -column * TAIL_COLUMN)
		uneven = uneven or (not is_nan(mirror) and float(lowest[column]) > mirror + 0.001)
	if not uneven:
		return mesh
	var to_hair := to_body.affine_inverse()
	return await _refit_mesh(mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		if point.z > -0.02:
			return vertex
		var own := _tail_reach(lowest, point.x)
		var mirror := _tail_reach(lowest, -point.x)
		if is_nan(own) or is_nan(mirror) or own <= mirror:
			return vertex
		var depth := crown - point.y
		var top := maxf(mirror - TAIL_BAND, NAPE_FROM)
		if depth <= top or mirror <= top:
			return vertex
		var even := mirror
		point.y = crown - remap(depth, top, own, top, even)
		return to_hair * point)


## The deepest reach of the hair at [param x], between the columns around it
## (NAN where no hair hangs that low).
static func _tail_reach(lowest: Dictionary, x: float) -> float:
	var left := floori(x / TAIL_COLUMN)
	var a := float(lowest.get(left, NAN))
	var b := float(lowest.get(left + 1, NAN))
	if is_nan(a) or is_nan(b):
		return b if is_nan(a) else a
	return lerpf(a, b, x / TAIL_COLUMN - left)


## How far [param point] stands off the skin, along the line from the head's
## centre, if it is hair behind the head below NAPE_FROM (NAN otherwise).
static func _nape_gap(scalp: TriangleMesh, center: Vector3, crown: float, point: Vector3) -> float:
	if point.y > crown - NAPE_FROM or point.z > -0.02:
		return NAN
	var radial := (point - center).normalized()
	var hit := scalp.intersect_ray(center + radial, -radial)
	if hit.is_empty():
		return NAN
	return (point - (hit["position"] as Vector3)).dot(radial)


## Long hair hanging down the back sank into the top and its ends looked hacked
## off where the fabric cut through them. Below the neck, behind the body, hair
## stays BACK_CLEARANCE behind the skin (room for the top), eased so its layers
## keep their order. Only the middle of the back is moved, fading out toward
## the shoulders over BACK_SPAN (|x|): there the sheet curls forward around
## them, and flattening that curl against the back folded it over itself.
const BACK_CLEARANCE := 0.028
const BACK_SOFT := 0.01
const BACK_SPAN := Vector2(0.10, 0.15)
static func _off_back(torso: TriangleMesh, point: Vector3, crown: float) -> Vector3:
	if point.y > crown - 0.24 or point.z > 0.04:
		return point
	var hit := torso.intersect_ray(Vector3(point.x, point.y, -0.6), Vector3.BACK)
	if hit.is_empty():
		return point
	var limit := (hit["position"] as Vector3).z - BACK_CLEARANCE
	var room := limit - point.z
	if room >= BACK_SOFT:
		return point
	var eased := BACK_SOFT * (0.5 + 0.5 * exp(2.0 * (room - BACK_SOFT) / BACK_SOFT))
	var fade := smoothstep(crown - 0.24, crown - 0.30, point.y)
	fade *= 1.0 - smoothstep(BACK_SPAN.x, BACK_SPAN.y, absf(point.x))
	point.z = lerpf(point.z, limit - eased, fade)
	return point


## The body and every top [param sex] can wear, as one surface in body space: from
## behind, the first one met is the outside of the bulkiest top there.
func _clothed_back(sex: String) -> TriangleMesh:
	var faces := _body_mesh.get_faces()
	var to_body := _relative(_body, self).affine_inverse() * _relative(_skeleton, self)
	for id: int in options(sex, "top"):
		var scene := load(wardrobe_path(sex, "top", id)) as PackedScene
		if scene == null:
			continue
		var source := scene.instantiate()
		var piece := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var rig := piece.get_node(piece.skeleton) as Skeleton3D
		var placed := to_body * _relative(rig, source).affine_inverse() * _relative(piece, source)
		for face in piece.mesh.get_faces():
			faces.append(placed * face)
		source.free()
	var surface := TriangleMesh.new()
	surface.create_from_faces(faces)
	return surface


## Long hair's sides curl forward around the shoulders, and there the shoulders of
## the tops covered them: from behind, its ends looked hacked off. What any top
## covers there is moved back, CLOTH_CLEARANCE behind it, by one smooth push over
## the back: the most any nearby point needs, less BACK_SLOPE per metre away across
## and down. Moved each to its own spot, the curl flattened and folded over itself;
## pushed the whole way between arm and chest, the ends flared out in profile, so
## no spot asks for more than CLOTH_PUSH_MAX.
const CLOTH_CLEARANCE := 0.010
const CLOTH_PUSH_MAX := 0.03
const BACK_GRID := 0.02
const BACK_SLOPE := Vector2(0.6, 0.3)
static func _clear_clothes(mesh: ArrayMesh, clothes: TriangleMesh, to_body: Transform3D, crown: float) -> ArrayMesh:
	var needs := {}  # grid cell (x, y) -> push needed there
	var points: Array[PackedVector3Array] = []
	for surface in mesh.get_surface_count():
		var placed := PackedVector3Array()
		for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point := to_body * vertex
			placed.append(point)
			if point.y > crown - 0.30 or point.z > 0.04:
				continue
			var hit := clothes.intersect_ray(Vector3(point.x, point.y, -0.6), Vector3.BACK)
			if hit.is_empty():
				continue
			var need := point.z - ((hit["position"] as Vector3).z - CLOTH_CLEARANCE)
			if need > 0.0:
				var cell := Vector2i(roundi(point.x / BACK_GRID), roundi(point.y / BACK_GRID))
				needs[cell] = maxf(float(needs.get(cell, 0.0)), minf(need, CLOTH_PUSH_MAX))
		points.append(placed)
	if needs.is_empty():
		return mesh
	var to_hair := to_body.affine_inverse()
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var point := points[surface][i]
			var push := 0.0
			for cell: Vector2i in needs:
				var away := Vector2(point.x - cell.x * BACK_GRID, point.y - cell.y * BACK_GRID) * BACK_SLOPE
				push = maxf(push, float(needs[cell]) - away.length())
			if push <= 0.0:
				continue
			push *= smoothstep(crown - 0.24, crown - 0.30, point.y) * (1.0 - smoothstep(0.0, 0.04, point.z))
			point.z -= push
			vertices[i] = to_hair * point
		arrays[Mesh.ARRAY_VERTEX] = vertices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out


## Long hair ended at the shoulders. Below them it falls DRAPE_STRETCH times as far
## and follows the line of the clothed back: every strand at one height moves by the
## same amount, so the sheet keeps its shape. Followed strand by strand, its sides
## tore into spikes where the back gives way to the arms.
const DRAPE_FROM := 0.24
const DRAPE_STRETCH := 1.45
const DRAPE_STEP := 0.02
## The shoulder blades, below where the drape starts.
const DRAPE_BLADES := 0.26
const DRAPE_HALF_WIDTH := 0.06
const DRAPE_BEHIND := Vector2(-0.10, -0.02)
static func _drape_back(mesh: ArrayMesh, clothes: TriangleMesh, to_body: Transform3D, crown: float) -> ArrayMesh:
	var to_hair := to_body.affine_inverse()
	var start := crown - DRAPE_FROM
	# The back's depth down its middle, every DRAPE_STEP below the start.
	var back := PackedFloat32Array()
	for step in 40:
		var depth := INF
		for x: float in [-DRAPE_HALF_WIDTH, 0.0, DRAPE_HALF_WIDTH]:
			var hit := clothes.intersect_ray(Vector3(x, start - step * DRAPE_STEP, -0.6), Vector3.BACK)
			if not hit.is_empty():
				depth = minf(depth, (hit["position"] as Vector3).z)
		if not is_finite(depth):
			break
		back.append(depth)
	if back.size() < 2:
		return mesh
	# The hair already hangs clear of the neck's hollow: it follows the back only from
	# the shoulder blades down; followed from the neck, it humped out over them.
	var blades := mini(roundi(DRAPE_BLADES / DRAPE_STEP), back.size() - 1)
	for step in blades:
		back[step] = back[blades]
	var line := func(below: float) -> float:
		var at := clampf(below / DRAPE_STEP, 0.0, back.size() - 1.001)
		return lerpf(back[int(at)], back[int(at) + 1], at - int(at))
	return await _refit_mesh(mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		var below := start - point.y
		if below <= 0.0:
			return vertex
		# The locks beside the neck end on the shoulders: longer, they sank into them.
		var behind := 1.0 - smoothstep(DRAPE_BEHIND.x, DRAPE_BEHIND.y, point.z)
		# Grows smoothly from nothing, so no crease shows where it starts.
		var longer := below + (DRAPE_STRETCH - 1.0) * below * smoothstep(0.0, 0.15, below) * behind
		point.z += (float(line.call(longer)) - float(line.call(below))) * behind
		point.y = start - longer
		return to_hair * point)


## The female hair was fitted to the shorter head in the earlier export.
static func _female_lift(y: float, crown: float) -> float:
	return 0.043 * smoothstep(crown - 0.35, crown - 0.13, y)


## The hoodie's neckline stood a finger off the neck: through the gap its dark
## inside and the cut base of the neck showed. Its top band is drawn in toward
## the neck, keeping some of its thickness, and blends back into the shoulders.
const COLLAR_BAND := 0.04
const COLLAR_REACH := 0.11
## How far the skin under the neckline is drawn in towards the neck (see _mask_body).
const COLLAR_TUCK := 0.9
const COLLAR_SINK := 0.01
const COLLAR_NECK := 0.08
const COLLAR_TUCK_DEPTH := 0.2
const COLLAR_CLEARANCE := 0.006
const COLLAR_KEEP := 0.2
func _hug_collar(piece: MeshInstance3D) -> ArrayMesh:
	var neck := _body_mesh.generate_triangle_mesh()
	var to_body := _relative(_body, self).affine_inverse() * _relative(piece, self)
	var to_piece := to_body.affine_inverse()
	var highest := _highest(piece)
	# The neck inside the neckline stays drawn: hidden, its cut base showed.
	var hugged := await _refit_mesh(piece.mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		var hold := smoothstep(highest - COLLAR_BAND, highest - COLLAR_BAND * 0.3, point.y)
		if hold <= 0.0:
			return vertex
		var axis := Vector3(0.0, point.y, 0.0)
		var out := Vector3(point.x, 0.0, point.z)
		var reach := out.length()
		if reach < 0.001 or reach > COLLAR_REACH:
			return vertex
		out /= reach
		var hit := neck.intersect_ray(axis, out)
		if hit.is_empty():
			return vertex
		var skin := Vector2((hit["position"] as Vector3).x, (hit["position"] as Vector3).z).length() + COLLAR_CLEARANCE
		if reach <= skin:
			return vertex
		var drawn := lerpf(reach, skin + (reach - skin) * COLLAR_KEEP, hold)
		return to_piece * Vector3(out.x * drawn, point.y, out.z * drawn))
	var trimmed := _drop_lining(hugged, neck, to_body, highest - COLLAR_BAND)
	trimmed.set_meta(&"collar_y", highest - COLLAR_BAND)
	return trimmed


## The garment's highest point, in body space.
func _highest(piece: MeshInstance3D) -> float:
	var to_body := _relative(_body, self).affine_inverse() * _relative(piece, self)
	var highest := -INF
	for surface in piece.mesh.get_surface_count():
		for vertex: Vector3 in piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			highest = maxf(highest, (to_body * vertex).y)
	return highest


## The hoodie's lining sank inside the neck: its faces running up to the
## neckline cut through the skin as dark tips. Faces of the neckline's band with
## a corner inside the neck are dropped, so the neck shows down into the collar.
static func _drop_lining(mesh: ArrayMesh, neck: TriangleMesh, to_body: Transform3D, band: float) -> ArrayMesh:
	var trimmed := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var inside := PackedByteArray()
		inside.resize(vertices.size())
		for index in vertices.size():
			var point := to_body * vertices[index]
			var out := Vector3(point.x, 0.0, point.z)
			if point.y <= band or out.length() > COLLAR_REACH or out.length() < 0.001:
				continue
			var hit := neck.intersect_ray(Vector3(0.0, point.y, 0.0), out.normalized())
			if not hit.is_empty() and out.length() < Vector2((hit["position"] as Vector3).x, (hit["position"] as Vector3).z).length():
				inside[index] = 1
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for offset in range(0, indices.size(), 3):
			if inside[indices[offset]] == 0 and inside[indices[offset + 1]] == 0 and inside[indices[offset + 2]] == 0:
				kept.append_array([indices[offset], indices[offset + 1], indices[offset + 2]])
		arrays[Mesh.ARRAY_INDEX] = kept
		trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		trimmed.surface_set_material(surface, mesh.surface_get_material(surface))
	return trimmed


## The head the hair rests on. Under hair that hides them the ears are pressed
## into the side of the head: fitted over them, the hair bulged like headphones.
func _scalp(crown: float, flat_ears: bool) -> TriangleMesh:
	if not flat_ears:
		return _body_mesh.generate_triangle_mesh()
	var faces := _body_mesh.get_faces()
	for i in faces.size():
		var point := faces[i]
		if point.y > crown - EAR_BAND.y and point.y < crown - EAR_BAND.x and absf(point.x) > EAR_SIDE:
			faces[i] = Vector3(signf(point.x) * EAR_FLAT, point.y, point.z)
	var scalp := TriangleMesh.new()
	scalp.create_from_faces(faces)
	return scalp


## The wardrobe was skinned with the arms hanging by the hips, so the shirt's
## hem and the trousers' sides picked up hand and forearm weights: raising the
## arms tore the hem. Garment vertices that also follow the body drop their arm
## weights and share them among the other bones (the sleeves keep theirs).
func _drop_arm_weights(piece: MeshInstance3D, everywhere: bool) -> ArrayMesh:
	var arm := PackedByteArray()
	arm.resize(piece.skin.get_bind_count())
	for i in piece.skin.get_bind_count():
		var bone := String(piece.skin.get_bind_name(i))
		if bone.is_empty():
			bone = _skeleton.get_bone_name(piece.skin.get_bind_bone(i))
		arm[i] = 1 if bone.begins_with("clavicle") or bone.contains("arm") or bone.begins_with("hand") else 0
	var mesh := piece.mesh
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if not bones.is_empty():
			var per := bones.size() / vertices.size()
			var long := false
			if not everywhere:
				long = await _part_sleeves(arrays, arm, piece)
				weights = arrays[Mesh.ARRAY_WEIGHTS]
				bones = arrays[Mesh.ARRAY_BONES]
			else:
				_close_trousers(arrays, piece.transform)
				weights = arrays[Mesh.ARRAY_WEIGHTS]
				bones = arrays[Mesh.ARRAY_BONES]
			vertices = arrays[Mesh.ARRAY_VERTEX]
			if everywhere or _sleeve_end(piece) > SLEEVE_EDGE_LONG:
				# Trousers end over the foot: with a share of it, their edge tore into points.
				# A short sleeve bends exactly like the bare arm under it.
				if everywhere:
					_give_weights(piece, bones, weights, "foot", "shin")
				else:
					_bend_elbows(piece, vertices, bones, weights)
			for v in vertices.size():
				if v % FIT_BREATH == 0:
					await BuildPacer.breathe()
				var point := piece.transform * vertices[v]
				if not everywhere and point.y > TORSO_WEIGHT_TOP:
					continue
				var body := 0.0
				for k in per:
					if arm[bones[v * per + k]] == 0:
						body += weights[v * per + k]
				if body < 0.001 or body > 0.999:
					continue
				# Below the shoulder a vertex follows only its dominant group: mixed
				# ones stretched webs from the raised sleeve down to the waist.
				var keep_body := everywhere or body >= 0.5
				var total := body if keep_body else 1.0 - body
				for k in per:
					var i := v * per + k
					var is_arm := arm[bones[i]] == 1
					weights[i] = (0.0 if is_arm else weights[i] / total) if keep_body 						else (weights[i] / total if is_arm else 0.0)
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			arrays[Mesh.ARRAY_BONES] = bones
			if everywhere:
				await _soften_joint(arrays, piece, KNEE_BAND, KNEE_SIDE, KNEE_BONES)
			else:
				await _soften_joint(arrays, piece, ARMPIT_BAND, ARMPIT_SIDE, ARMPIT_BONES)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			mesh.surface_get_format(surface) & ~Mesh.ARRAY_FORMAT_VERTEX & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out


## The weights alone do not tell a sleeve from the side of the torso it hangs against: some
## sleeve points followed the waist and some waist points the forearm, and with the elbow
## bent the cloth between them stretched into shards and left holes in the sleeve. The
## fabric does tell them: under the armpit a sleeve and the torso are separate pieces.
## A torso point that follows the arm takes the weights of the nearest one that does not.
## The sleeve bends only at the elbow, the same all around (ELBOW_BEND metres above and
## below it): its own weights changed from point to point and folded it over. It is also
## cut at ELBOW_CUTS: some triangles ran from the elbow to the cuff beside an edge split in
## four, and with the elbow bent the seam between them opened. Writes [param arrays].
## A top whose sleeves end over SLEEVE_LONG has none to tell apart.
const SLEEVE_SIDE := 0.2
const SLEEVE_LONG := 1.2
const TROUSER_HEM := 0.2
const TROUSER_WIDTH := 0.086
const SLEEVE_EDGE := 0.004
const SLEEVE_EDGE_LONG := 1.05
const ELBOW_BEND := 0.11
const ELBOW_CREASE := 0.07
const ELBOW_CUTS := [-0.11, -0.075, -0.04, 0.0, 0.04, 0.075, 0.11]
const SEAM_GAP := 0.0015
const SEAM_SIDE := 0.08
func _part_sleeves(arrays: Array, arm: PackedByteArray, piece: MeshInstance3D) -> bool:
	var pose := piece.transform
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per := bones.size() / vertices.size()
	# Points in the same place are one; each has its height and its share of the arm.
	var points := PackedVector3Array()
	var weld := PackedInt32Array()
	var known := {}
	var follows := PackedByteArray()  # 1 when the arm leads the vertex
	for v in vertices.size():
		var point := pose * vertices[v]
		var key := Vector3i((point * 5000.0).round())
		if not known.has(key):
			known[key] = points.size()
			points.append(point)
		weld.append(known[key])
		var share := 0.0
		for k in per:
			if arm[bones[v * per + k]] == 1:
				share += weights[v * per + k]
		follows.append(1 if share > 0.5 else 0)
	await BuildPacer.breathe()
	var faces: Array[Vector4] = []  # [top height, three points], lowest first
	for i in range(0, indices.size(), 3):
		var a := weld[indices[i]]
		var b := weld[indices[i + 1]]
		var c := weld[indices[i + 2]]
		faces.append(Vector4(maxf(points[a].y, maxf(points[b].y, points[c].y)), a, b, c))
	faces.sort_custom(func(one: Vector4, other: Vector4) -> bool: return one.x < other.x)
	await BuildPacer.breathe()
	var hem := _lowest_point(points, func(point: Vector3) -> bool: return absf(point.x) < 0.1)
	var part := PackedByteArray()  # 0 not told apart, 1 torso, 2 sleeve
	part.resize(points.size())
	for side: float in [1.0, -1.0]:
		var cuff := _lowest_point(points, func(point: Vector3) -> bool: return point.x * side > SLEEVE_SIDE)
		if hem < 0 or cuff < 0 or points[cuff].y > SLEEVE_LONG:
			continue
		# Sew the faces from the bottom up until the sleeve meets the torso: the armpit.
		var pieces := _sew(faces, points.size(), hem, cuff, TORSO_WEIGHT_TOP)
		await BuildPacer.breathe()
		var armpit: float = pieces[0]
		var roots: PackedInt32Array = pieces[1]
		for i in points.size():
			if points[i].y < armpit and points[i].x * side > 0.0:
				part[i] = 2 if roots[i] == roots[cuff] else 1
	var binds := {}
	for i in piece.skin.get_bind_count():
		binds[String(piece.skin.get_bind_name(i))] = i
	var has_sleeves := 2 in part
	if has_sleeves:
		_close_seams(arrays, points, weld, part, follows)
		await BuildPacer.breathe()
	if has_sleeves:
		# Only the sleeves' own triangles are gone through for each cut.
		var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var others := PackedInt32Array()
		var sleeves := PackedInt32Array()
		for i in range(0, all.size(), 3):
			var triangle := all.slice(i, i + 3)
			if part[weld[triangle[0]]] == 2 or part[weld[triangle[1]]] == 2 or part[weld[triangle[2]]] == 2:
				sleeves.append_array(triangle)
			else:
				others.append_array(triangle)
		arrays[Mesh.ARRAY_INDEX] = sleeves
		var elbow := _skeleton.get_bone_global_rest(_skeleton.find_bone("forearm.L")).origin.y
		for cut: float in ELBOW_CUTS:
			_cut_sleeve(arrays, points, weld, part, elbow + cut)
		others.append_array(arrays[Mesh.ARRAY_INDEX])
		arrays[Mesh.ARRAY_INDEX] = others
		# The cloth beside the sleeves was not cut: its edges are split at the new points.
		follows.resize(weld.size())
		_close_seams(arrays, points, weld, part, follows)
		_fill_holes(arrays, points, weld)
		await BuildPacer.breathe()
	vertices = arrays[Mesh.ARRAY_VERTEX]
	bones = arrays[Mesh.ARRAY_BONES]
	weights = arrays[Mesh.ARRAY_WEIGHTS]
	follows.resize(vertices.size())
	var torso := PackedInt32Array()
	for v in vertices.size():
		if part[weld[v]] == 1 and follows[v] == 0:
			torso.append(v)
	for v in vertices.size():
		var point := points[weld[v]]
		if part[weld[v]] != 1:
			if part[weld[v]] == 0 and (follows[v] == 0 or not has_sleeves):
				continue
			var side := "L" if point.x > 0.0 else "R"
			if not binds.has("upper_arm." + side) or not binds.has("forearm." + side):
				continue
			var elbow := _skeleton.get_bone_global_rest(_skeleton.find_bone("forearm." + side)).origin.y
			var below := 1.0 - smoothstep(elbow - ELBOW_BEND, elbow + ELBOW_BEND, point.y)
			# Over the armpit only the arm's own share bends, with the same curve: the sleeve
			# made a step where one rule gave way to the other.
			var rest := {}
			var bends := 1.0 if part[weld[v]] == 2 else 0.0
			if part[weld[v]] == 0:
				for k in per:
					var bone: int = bones[v * per + k]
					var name_text := String(piece.skin.get_bind_name(bone))
					if name_text.contains("arm.") or name_text.begins_with("hand"):
						bends += weights[v * per + k]
					elif weights[v * per + k] > 0.0:
						rest[bone] = weights[v * per + k]
			var total := bends
			var order := rest.keys()
			order.sort_custom(func(a: int, b: int) -> bool: return rest[a] > rest[b])
			order.resize(mini(order.size(), per - 2))
			for bone: int in order:
				total += rest[bone]
			for k in per:
				bones[v * per + k] = 0
				weights[v * per + k] = 0.0
				if k < 2:
					bones[v * per + k] = binds[("forearm." if k == 0 else "upper_arm.") + side]
					weights[v * per + k] = bends * (below if k == 0 else 1.0 - below) / total
				elif k - 2 < order.size():
					bones[v * per + k] = order[k - 2]
					weights[v * per + k] = rest[order[k - 2]] / total
		elif part[weld[v]] == 1 and follows[v] == 1:
			var best := -1
			var best_distance := INF
			for other in torso:
				var distance := points[weld[other]].distance_squared_to(point)
				if distance < best_distance:
					best_distance = distance
					best = other
			if best >= 0:
				for k in per:
					bones[v * per + k] = bones[best * per + k]
					weights[v * per + k] = weights[best * per + k]
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	return has_sleeves


## The body with its elbows bent by the sleeves' own curve (see _bend_elbows).
func _bent_body() -> ArrayMesh:
	var source := _body.mesh
	var out := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		_bend_elbows(_body, arrays[Mesh.ARRAY_VERTEX], bones, weights)
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			source.surface_get_format(surface) & ~Mesh.ARRAY_FORMAT_VERTEX & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(surface, source.surface_get_material(surface))
	return out


## Splits the arm's share of every point between the upper arm and the forearm by its
## height alone (ELBOW_BEND). The model's own split changed from point to point: the bent
## elbow folded into a spike, and the skin came out through a short sleeve.
func _bend_elbows(piece: MeshInstance3D, vertices: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	var per := bones.size() / vertices.size()
	var upper := {}
	var lower := {}
	for i in piece.skin.get_bind_count():
		var name_text := String(piece.skin.get_bind_name(i))
		if name_text.is_empty():
			name_text = _skeleton.get_bone_name(piece.skin.get_bind_bone(i))
		if name_text.begins_with("upper_arm."):
			upper[name_text.right(1)] = i
		elif name_text.begins_with("forearm."):
			lower[name_text.right(1)] = i
	var elbow := _skeleton.get_bone_global_rest(_skeleton.find_bone("forearm.L")).origin.y
	for v in vertices.size():
		var point := piece.transform * vertices[v]
		var side := "L" if point.x > 0.0 else "R"
		var share := 0.0
		for k in per:
			var i := v * per + k
			if weights[i] > 0.0 and (bones[i] == upper[side] or bones[i] == lower[side]):
				share += weights[i]
				weights[i] = 0.0
		if share < 0.001:
			continue
		# The crease in front forms lower, clear of a short sleeve's edge.
		var middle := elbow - ELBOW_CREASE * clampf((point.z + 0.02) / 0.05, 0.0, 1.0)
		var below := 1.0 - smoothstep(middle - ELBOW_BEND, middle + ELBOW_BEND, point.y)
		for part: Array in [[lower[side], share * below], [upper[side], share * (1.0 - below)]]:
			if part[1] <= 0.0:
				continue
			# In an empty place, or over the lightest bone.
			var place := 0
			for k in per:
				if weights[v * per + k] < weights[v * per + place]:
					place = k
			bones[v * per + place] = part[0]
			weights[v * per + place] = part[1]
		var total := 0.0
		for k in per:
			total += weights[v * per + k]
		for k in per:
			weights[v * per + k] /= total


## Height where the sleeves of [param top] end.
static func _sleeve_end(top: MeshInstance3D) -> float:
	var low := INF
	for surface in top.mesh.get_surface_count():
		for vertex: Vector3 in top.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			var point := top.transform * vertex
			if absf(point.x) > SLEEVE_SIDE:
				low = minf(low, point.y)
	return low


## Gives the weights on the bones named [param from] (and the ones past it) to [param to]'s,
## on the same side.
static func _give_weights(piece: MeshInstance3D, bones: PackedInt32Array, weights: PackedFloat32Array, from: String, to: String) -> void:
	var heirs := {}
	for i in piece.skin.get_bind_count():
		var name_text := String(piece.skin.get_bind_name(i))
		if name_text.begins_with(from) or (from == "foot" and name_text.begins_with("toe")):
			for other in piece.skin.get_bind_count():
				if String(piece.skin.get_bind_name(other)) == to + name_text.right(2):
					heirs[i] = other
	for k in bones.size():
		if weights[k] > 0.0 and heirs.has(bones[k]):
			bones[k] = heirs[bones[k]]


## Eases the weights of a garment around a joint (the points at [param band] heights, from
## [param from_side] out): the cloth went from following one bone to following the next in a
## single point, and bent it showed a step there. Each point takes in its neighbours',
## the nearest the most: points a millimetre apart with other weights crossed over.
const ARMPIT_BAND := Vector2(1.08, 1.34)
const ARMPIT_SIDE := 0.06
const ARMPIT_BONES := ["upper_arm", "forearm", "clavicle", "chest", "spine", "pelvis", "neck", "thigh"]
const KNEE_BAND := Vector2(0.33, 0.72)
const KNEE_SIDE := 0.02
const KNEE_BONES := ["thigh", "shin", "pelvis", "spine"]
const JOINT_TURNS := 20
func _soften_joint(arrays: Array, piece: MeshInstance3D, band: Vector2, from_side: float, joint: Array) -> void:
	var pose := piece.transform
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var per := bones.size() / vertices.size()
	# The weights of a point as two Vector4: one place per bone, the same for both sides.
	var lane_of := PackedInt32Array()
	var bone_at := {}  # [place, side] -> bone
	for i in piece.skin.get_bind_count():
		var name_text := String(piece.skin.get_bind_name(i))
		var stem := name_text.trim_suffix(".L").trim_suffix(".R")
		if stem in joint:
			var lane := joint.find(stem)
			lane_of.append(lane)
			if name_text != stem:
				bone_at[Vector2i(lane, 0 if name_text.ends_with(".L") else 1)] = i
			else:
				bone_at[Vector2i(lane, 0)] = i
				bone_at[Vector2i(lane, 1)] = i
		else:
			lane_of.append(-1)
	var known := {}
	var weld := PackedInt32Array()
	var first := PackedVector4Array()
	var second := PackedVector4Array()
	var moves := PackedByteArray()
	var places := PackedVector3Array()
	for v in vertices.size():
		var point := pose * vertices[v]
		var key := Vector3i((point * 5000.0).round())
		if not known.has(key):
			known[key] = moves.size()
			places.append(point)
			var low := Vector4.ZERO
			var high := Vector4.ZERO
			for k in per:
				var lane := lane_of[bones[v * per + k]]
				if lane >= 4:
					high[lane - 4] += weights[v * per + k]
				elif lane >= 0:
					low[lane] += weights[v * per + k]
			first.append(low)
			second.append(high)
			moves.append(1 if point.y > band.x and point.y < band.y and absf(point.x) > from_side else 0)
		weld.append(known[key])
	await BuildPacer.breathe()
	var sets := {}  # point that moves -> its neighbours
	for i in range(0, indices.size(), 3):
		var a := weld[indices[i]]
		var b := weld[indices[i + 1]]
		var d := weld[indices[i + 2]]
		if moves[a] + moves[b] + moves[d] == 0 or a == b or b == d or a == d:
			continue
		for at: int in [a, b, d]:
			if moves[at] == 1:
				var mine: Dictionary = sets.get_or_add(at, {})
				for other: int in [a, b, d]:
					if other != at:
						mine[other] = true
	var movers := PackedInt32Array(sets.keys())
	var near: Array[PackedInt32Array] = []
	var pulls: Array[PackedFloat32Array] = []  # how much of each neighbour, adding up to a half
	for at in movers:
		var others := PackedInt32Array(sets[at].keys())
		var pull := PackedFloat32Array()
		var all := 0.0
		for other in others:
			pull.append(1.0 / (places[at].distance_to(places[other]) + 0.001))
			all += pull[-1]
		for n in pull.size():
			pull[n] *= 0.5 / all
		near.append(others)
		pulls.append(pull)
	for turn in JOINT_TURNS:
		await BuildPacer.breathe()
		var was_first := first.duplicate()
		var was_second := second.duplicate()
		for n in movers.size():
			var low := Vector4.ZERO
			var high := Vector4.ZERO
			var others := near[n]
			var pull := pulls[n]
			for k in others.size():
				low += was_first[others[k]] * pull[k]
				high += was_second[others[k]] * pull[k]
			var at := movers[n]
			first[at] = was_first[at] * 0.5 + low
			second[at] = was_second[at] * 0.5 + high
	for v in vertices.size():
		var at := weld[v]
		if not sets.has(at):
			continue
		var side := 0 if (pose * vertices[v]).x > 0.0 else 1
		var order: Array[Vector2] = []  # [share, place], heaviest first
		for lane in joint.size():
			var share := first[at][lane] if lane < 4 else second[at][lane - 4]
			if share > 0.001 and bone_at.has(Vector2i(lane, side)):
				order.append(Vector2(-share, lane))
		if order.is_empty():
			continue
		order.sort()
		order.resize(mini(order.size(), per))
		var total := 0.0
		for entry in order:
			total -= entry.x
		for k in per:
			bones[v * per + k] = bone_at[Vector2i(int(order[k].y), side)] if k < order.size() else 0
			weights[v * per + k] = -order[k].x / total if k < order.size() else 0.0
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights


static func _lowest_point(points: PackedVector3Array, wanted: Callable) -> int:
	var lowest := -1
	for i in points.size():
		if (lowest < 0 or points[i].y < points[lowest].y) and wanted.call(points[i]):
			lowest = i
	return lowest


## The modeled cloth has edges left open beside others split in several points: together
## at rest, they part as soon as the body bends and the skin shows through. Every open edge
## is split at the open points that lie on it (SEAM_GAP), which lend it their weights; a
## sleeve is never joined to the torso. The new vertices are added to
## [param weld] and [param follows] (see _part_sleeves).
static func _close_seams(arrays: Array, points: PackedVector3Array, weld: PackedInt32Array,
		part: PackedByteArray, follows: PackedByteArray, from_side: float = SEAM_SIDE) -> void:
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	var indices := PackedInt32Array()
	for i in range(0, all.size(), 3):
		var triangle := all.slice(i, i + 3)
		if maxf(absf(points[weld[triangle[0]]].x), maxf(absf(points[weld[triangle[1]]].x), absf(points[weld[triangle[2]]].x))) > from_side:
			indices.append_array(triangle)
		else:
			kept.append_array(triangle)
	for pass_index in 3:
		var count := weld.size()
		var uses := {}
		for i in range(0, indices.size(), 3):
			for k in 3:
				var a := weld[indices[i + k]]
				var b := weld[indices[i + (k + 1) % 3]]
				var edge := Vector2i(mini(a, b), maxi(a, b))
				uses[edge] = int(uses.get(edge, 0)) + 1
		var vertex_of := {}
		for v in count:
			vertex_of[weld[v]] = v
		var ends := {}
		for edge: Vector2i in uses:
			if uses[edge] == 1 and edge.x != edge.y:
				ends[edge.x] = true
				ends[edge.y] = true
		var order: Array[Vector2] = []  # [height, point], lowest first
		for at: int in ends:
			order.append(Vector2(points[at].y, at))
		order.sort()
		var heights := PackedFloat32Array()
		var open := PackedInt32Array()
		var places := PackedVector3Array()
		for entry in order:
			heights.append(entry.x)
			open.append(vertex_of[int(entry.y)])
			places.append(points[int(entry.y)])
		var pairs: Array[Vector2i] = []
		var ratios := PackedFloat32Array()
		var mates := PackedInt32Array()
		var out := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var split := false
			for k in 3:
				var a := indices[i + k]
				var b := indices[i + (k + 1) % 3]
				var edge := Vector2i(mini(weld[a], weld[b]), maxi(weld[a], weld[b]))
				if edge.x == edge.y or uses[edge] != 1:
					continue
				var on := _points_on(open, places, heights, points[weld[a]], points[weld[b]])
				var parts := part[weld[a]] | part[weld[b]]
				on = on.filter(func(entry: Vector2) -> bool: return parts | part[weld[int(entry.y)]] != 3)
				if on.is_empty():
					continue
				var apex := indices[i + (k + 2) % 3]
				var last := a
				for entry in on:
					var made := count + pairs.size()
					pairs.append(Vector2i(a, b))
					ratios.append(entry.x)
					mates.append(int(entry.y))
					out.append_array([last, made, apex])
					last = made
				out.append_array([last, b, apex])
				split = true
				break
			if not split:
				out.append_array([indices[i], indices[i + 1], indices[i + 2]])
		if pairs.is_empty():
			break
		_add_between(arrays, pairs, ratios, mates)
		for mate in mates:
			weld.append(weld[mate])
			follows.append(follows[mate])
		indices = out
	kept.append_array(indices)
	arrays[Mesh.ARRAY_INDEX] = kept


## The same seams in the trousers (they opened at the bent knee).
static func _close_trousers(arrays: Array, pose: Transform3D) -> void:
	var points := PackedVector3Array()
	var weld := PackedInt32Array()
	var known := {}
	for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var point := pose * vertex
		var key := Vector3i((point * 5000.0).round())
		if not known.has(key):
			known[key] = points.size()
			points.append(point)
		weld.append(known[key])
	var part := PackedByteArray()
	part.resize(points.size())
	var follows := PackedByteArray()
	follows.resize(weld.size())
	_close_seams(arrays, points, weld, part, follows, -1.0)
	# A level hem, a little wider: three of its points were dented and the shoe came out
	# through it, so it looked torn.
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var low := INF
	for point in points:
		low = minf(low, point.y)
	if low < TROUSER_HEM:
		for v in vertices.size():
			var point := points[weld[v]]
			if point.y > low + 0.06:
				continue
			var out := Vector3(point.x - 0.09 * signf(point.x), 0.0, point.z - 0.012)
			var flare := 1.0 - smoothstep(low + 0.02, low + 0.06, point.y)
			point += out.normalized() * maxf(0.006, TROUSER_WIDTH - out.length()) * flare
			if point.y < low + 0.02:
				point.y = low
			vertices[v] = pose.affine_inverse() * point
		arrays[Mesh.ARRAY_VERTEX] = vertices


## The modeled armpit has a gap between sleeve and torso, seen as soon as the arm goes up:
## each small open ring there is covered.
const HOLE_HEIGHTS := Vector2(1.0, 1.3)
const HOLE_EDGES := 40
static func _fill_holes(arrays: Array, points: PackedVector3Array, weld: PackedInt32Array) -> void:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uses := {}
	for i in range(0, indices.size(), 3):
		for k in 3:
			var a := weld[indices[i + k]]
			var b := weld[indices[i + (k + 1) % 3]]
			var edge := Vector2i(mini(a, b), maxi(a, b))
			uses[edge] = int(uses.get(edge, 0)) + 1
	var next := {}  # point -> [point, vertex] at the other end of each open edge
	for i in range(0, indices.size(), 3):
		for k in 3:
			var from := indices[i + k]
			var to := indices[i + (k + 1) % 3]
			var edge := Vector2i(mini(weld[from], weld[to]), maxi(weld[from], weld[to]))
			if edge.x == edge.y or uses[edge] != 1:
				continue
			for at in [weld[from], weld[to]]:
				var place := points[at]
				if absf(place.x) < 0.1 or place.y < HOLE_HEIGHTS.x or place.y > HOLE_HEIGHTS.y:
					edge = Vector2i(-1, -1)
			if edge.x >= 0:
				(next.get_or_add(weld[from], []) as Array).append([weld[to], to])
				(next.get_or_add(weld[to], []) as Array).append([weld[from], from])
	var filled := PackedInt32Array()
	for start: int in next:
		while not (next[start] as Array).is_empty():
			var ring := PackedInt32Array()
			var at := start
			while ring.size() < HOLE_EDGES and not (next[at] as Array).is_empty():
				var step: Array = (next[at] as Array).pop_back()
				var back: Array = next[step[0]]
				for n in back.size():
					if back[n][0] == at:
						back.remove_at(n)
						break
				ring.append(step[1])
				at = step[0]
				if at == start:
					break
			if at != start:
				continue
			for n in range(1, ring.size() - 1):
				filled.append_array([ring[0], ring[n], ring[n + 1]])
	indices.append_array(filled)
	arrays[Mesh.ARRAY_INDEX] = indices


## The [param open] points (with their places, by height) inside the segment, as
## [place along it 0-1, point], in order.
static func _points_on(open: PackedInt32Array, places: PackedVector3Array, heights: PackedFloat32Array, from: Vector3, to: Vector3) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var way := to - from
	var length := way.length()
	if length < SEAM_GAP * 2.0:
		return found
	way /= length
	for n in range(heights.bsearch(minf(from.y, to.y) - SEAM_GAP), heights.bsearch(maxf(from.y, to.y) + SEAM_GAP)):
		var offset := places[n] - from
		var along := offset.dot(way)
		if along > SEAM_GAP and along < length - SEAM_GAP and (offset - way * along).length_squared() < SEAM_GAP * SEAM_GAP:
			found.append(Vector2(along / length, open[n]))
	found.sort()
	return found


## Adds to every array one vertex between each of [param pairs]; with [param mates], the
## new one takes the place, the weights and the shading of that vertex.
static func _add_between(arrays: Array, pairs: Array[Vector2i], ratios: PackedFloat32Array, mates := PackedInt32Array()) -> void:
	var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for kind in Mesh.ARRAY_INDEX:
		if arrays[kind] == null or arrays[kind].is_empty():
			continue
		var list: Variant = arrays[kind]
		var per: int = list.size() / count
		var whole: bool = kind == Mesh.ARRAY_BONES or kind == Mesh.ARRAY_WEIGHTS
		for n in pairs.size():
			for k in per:
				var from: Variant = list[pairs[n].x * per + k]
				if not mates.is_empty() and (whole or kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT]):
					list.append(list[mates[n] * per + k])
				elif whole or (kind == Mesh.ARRAY_TANGENT and k == 3):
					list.append(from)  # a sleeve's own weights are written afterwards
				else:
					list.append(lerp(from, list[pairs[n].y * per + k], ratios[n]))
		arrays[kind] = list


## Cuts the triangles where they cross [param height]: the
## new points go at the end of every array, of [param points], [param weld] and [param part].
static func _cut_sleeve(arrays: Array, points: PackedVector3Array, weld: PackedInt32Array,
		part: PackedByteArray, height: float) -> void:
	var count := weld.size()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cuts := {}  # edge -> its new vertex
	var pairs: Array[Vector2i] = []
	var ratios := PackedFloat32Array()
	var out := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var alone := -1  # the corner with the other two on the far side of the cut
		var above := 0
		for k in 3:
			if points[weld[indices[i + k]]].y > height:
				above += 1
		if above == 1 or above == 2:
			for k in 3:
				if (points[weld[indices[i + k]]].y > height) == (above == 1):
					alone = k
		if alone < 0:
			out.append_array([indices[i], indices[i + 1], indices[i + 2]])
			continue
		var a := indices[i + alone]
		var b := indices[i + (alone + 1) % 3]
		var c := indices[i + (alone + 2) % 3]
		var made := PackedInt32Array()
		for other: int in [b, c]:
			var edge := Vector2i(mini(a, other), maxi(a, other))
			if not cuts.has(edge):
				cuts[edge] = count + pairs.size()
				pairs.append(edge)
				ratios.append(inverse_lerp(points[weld[edge.x]].y, points[weld[edge.y]].y, height))
			made.append(cuts[edge])
		out.append_array([a, made[0], made[1], made[0], b, c, made[0], c, made[1]])
	if pairs.is_empty():
		return
	_add_between(arrays, pairs, ratios)
	for n in pairs.size():
		weld.append(points.size())
		points.append(points[weld[pairs[n].x]].lerp(points[weld[pairs[n].y]], ratios[n]))
		part.append(2)
	arrays[Mesh.ARRAY_INDEX] = out


## Joins [param faces] (lowest first) into pieces until points [param one] and
## [param other] would share one, or past [param limit]. Returns that height and the
## piece of every point.
static func _sew(faces: Array[Vector4], count: int, one: int, other: int, limit: float) -> Array:
	var parent := PackedInt32Array(range(count))
	var height := limit
	for face in faces:
		if face.x >= limit:
			break
		var a := _piece_of(parent, int(face.y))
		var b := _piece_of(parent, int(face.z))
		var c := _piece_of(parent, int(face.w))
		var first := _piece_of(parent, one)
		var last := _piece_of(parent, other)
		if first != last and first in [a, b, c] and last in [a, b, c]:
			height = face.x
			break
		parent[b] = a
		parent[c] = a
	for i in count:
		parent[i] = _piece_of(parent, i)
	return [height, parent]


static func _piece_of(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		i = parent[i]
	return i


## Long sleeves were modeled down to the knuckles: only a stub of each hand
## showed under the cuff. The sleeve's last stretch is pressed up so the cuff
## ends at the wrist, keeping its shape, and that stretch follows the forearm
## alone so the cuff does not fold with the hand.
## The sleeve only reaches the knuckles on the outside: facing the body it ends at
## the wrist, where it meets the hem. Each direction around the forearm is pressed
## up from where the sleeve ends there, so the cuff ends level at the wrist; pressed
## from the knuckles everywhere, its inner side rose 5 cm up the forearm and the skin
## showed in a wedge under it.
const CUFF_ABOVE_WRIST := 0.006
const CUFF_BAND := 0.14
const CUFF_CLEARANCE := 0.014
## Directions around the forearm sampled for the sleeve's end, and how fast (m per
## radian) the end may rise between them: steep enough to follow the sleeve from the
## knuckles to the wrist, so every point of its rim lands on the cuff line.
const CUFF_DIRECTIONS := 72
const CUFF_END_SLOPE := 0.15
## The cuff's own pleat, pressed up, folded over itself: its turned faces showed as a
## dark slit and its corners as tabs. The sleeve's last CUFF_SHELL metres ease onto
## one round shell, smoothed over CUFF_SHELL_SPREAD radians around the forearm;
## points within CUFF_SNAP of the cuff line join it, and faces turned inward go.
const CUFF_SHELL := 0.08
const CUFF_SHELL_SPREAD := 0.45
const CUFF_SNAP := 0.016
## The arm skin hidden under long sleeves: from just above the wrist to the
## shoulder (below the neck), out at the arms' side of the body.
const ARM_HIDE_ABOVE_WRIST := 0.008
const ARM_HIDE_BELOW_CROWN := 0.36
const ARM_SIDE := 0.15
func _lift_cuffs(piece: MeshInstance3D) -> ArrayMesh:
	var forearm := {}
	# Each forearm's axis, elbow to wrist, by side: the cuff slides along it.
	var axes := {}
	var hand := PackedByteArray()
	hand.resize(piece.skin.get_bind_count())
	var wrist := -INF
	for i in piece.skin.get_bind_count():
		var bone := String(piece.skin.get_bind_name(i))
		if bone.is_empty():
			bone = _skeleton.get_bone_name(piece.skin.get_bind_bone(i))
		if bone.begins_with("hand"):
			hand[i] = 1
			var at := _skeleton.find_bone(bone)
			wrist = maxf(wrist, _skeleton.get_bone_global_rest(at).origin.y)
			axes[bone.right(1)] = [_skeleton.get_bone_global_rest(_skeleton.get_bone_parent(at)).origin,
				_skeleton.get_bone_global_rest(at).origin]
		elif bone.begins_with("forearm"):
			forearm[bone.right(1)] = i
	var mesh := piece.mesh
	if wrist == -INF or forearm.is_empty():
		return mesh
	var target := wrist + CUFF_ABOVE_WRIST
	var to_mesh := piece.transform.affine_inverse()
	# The forearm's skin near the new cuff, to keep the sleeve outside it.
	var skin := TriangleMesh.new()
	var skin_faces := PackedVector3Array()
	var body_pose := _relative(_skeleton, self).affine_inverse() * _relative(_body, self)
	for face in _body_mesh.get_faces():
		skin_faces.append(body_pose * face)
	skin.create_from_faces(skin_faces)
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if bones.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(surface, mesh.surface_get_material(surface))
			continue
		var per := bones.size() / vertices.size()
		var sleeve := PackedByteArray()
		sleeve.resize(vertices.size())
		var lowest := INF
		for v in vertices.size():
			var arm := 0.0
			for k in per:
				var name := String(piece.skin.get_bind_name(bones[v * per + k]))
				if name.begins_with("forearm") or name.begins_with("hand"):
					arm += weights[v * per + k]
			if arm > 0.5:
				sleeve[v] = 1
				lowest = minf(lowest, (piece.transform * vertices[v]).y)
		var top := target + CUFF_BAND
		if lowest < target:
			# Where the sleeve ends, per side and direction: [angle, height] of the
			# lowest point in each of CUFF_DIRECTIONS slices around the forearm.
			var ends := {}
			for v in vertices.size():
				if sleeve[v] == 0:
					continue
				var point := piece.transform * vertices[v]
				var side := "L" if point.x > 0.0 else "R"
				if point.y >= top or not axes.has(side):
					continue
				var angle := _around_forearm(point, axes[side])
				var slice := posmod(int(floor((angle + PI) / TAU * CUFF_DIRECTIONS)), CUFF_DIRECTIONS)
				var found: Dictionary = ends.get(side, {})
				if not found.has(slice) or point.y < (found[slice] as Vector2).y:
					found[slice] = Vector2(angle, point.y)
				ends[side] = found
			for v in vertices.size():
				if sleeve[v] == 0:
					continue
				var point := piece.transform * vertices[v]
				if point.y >= top:
					continue
				var side := "L" if point.x > 0.0 else "R"
				var end := lowest
				if ends.has(side):
					# The lower envelope of the slices' ends: never above the point
					# itself, so its own column's end lands on the cuff line.
					var angle := _around_forearm(point, axes[side])
					end = point.y
					for found: Vector2 in (ends[side] as Dictionary).values():
						end = minf(end, found.y + CUFF_END_SLOPE * absf(angle_difference(angle, found.x)))
				var lifted := remap(point.y, end, top, target, top)
				if lifted < target + CUFF_SNAP:
					lifted = target
				if axes.has(side):
					# The arm leans out toward the hand: moved up, the cuff also
					# moves in with the forearm, or the skin pokes through it.
					var elbow: Vector3 = axes[side][0]
					var joint: Vector3 = axes[side][1]
					var from := elbow.lerp(joint, inverse_lerp(elbow.y, joint.y, point.y))
					var to := elbow.lerp(joint, inverse_lerp(elbow.y, joint.y, lifted))
					point.x += to.x - from.x
					point.z += to.z - from.z
					# Out from the forearm's axis, past its skin.
					var center := Vector3(to.x, lifted, to.z)
					var away := Vector3(point.x - center.x, 0.0, point.z - center.z)
					if away.length() > 0.001:
						var hit := skin.intersect_ray(center, away.normalized())
						if not hit.is_empty():
							var reach := Vector2((hit["position"] as Vector3).x - center.x, (hit["position"] as Vector3).z - center.z).length() + CUFF_CLEARANCE
							if away.length() < reach:
								away = away.normalized() * reach
								point.x = center.x + away.x
								point.z = center.z + away.z
				point.y = lifted
				vertices[v] = to_mesh * point
				if lifted < target + CUFF_SHELL and forearm.has(side):
					# The cuff is one stiff ring on the forearm: with a share of the elbow
					# left in some of its points it opened in slits when the arm bent.
					for k in per:
						bones[v * per + k] = int(forearm[side])
						weights[v * per + k] = 1.0 if k == 0 else 0.0
					continue
				# The hand's share goes to the forearm on the same side.
				var moved := 0.0
				for k in per:
					var i := v * per + k
					if hand[bones[i]] == 1 and weights[i] > 0.0:
						moved += weights[i]
						weights[i] = 0.0
				if moved > 0.0 and forearm.has(side):
					var placed := false
					for k in per:
						var i := v * per + k
						if bones[i] == int(forearm[side]):
							weights[i] += moved
							placed = true
							break
					if not placed:
						for k in per:
							var i := v * per + k
							if weights[i] == 0.0:
								bones[i] = int(forearm[side])
								weights[i] = moved
								break
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		if lowest < target:
			_round_cuffs(arrays, vertices, sleeve, axes, target, piece.transform)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			mesh.surface_get_format(surface) & ~Mesh.ARRAY_FORMAT_VERTEX & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		out.surface_set_material(surface, mesh.surface_get_material(surface))
	return out


## Eases the end of each sleeve onto one smooth shell around the forearm (see
## CUFF_SHELL): writes [param vertices], and the normals and indices in [param arrays].
static func _round_cuffs(arrays: Array, vertices: PackedVector3Array, sleeve: PackedByteArray,
		axes: Dictionary, cuff: float, pose: Transform3D) -> void:
	var to_mesh := pose.affine_inverse()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var samples := {"L": [], "R": []}  # [angle, radius] of the shell's points
	var shell := {}  # vertex -> [side, angle, radius, hold, centre]
	for v in vertices.size():
		if sleeve[v] == 0:
			continue
		var point := pose * vertices[v]
		var side := "L" if point.x > 0.0 else "R"
		if point.y >= cuff + CUFF_SHELL or not axes.has(side):
			continue
		var elbow: Vector3 = axes[side][0]
		var wrist: Vector3 = axes[side][1]
		var center := elbow.lerp(wrist, inverse_lerp(elbow.y, wrist.y, point.y))
		var flat := Vector2(point.x - center.x, point.z - center.z)
		var hold := 1.0 - smoothstep(cuff + CUFF_SHELL * 0.5, cuff + CUFF_SHELL, point.y)
		shell[v] = [side, flat.angle(), flat.length(), hold, center]
		(samples[side] as Array).append(Vector2(flat.angle(), flat.length()))
	for v: int in shell:
		var entry: Array = shell[v]
		var out := Vector3(cos(entry[1]), 0.0, sin(entry[1]))
		var at: Vector3 = entry[4] + out * lerpf(entry[2], _shell_radius(samples[entry[0]], entry[1]), entry[3])
		vertices[v] = to_mesh * at
		normals[v] = normals[v].lerp((to_mesh.basis * out).normalized(), entry[3]).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		if shell.has(a) and shell.has(b) and shell.has(c):
			var face := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
			if face.dot(normals[a] + normals[b] + normals[c]) <= 0.0:
				continue
		kept.append_array([a, b, c])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	for side: String in axes:
		if not (samples[side] as Array).is_empty():
			kept = _add_cuff_band(arrays, kept, samples[side], axes[side], cuff, shell, side, pose)
	arrays[Mesh.ARRAY_INDEX] = kept


## A closed band over the end of one sleeve, like a sewn cuff: the pressed-up pleat
## left gaps at the rim, and no two arms had them in the same place. Its rings, bottom
## to top, are [height above the cuff line, distance off the sleeve's shell]: both
## edges turn in, so it has a thickness and no gap shows behind it.
const CUFF_BAND_SIDES := 24
const CUFF_BAND_RINGS: Array[Vector2] = [Vector2(0.002, -0.012), Vector2(-0.001, 0.002),
	Vector2(0.032, 0.002), Vector2(0.034, -0.002)]
static func _add_cuff_band(arrays: Array, kept: PackedInt32Array,
		samples: Array, axis: Array, cuff: float, shell: Dictionary, side: String, pose: Transform3D) -> PackedInt32Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# Color, texture and bones come from one point of the sleeve just above the rim.
	var like := -1
	for v: int in shell:
		if shell[v][0] == side and (like < 0 or shell[v][3] < shell[like][3]):
			like = v
	var count := vertices.size()
	var first := count
	var to_mesh := pose.affine_inverse()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for ring in CUFF_BAND_RINGS:
		var y := cuff + ring.x
		var center := (axis[0] as Vector3).lerp(axis[1], inverse_lerp(axis[0].y, axis[1].y, y))
		for step in CUFF_BAND_SIDES:
			var angle := TAU * step / CUFF_BAND_SIDES
			var out := Vector3(cos(angle), 0.0, sin(angle))
			vertices.append(to_mesh * (center + out * (_shell_radius(samples, angle) + ring.y)))
			normals.append((to_mesh.basis * out).normalized())
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	for channel in Mesh.ARRAY_INDEX:
		if channel == Mesh.ARRAY_VERTEX or channel == Mesh.ARRAY_NORMAL or arrays[channel] == null:
			continue
		var values: Variant = arrays[channel]
		var per: int = values.size() / count
		for _point in CUFF_BAND_RINGS.size() * CUFF_BAND_SIDES:
			for k in per:
				values.append(values[like * per + k])
		arrays[channel] = values
	for ring in CUFF_BAND_RINGS.size() - 1:
		for step in CUFF_BAND_SIDES:
			var a := first + ring * CUFF_BAND_SIDES + step
			var b := first + ring * CUFF_BAND_SIDES + (step + 1) % CUFF_BAND_SIDES
			kept.append_array([a, b, a + CUFF_BAND_SIDES, b, b + CUFF_BAND_SIDES, a + CUFF_BAND_SIDES])
	return kept


## The sleeve's smoothed radius at [param angle] from its [angle, radius] samples.
static func _shell_radius(samples: Array, angle: float) -> float:
	var sum := 0.0
	var total := 0.0
	for sample: Vector2 in samples:
		var share := exp(-pow(angle_difference(angle, sample.x) / CUFF_SHELL_SPREAD, 2.0))
		sum += sample.y * share
		total += share
	return sum / total


## Angle of [param point] around the forearm [param axis] ([elbow, wrist]), at its height.
static func _around_forearm(point: Vector3, axis: Array) -> float:
	var elbow: Vector3 = axis[0]
	var joint: Vector3 = axis[1]
	var on := elbow.lerp(joint, inverse_lerp(elbow.y, joint.y, point.y))
	return atan2(point.z - on.z, point.x - on.x)


## How far the cap still floats over the scalp toward [param direction]: the
## per-direction gaps blended with a wide angular falloff, so neighbouring
## columns move together and the cap keeps its shape and thickness.
const HAIR_SETTLE_SPREAD := deg_to_rad(16.0)
## Deep volume at the back (the mullet) only settles part of the way: pulling
## it all in sheared its thin layers. The front settles fully onto the forehead.
const HAIR_SETTLE_MAX := 0.02
static func _floating_gap(floating: Array, direction: Vector3) -> float:
	var total := 0.0
	var weight := 0.0
	for sample: Array in floating:
		var angle := (sample[0] as Vector3).angle_to(direction)
		var w := exp(-angle * angle / (2.0 * HAIR_SETTLE_SPREAD * HAIR_SETTLE_SPREAD))
		total += w * float(sample[1])
		weight += w
	return total / weight if weight > 0.000001 else 0.0


static func _hair_bin(radial: Vector3) -> Vector2i:
	return Vector2i(roundi(rad_to_deg(atan2(radial.x, radial.z)) / 15.0), roundi(rad_to_deg(asin(clampf(radial.y, -1.0, 1.0))) / 15.0))


## The shirt's lower edge overlaps the trousers' waist at almost the same
## radius, so the two pierce each other and the hem reads torn. Push every top
## vertex in that band out past the trousers' outer surface.
func _fit_top_over(top: MeshInstance3D, bottom: MeshInstance3D) -> ArrayMesh:
	var pants := TriangleMesh.new()
	var faces := PackedVector3Array()
	for surface in bottom.mesh.get_surface_count():
		var arrays := bottom.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			for v in vertices:
				faces.append(bottom.transform * v)
		else:
			for i in indices:
				faces.append(bottom.transform * vertices[i])
	pants.create_from_faces(faces)
	var waist := (bottom.transform * bottom.mesh.get_aabb()).end.y
	# Sleeves hang beside the hips at the same height: they follow the arm,
	# and pushing them out of the trousers bent the cuffs into spikes.
	var arm := {}
	for i in top.skin.get_bind_count():
		var bone := String(top.skin.get_bind_name(i))
		if bone.begins_with("forearm") or bone.begins_with("hand") or bone.begins_with("upper_arm"):
			arm[i] = true
	var sleeve := {}
	for surface in top.mesh.get_surface_count():
		var arrays := top.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if bones.is_empty():
			continue
		var per := bones.size() / vertices.size()
		for v in vertices.size():
			var share := 0.0
			for k in per:
				if arm.has(bones[v * per + k]):
					share += weights[v * per + k]
			if share > 0.5:
				sleeve[vertices[v]] = true
	return await _refit_mesh(top.mesh, func(vertex: Vector3) -> Vector3:
		var point := top.transform * vertex
		if point.y > waist + 0.03 or sleeve.has(vertex):
			return vertex
		var flat := Vector3(point.x, 0.0, point.z)
		if flat.length() < 0.01:
			return vertex
		var out := flat.normalized()
		var hit := pants.intersect_ray(Vector3(0.0, point.y, 0.0) + out * 1.0, -out)
		if hit.is_empty():
			return vertex
		var shell := Vector3((hit["position"] as Vector3).x, 0.0, (hit["position"] as Vector3).z).length() + TOP_OVER_PANTS
		if flat.length() >= shell:
			return vertex
		var lifted := Vector3(out.x * shell, point.y, out.z * shell)
		return top.transform.affine_inverse() * lifted)


## Vertices fitted between two chances to give a frame back (see BuildPacer).
const FIT_BREATH := 128
static func _refit_mesh(mesh: Mesh, fit: Callable) -> ArrayMesh:
	var fitted := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in vertices.size():
			if index % FIT_BREATH == 0:
				await BuildPacer.breathe()
			vertices[index] = fit.call(vertices[index])
		arrays[Mesh.ARRAY_VERTEX] = vertices
		fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		fitted.surface_set_material(surface, mesh.surface_get_material(surface))
	return fitted


## The logo is printed in the shirt's original UVs, so it deforms with the fabric.
func wear_uniform(texture: Texture2D) -> void:
	var shirt := _equipped["top"] as MeshInstance3D
	var material := shirt.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	material.albedo_texture = texture
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shirt.material_override = material


## How much darker the hood is than the garment's fabric.
const HOOD_SHADE := 0.72
## The blouse's painted chest pocket, in UV, and a plain fabric spot below it.
## The flat print wrapped round the bust onto the side seam and read as a
## stray mark, so the blouse is worn without it.
const BLOUSE_POCKET := Rect2(0.282, 0.288, 0.042, 0.176)
const BLOUSE_FABRIC := Vector2(0.30, 0.55)


## Shirt cuffs and hems are open rings. Rendering both faces keeps the wrist
## from showing a hole when the sleeve bends.
func _make_double_sided(piece: MeshInstance3D) -> void:
	if piece.material_override is BaseMaterial3D:
		(piece.material_override as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
		return
	for surface in piece.mesh.get_surface_count():
		var material := piece.mesh.surface_get_material(surface)
		if material is BaseMaterial3D:
			if not _double_sided.has(material):
				var copy := (material as BaseMaterial3D).duplicate() as BaseMaterial3D
				copy.cull_mode = BaseMaterial3D.CULL_DISABLED
				if material.resource_name.to_lower().contains("capucha"):
					# The hood's graphite read as a black hole around the neck:
					# it takes a shade of the garment's own fabric instead.
					var fabric := _average_albedo(String(piece.get_meta(&"source_path", "")), copy.albedo_color)
					copy.albedo_texture = null
					copy.albedo_color = Color(fabric.r * HOOD_SHADE, fabric.g * HOOD_SHADE, fabric.b * HOOD_SHADE)
				if String(piece.get_meta(&"source_path", "")).contains("02_blouse"):
					copy.albedo_texture = _without_pocket(copy.albedo_texture)
				_double_sided[material] = copy
			piece.set_surface_override_material(surface, _double_sided[material])


static func _without_pocket(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var image := texture.get_image()
	if image == null:
		return texture
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	var size := Vector2(image.get_size())
	var fabric := image.get_pixelv(Vector2i(BLOUSE_FABRIC * size))
	var area := Rect2i(Vector2i(BLOUSE_POCKET.position * size), Vector2i(BLOUSE_POCKET.size * size))
	image.fill_rect(area, fabric)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Hide only body faces covered on both sides by the selected garment in rest space.
## Cache the coverage per model so changing an outfit does not repeat the ray tests.
func _covered_faces(piece: MeshInstance3D, skirt: bool) -> PackedByteArray:
	var cells: Dictionary = {}
	for i in piece.mesh.get_surface_count():
		var arrays := piece.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for offset in range(0, indices.size(), 3):
			if offset % FIT_BREATH == 0:
				await BuildPacer.breathe()
			var a := piece.transform * vertices[indices[offset]]
			var b := piece.transform * vertices[indices[offset + 1]]
			var c := piece.transform * vertices[indices[offset + 2]]
			var low := Vector2i((Vector2(a.x, a.y).min(Vector2(b.x, b.y)).min(Vector2(c.x, c.y)) / COVER_CELL).floor())
			var high := Vector2i((Vector2(a.x, a.y).max(Vector2(b.x, b.y)).max(Vector2(c.x, c.y)) / COVER_CELL).floor())
			for x in range(low.x, high.x + 1):
				for y in range(low.y, high.y + 1):
					var bucket: Array = cells.get_or_add(Vector2i(x, y), [])
					bucket.append(PackedVector3Array([a, b, c]))
	var arrays := _body_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var body_pose := _relative(_skeleton, self).affine_inverse() * _relative(_body, self)
	var garment_bounds := piece.transform * piece.mesh.get_aabb()
	var protected_hem := garment_bounds.position.y + SKIRT_HEM_MARGIN if skirt else -INF
	var covered := PackedByteArray()
	covered.resize(indices.size() / 3)
	# Each skin vertex is tested once: a face is hidden only when all three of its
	# corners are inside the garment. A face judged by its centre alone was dropped
	# while one corner still showed past a cuff, and the hole showed the inside of
	# the hand under it.
	var inside: Dictionary = {}
	for offset in range(0, indices.size(), 3):
		if offset % FIT_BREATH == 0:
			await BuildPacer.breathe()
		var a := body_pose * vertices[indices[offset]]
		var b := body_pose * vertices[indices[offset + 1]]
		var c := body_pose * vertices[indices[offset + 2]]
		# A skirt moves separately from each leg. Keep the thighs intact well inside
		# the hem so a stride cannot reveal an open edge in the skin mesh.
		if minf(a.y, minf(b.y, c.y)) < protected_hem:
			continue
		var point := (a + b + c) / 3.0
		# The narrow waistband follows the pelvis. Mask its enclosed skin even
		# where a hip sits slightly past the garment in the rest pose.
		if skirt and point.y <= garment_bounds.end.y + 0.025 \
				and absf(point.x) < garment_bounds.size.x * 0.49:
			covered[offset / 3] = 1
			continue
		var all_inside := true
		for k in 3:
			var index := indices[offset + k]
			if not inside.has(index):
				inside[index] = _inside_garment(cells, body_pose * vertices[index])
			all_inside = all_inside and bool(inside[index])
			if not all_inside:
				break
		if all_inside:
			covered[offset / 3] = 1
	return covered


## Whether [param point] lies between the front and back walls of the garment
## faces bucketed in [param cells] (rest pose, rays along Z).
static func _inside_garment(cells: Dictionary, point: Vector3) -> bool:
	var cell := Vector2i((Vector2(point.x, point.y) / COVER_CELL).floor())
	var near_back := INF
	var near_front := -INF
	for face: PackedVector3Array in cells.get(cell, []):
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			Vector3(point.x, point.y, -1.0), Vector3.BACK, face[0], face[1], face[2])
		if hit is Vector3:
			near_back = minf(near_back, hit.z)
			near_front = maxf(near_front, hit.z)
	return near_front - near_back > 0.02 and point.z >= near_back - 0.015 and point.z <= near_front + 0.015


func _mask_body() -> void:
	var masks: Array[PackedByteArray] = []
	for slot: String in COVER_SLOTS:
		if _equipped.has(slot):
			masks.append(_equipped[slot].get_meta(&"covered_faces"))
	var hair := _equipped.get("hair") as MeshInstance3D
	var hide_ears := hair != null and hair_hides_ears(String(get_meta(&"sex", "")), int(hair.get_meta(&"variant")))
	if masks.is_empty() and hair == null:
		_body.mesh = _body_mesh
		return
	var arrays := _body_mesh.surface_get_arrays(0)
	var crown := _body_mesh.get_aabb().end.y
	var ear_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# Under long sleeves the arm never shows: hidden from the wrist up, it can no
	# longer poke through the sleeve's inner side when the arm swings in.
	var sleeved := -INF
	var top := _equipped.get("top") as MeshInstance3D
	var collar_y := float(top.get_meta(&"collar_y", -INF)) if top != null else -INF
	if top != null and bool(top.get_meta(&"long_sleeves", false)):
		var to_body := _relative(_body, self).affine_inverse() * _relative(_skeleton, self)
		for bone in _skeleton.get_bone_count():
			if _skeleton.get_bone_name(bone).begins_with("hand"):
				sleeved = maxf(sleeved, (to_body * _skeleton.get_bone_global_rest(bone).origin).y + ARM_HIDE_ABOVE_WRIST)
	elif top != null:
		# Same under a short sleeve, down to just over its edge.
		sleeved = _sleeve_end(top) + SLEEVE_EDGE
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var visible_indices := PackedInt32Array()
	var under_collar := {}
	for offset in range(0, indices.size(), 3):
		var covered := false
		for mask in masks:
			covered = covered or mask[offset / 3] != 0
		if covered and collar_y > -INF:
			# A face reaching into the neckline stays: cut where all of it is
			# inside, the neck's edge was jagged and its notches let the top's
			# dark inside show.
			var inside := true
			var reaches := false
			for k in 3:
				var point := ear_vertices[indices[offset + k]]
				inside = inside and Vector2(point.x, point.z).length() < COLLAR_REACH
				reaches = reaches or point.y > collar_y
			covered = not (inside and reaches)
			for k in 3:
				var under := ear_vertices[indices[offset + k]]
				# Beside the neck the cloth rises over collar_y: the root of the shoulder counts too.
				var edge := collar_y + (COLLAR_BAND if Vector2(under.x, under.z).length() > COLLAR_NECK else 0.0)
				if under.y < edge and under.y > collar_y - COLLAR_TUCK_DEPTH and absf(under.x) < ARM_SIDE:
					under_collar[indices[offset + k]] = true
		if not covered and sleeved > -INF:
			var arm := true
			for k in 3:
				var point := ear_vertices[indices[offset + k]]
				arm = arm and absf(point.x) > ARM_SIDE and point.y > sleeved and point.y < crown - ARM_HIDE_BELOW_CROWN
			covered = arm
		if not covered:
			visible_indices.append_array(PackedInt32Array([indices[offset], indices[offset + 1], indices[offset + 2]]))
	arrays[Mesh.ARRAY_INDEX] = visible_indices
	if not under_collar.is_empty():
		# Faces at the edge of the hidden skin still reach under the cloth: those corners go
		# in a little. Leaning forward, one came out through the hoodie as a skin-coloured fleck.
		var tucked: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index: int in under_collar:
			tucked[index] = Vector3(tucked[index].x * COLLAR_TUCK, tucked[index].y - COLLAR_SINK, tucked[index].z * COLLAR_TUCK)
		arrays[Mesh.ARRAY_VERTEX] = tucked
	if hide_ears:
		# Hair over the ears: the ears lie flat against the head, just under where
		# the hair was fitted (_scalp). Left standing they showed through the hair like
		# headphones; dropped, they left a hole that showed beside the cheek.
		var pressed: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in pressed.size():
			var point := pressed[index]
			# Past EAR_TUCK, not EAR_SIDE: the ear's root just inside EAR_SIDE poked
			# through the strands beside the cheek as skin-coloured specks.
			if point.y > crown - EAR_BAND.y and point.y < crown - EAR_BAND.x and absf(point.x) > EAR_TUCK:
				pressed[index] = Vector3(signf(point.x) * EAR_TUCK, point.y, point.z)
		arrays[Mesh.ARRAY_VERTEX] = pressed
	if hair != null:
		await BuildPacer.breathe()
		arrays[Mesh.ARRAY_VERTEX] = await _under_hair(hair, arrays[Mesh.ARRAY_VERTEX], crown)
	var bottom := _equipped.get("bottom") as MeshInstance3D
	if bottom != null and int(bottom.get_meta(&"variant")) >= 9:
		var hem := (bottom.transform * bottom.get_aabb()).position.y
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in vertices.size():
			var point := vertices[index]
			# Tuck the upper thighs into the waistband while keeping their full
			# silhouette near and below the hem. The outer limbs stay untouched.
			if absf(point.x) >= 0.176:
				continue
			var tuck := 0.32 * smoothstep(hem + 0.09, hem + 0.20, point.y) \
				* (1.0 - smoothstep(0.91, 1.04, point.y))
			vertices[index] = Vector3(point.x * (1.0 - tuck), point.y, point.z * (1.0 - tuck))
		arrays[Mesh.ARRAY_VERTEX] = vertices
	var visible_mesh := ArrayMesh.new()
	visible_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_body.mesh = visible_mesh


## Skin that reaches the hair's surface cut through it: under the long hair and
## the buns, a point of the cheek below the ear lay on the strands and they showed
## a skin-coloured notch. Skin closer than SKIN_TOUCHING to the hair, or out
## through it, is pressed in to SKIN_UNDER_HAIR below it (at 3 mm its faces still
## crossed the strands in a speck). A corner of the head left bare just beside
## the hair's edge, closer than SKIN_BESIDE_EDGE to it, rose over that edge: beside
## the mullet's back it showed as a skin-coloured tick in the hair, so it is pressed
## in by SKIN_BESIDE_PRESS. Per hair: the pressed points by index (shared like the
## fitted meshes).
const SKIN_TOUCHING := 0.0003
const SKIN_UNDER_HAIR := 0.006
const SKIN_BESIDE_EDGE := 0.005
const SKIN_BESIDE_PRESS := 0.003
static var _hair_pressed: Dictionary = {}
func _under_hair(hair: MeshInstance3D, vertices: PackedVector3Array, crown: float) -> PackedVector3Array:
	var path := String(hair.get_meta(&"source_path", ""))
	if not _hair_pressed.has(path):
		var pressed := {}
		var to_body := _relative(_body, self).affine_inverse() * _relative(hair, self)
		var faces := hair.mesh.get_faces()
		for i in faces.size():
			faces[i] = to_body * faces[i]
		var strands := TriangleMesh.new()
		var cells := {}  # SKIN_BESIDE_EDGE cell -> hair points in it
		for point in faces:
			var cell := Vector3i((point / SKIN_BESIDE_EDGE).floor())
			(cells.get_or_add(cell, []) as Array).append(point)
		if strands.create_from_faces(faces):
			var center := Vector3(0, crown - 0.13, -0.008)
			for index in vertices.size():
				if index % FIT_BREATH == 0:
					await BuildPacer.breathe()
				var point := vertices[index]
				if point.y < crown - 0.34:
					continue
				var radial := (point - center).normalized()
				# How far the skin stands out of the hair (below it: negative).
				var out := -INF
				var over := strands.intersect_ray(point, radial)
				if not over.is_empty():
					out = -point.distance_to(over["position"])
				else:
					var under := strands.intersect_ray(point, -radial)
					if not under.is_empty() and point.distance_to(under["position"]) < 0.015:
						out = point.distance_to(under["position"])
				if out > -SKIN_TOUCHING:
					pressed[index] = point - radial * (out + SKIN_UNDER_HAIR)
				elif is_inf(out) and _near_points(cells, point, SKIN_BESIDE_EDGE):
					pressed[index] = point - radial * SKIN_BESIDE_PRESS
		_hair_pressed[path] = pressed
	for index: int in _hair_pressed[path]:
		vertices[index] = _hair_pressed[path][index]
	return vertices


## Whether any point bucketed in [param cells] (cells of [param reach]) lies
## within [param reach] of [param point].
static func _near_points(cells: Dictionary, point: Vector3, reach: float) -> bool:
	var home := Vector3i((point / reach).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for other: Vector3 in cells.get(home + Vector3i(x, y, z), []):
					if other.distance_to(point) < reach:
						return true
	return false


## Whether hair [param id] of [param sex] falls over the ears (they are not drawn).
static func hair_hides_ears(sex: String, id: int) -> bool:
	return (EAR_COVERING_HAIR.get(sex, []) as Array).has(id)


func play_loop(clip: StringName, speed := 1.0) -> void:
	if not _animation.has_animation(clip):
		return
	var animation := _animation.get_animation(clip)
	animation.loop_mode = Animation.LOOP_LINEAR
	_animation.play(clip, 0.10, speed)


static func _relative(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while node != ancestor:
		xf = node.transform * xf
		node = node.get_parent() as Node3D
	return xf
