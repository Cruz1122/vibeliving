extends Node3D
## One mannequin skeleton drives the body, every equipped mesh and the face.

const Face := preload("res://game/world/characters/mannequins/mannequin_face.gd")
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
const SKIRT_HEM_MARGIN := 0.16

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


func build(look: Dictionary) -> void:
	var sex: String = look["sex"]
	var model := (FEMALE if sex == "female" else MALE).instantiate() as Node3D
	model.name = "Rig"
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_body = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_body_mesh = _body.mesh as ArrayMesh
	_animation = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_skin_material.roughness = 0.8
	_body.material_override = _skin_material
	var face := Face.apply(_body, look["face"], true)
	if face != null:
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
	dress(look)


func dress(look: Dictionary) -> void:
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
		coverage_changed = coverage_changed or slot in COVER_SLOTS
		if id == 0:
			continue
		var path := wardrobe_path(look["sex"], slot, id)
		var scene := load(path) as PackedScene
		if scene == null:
			continue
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
		if tint is Color:
			var material := StandardMaterial3D.new()
			material.albedo_color = tint
			piece.material_override = material
			piece.set_meta(&"tint", tint)
		var skirt := slot == "bottom" and id >= 9
		if slot == "hair":
			if not _fitted_meshes.has(path):
				_fitted_meshes[path] = _fit_hair(piece, look["sex"] == "female")
			piece.mesh = _fitted_meshes[path]
		if slot in COVER_SLOTS:
			if not _coverage.has(path):
				_coverage[path] = _covered_faces(piece, skirt)
			piece.set_meta(&"covered_faces", _coverage[path])
		if slot == "top":
			_make_double_sided(piece)
		_equipped[slot] = piece
		source.free()
	if coverage_changed:
		_mask_body()


## Re-seat the old cap on the current head and move buried vertices just above the
## scalp in rest space. The hair keeps its weights and still follows the head bone.
func _fit_hair(piece: MeshInstance3D, female: bool) -> ArrayMesh:
	var scalp := _body_mesh.generate_triangle_mesh()
	var crown := _body_mesh.get_aabb().end.y
	var center := Vector3(0, crown - 0.13, -0.008)
	var to_body := _relative(_body, self).affine_inverse() * _relative(piece, self)
	var to_hair := to_body.affine_inverse()
	return _refit_mesh(piece.mesh, func(vertex: Vector3) -> Vector3:
		var point := to_body * vertex
		if female:
			# The female hair was fitted to the shorter head in the earlier export.
			point.y += 0.043 * smoothstep(crown - 0.35, crown - 0.13, point.y)
		if point.y > crown - 0.32:
			var radial := (point - center).normalized()
			var hit := scalp.intersect_ray(center + radial, -radial)
			if not hit.is_empty():
				var surface_point: Vector3 = hit["position"]
				if surface_point.y > crown - 0.32:
					var clearance := (surface_point - point).dot(radial) + SCALP_CLEARANCE
					point += radial * maxf(0.0, clearance)
		return to_hair * point)


static func _refit_mesh(mesh: Mesh, fit: Callable) -> ArrayMesh:
	var fitted := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in vertices.size():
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
				_double_sided[material] = copy
			piece.set_surface_override_material(surface, _double_sided[material])


## Hide only body faces covered on both sides by the selected garment in rest space.
## Cache the coverage per model so changing an outfit does not repeat the ray tests.
func _covered_faces(piece: MeshInstance3D, skirt: bool) -> PackedByteArray:
	var cells: Dictionary = {}
	for i in piece.mesh.get_surface_count():
		var arrays := piece.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for offset in range(0, indices.size(), 3):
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
	for offset in range(0, indices.size(), 3):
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
		var cell := Vector2i((Vector2(point.x, point.y) / COVER_CELL).floor())
		var near_back := INF
		var near_front := -INF
		for face: PackedVector3Array in cells.get(cell, []):
			var hit: Variant = Geometry3D.ray_intersects_triangle(
				Vector3(point.x, point.y, -1.0), Vector3.BACK, face[0], face[1], face[2])
			if hit is Vector3:
				near_back = minf(near_back, hit.z)
				near_front = maxf(near_front, hit.z)
		if near_front - near_back > 0.02 and point.z >= near_back - 0.015 and point.z <= near_front + 0.015:
			covered[offset / 3] = 1
	return covered


func _mask_body() -> void:
	var masks: Array[PackedByteArray] = []
	for slot: String in COVER_SLOTS:
		if _equipped.has(slot):
			masks.append(_equipped[slot].get_meta(&"covered_faces"))
	if masks.is_empty():
		_body.mesh = _body_mesh
		return
	var arrays := _body_mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var visible_indices := PackedInt32Array()
	for offset in range(0, indices.size(), 3):
		var covered := false
		for mask in masks:
			covered = covered or mask[offset / 3] != 0
		if not covered:
			visible_indices.append_array(PackedInt32Array([indices[offset], indices[offset + 1], indices[offset + 2]]))
	arrays[Mesh.ARRAY_INDEX] = visible_indices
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
