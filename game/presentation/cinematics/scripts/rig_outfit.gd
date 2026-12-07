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
## shoes_color (tint of the sneakers' canvas, SNEAKER_CANVAS by default).

## The 5 skin tones of the rig ('Tono de piel' 1-5, linear RGB of its driver).
const SKIN_TONES: Array[Color] = [Color(0.9, 0.7, 0.55), Color(0.65, 0.425, 0.27), Color(0.4, 0.225, 0.125),
	Color(0.215, 0.103, 0.052), Color(0.082, 0.035, 0.019)]
## Default tint of the sneakers' off-white canvas (multiplies its print): dark
## slate, so the shoes never read as bare feet under warm lights.
const SNEAKER_CANVAS := Color(0.24, 0.27, 0.34)
## Default skin tone of the protagonist (the intro's).
const DEFAULT_SKIN := 3
## The protagonist's default clothes per sex (the character creator only lets the
## player pick the sex and the hair). Male: the intro's look (hoodie top 4, blue
## jeans bottom 1, rectangular glasses 1, sneakers 1, curly hair 4). Female: the
## matching default of the female rig (long-sleeved blouse top 2 tinted the hoodie's
## purple, blue jeans bottom 1, glasses 1, sneakers 1, long hair 2): the female rig
## has no hoodie, so a long-sleeved top in its color keeps the protagonist recognizable.
const DEFAULT_LOOKS := {
	"male": {"sex": "male", "top": 4, "bottom": 1, "hair": 4, "glasses": 1, "shoes": 1, "skin": DEFAULT_SKIN},
	"female": {"sex": "female", "top": 2, "bottom": 1, "hair": 2, "glasses": 1, "shoes": 1, "skin": DEFAULT_SKIN,
		"top_color": Color(0.36, 0.24, 0.55)},
}
## Hair options of each rig (hair_N meshes), with the names the creator shows.
const HAIR_NAMES := {
	"male": {1: "Corto", 2: "Copete", 3: "Puntas rubias", 4: "Rizado"},
	"female": {1: "Melena", 2: "Largo"},
}

static var _skin_mats: Dictionary = {}  # tone -> StandardMaterial3D


## Default look of the protagonist for `sex` ("male" / "female").
static func default_look(sex: String) -> Dictionary:
	return (DEFAULT_LOOKS.get(sex, DEFAULT_LOOKS["male"]) as Dictionary).duplicate()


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
