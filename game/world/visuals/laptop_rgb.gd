extends RefCounted
## Per-instance laptop material setup for the Ntronix showroom.
##
## Every surface gets its own duplicated material so animating one sample never
## changes another. Only the Behemoth emblem and the tier-2 keyboard join the
## `animated_rgb` group; the static batcher leaves grouped meshes alone.

const DriverScript := preload("res://game/world/visuals/laptop_rgb_driver.gd")
const EMBLEM_SHADER := preload("res://game/world/visuals/behemoth_emblem.gdshader")
const TIER3_LOGO_SHADER := preload("res://game/world/visuals/tier3_logo.gdshader")
## White alien-and-cow logo on black: used as an emission mask so the whole
## Behemoth lid does not glow, only the emblem does.
const EMBLEM_MASK := preload("res://game/world/environment/playtest_assets/laptop_tier4_behemoth_behemot-ovni-recorte-final.png")
## Tier-3 lid print: black poop with flies on a flat gray background.
const TIER3_LOGO := preload("res://game/world/environment/playtest_assets/laptop_tier3_marca-portatil-tier3-tres-dientes.png")


static func prepare(model: Node3D, product: StringName) -> Array[Material]:
	var animated: Array[Material] = []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface)
			if not source is StandardMaterial3D:
				continue
			var material := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
			mesh.set_surface_override_material(surface, material)
			if product == &"computer_high_end_tower":
				_prepare_behemoth(mesh, material)
			elif product == &"computer_desktop":
				_prepare_tier2(mesh, material, animated)
			elif product == &"computer_workstation":
				_prepare_tier3(mesh, material)
	if product == &"computer_high_end_tower":
		_add_emblem_quad(model, animated)
	elif product == &"computer_workstation":
		_add_tier3_logo(model)
	return animated


static func _prepare_behemoth(mesh: MeshInstance3D, material: StandardMaterial3D) -> void:
	var label := material.resource_name
	if label.contains("RGB perimetral") or label.contains("RGB inferior"):
		material.emission_enabled = false
		material.albedo_color = Color("101318")
		material.metallic = 0.25
		material.roughness = 0.45
	elif label.contains("Emblema RGB"):
		# The authored "emblem" surface is the whole lid back and its UVs tile
		# the print. Paint it as plain graphite; the small logo quad below is
		# the only thing that glows.
		material.albedo_texture = null
		material.albedo_color = Color("17191f")
		material.metallic = 0.35
		material.roughness = 0.38
		material.normal_enabled = false
		material.emission_enabled = false
	elif label.contains("Canales del teclado") or label.contains("Teclas negras"):
		material.emission_enabled = false
		material.albedo_color = Color("12151a")
		material.roughness = 0.5


## A single small additive quad on the lid back: the white alien-and-cow mark
## glows, the black background of the mask adds nothing.
static func _add_emblem_quad(model: Node3D, animated: Array[Material]) -> void:
	var lid := model.find_child("Behemot · Tapa", true, false) as MeshInstance3D
	var back_z := -0.20
	var center_y := 0.16
	if lid != null:
		var lid_box := model.global_transform.affine_inverse() * lid.global_transform * lid.get_aabb()
		back_z = lid_box.position.z - 0.003
		center_y = lid_box.get_center().y
	var logo := ShaderMaterial.new()
	logo.shader = EMBLEM_SHADER
	logo.set_shader_parameter(&"logo", EMBLEM_MASK)
	logo.set_shader_parameter(&"tint", Color("35ff6a"))
	logo.set_shader_parameter(&"energy", 2.2)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var emblem := MeshInstance3D.new()
	emblem.name = "BehemothEmblemGlow"
	emblem.mesh = quad
	emblem.material_override = logo
	emblem.position = Vector3(0.0, center_y, back_z)
	emblem.rotation.y = PI
	emblem.add_to_group(&"animated_rgb")
	model.add_child(emblem)
	animated.append(logo)


static func _prepare_tier2(mesh: MeshInstance3D, material: StandardMaterial3D,
		animated: Array[Material]) -> void:
	var label := material.resource_name
	if label.contains("Canales del teclado") or label.contains("LED RGB") \
			or label.contains("Teclas negras") or label.contains("Reflejo RGB"):
		material.emission_enabled = true
		material.emission = Color("2dff55")
		material.emission_energy_multiplier = 1.2
		mesh.add_to_group(&"animated_rgb")
		animated.append(material)


## The tier-3 lid back carries a tiled print of the poop mark. Replace it with
## plain dark titanium; the single decal added below is the actual logo.
static func _prepare_tier3(mesh: MeshInstance3D, material: StandardMaterial3D) -> void:
	if not material.resource_name.contains("Logotipo mordido"):
		return
	material.albedo_texture = null
	material.albedo_color = Color("5c6266")
	material.metallic = 0.65
	material.roughness = 0.4
	material.normal_enabled = false
	material.emission_enabled = false


## One centered quad on the lid back, static (never in `animated_rgb`).
static func _add_tier3_logo(model: Node3D) -> void:
	var lid := model.find_child("Tapa de titanio", true, false) as MeshInstance3D
	var lid_box := AABB(Vector3(-0.09, 0.10, -0.16), Vector3(0.18, 0.14, 0.01))
	if lid != null:
		lid_box = model.global_transform.affine_inverse() * lid.global_transform * lid.get_aabb()
	var logo := ShaderMaterial.new()
	logo.shader = TIER3_LOGO_SHADER
	logo.set_shader_parameter(&"logo", TIER3_LOGO)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var mark := MeshInstance3D.new()
	mark.name = "Tier3PoopLogo"
	mark.mesh = quad
	mark.material_override = logo
	mark.position = Vector3(lid_box.get_center().x, lid_box.get_center().y, lid_box.position.z - 0.003)
	mark.rotation.y = PI
	model.add_child(mark)


static func attach_driver(holder: Node3D, materials: Array[Material], offset := 0.0) -> void:
	if materials.is_empty():
		return
	var driver := DriverScript.new() as Node3D
	holder.add_child(driver)
	driver.call(&"setup", materials, offset, _seen_box(holder))


## The laptop's box in [param holder] space, with a margin, for the on-screen test.
static func _seen_box(holder: Node3D) -> AABB:
	var box := AABB()
	var first := true
	if holder.is_inside_tree():
		var inverse := holder.global_transform.affine_inverse()
		for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null:
				continue
			var piece := inverse * mesh.global_transform * mesh.get_aabb()
			box = piece if first else box.merge(piece)
			first = false
	if first:
		return AABB(Vector3(-0.4, -0.1, -0.4), Vector3(0.8, 0.7, 0.8))
	return box.grow(0.05)
