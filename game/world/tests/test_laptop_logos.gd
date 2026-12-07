extends SceneTree
## Contract test for the single poop logo on the tier-3 laptop lid.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_laptop_logos.gd
##
## It inspects the live Ntronix showroom before the deferred static batch: the
## tiled lid print is neutralised, exactly one decal quad carries the mark, and
## the tier-2 keyboard and Behemoth emblem animations stay untouched.

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	root.add_child(map)
	# _ready() assembles synchronously; inspect before the deferred static batch.
	var interior := map.get_node(^"Ntronix/ntronix/Interior") as Node3D
	_check(interior != null, "Ntronix interior exists")
	if interior != null:
		_check_tier3(interior)
		_check_tier2(interior)
		_check_behemoth(interior)
	map.queue_free()
	await process_frame
	if _failures.is_empty():
		print("[test_laptop_logos] PASS: one tier-3 logo, no tiled print, other tiers intact.")
		quit(0)
		return
	for failure in _failures:
		print("[test_laptop_logos] FAIL: %s" % failure)
	quit(1)


func _check_tier3(interior: Node3D) -> void:
	var tier3 := interior.find_child("laptop_tier3", true, false) as Node3D
	_check(tier3 != null, "the tier-3 laptop holder exists")
	if tier3 == null:
		return
	var logos := tier3.find_children("Tier3PoopLogo", "MeshInstance3D", true, false)
	_check(logos.size() == 1, "exactly one Tier3PoopLogo mesh (got %d)" % logos.size())
	if logos.size() == 1:
		var logo := logos[0] as MeshInstance3D
		var material := logo.material_override as ShaderMaterial
		_check(material != null, "the tier-3 logo uses a ShaderMaterial")
		_check(material != null and material.get_shader_parameter(&"logo") != null,
			"the tier-3 logo shader has a non-null logo texture")
		_check(not logo.is_in_group(&"animated_rgb"), "the tier-3 logo is not animated")
	var animated := 0
	for mesh: MeshInstance3D in tier3.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_in_group(&"animated_rgb"):
			animated += 1
	_check(animated == 0, "the tier-3 laptop has no animated RGB meshes (got %d)" % animated)
	var lid := tier3.find_child("Tapa de titanio", true, false) as MeshInstance3D
	_check(lid != null, "the tier-3 lid mesh exists")
	if lid == null:
		return
	var found := false
	for surface in lid.mesh.get_surface_count():
		var material := lid.get_surface_override_material(surface) as StandardMaterial3D
		if material == null or not material.resource_name.contains("Logotipo mordido"):
			continue
		found = true
		_check(material.albedo_texture == null, "the tiled lid print texture is removed")
		_check(not material.emission_enabled, "the tiled lid print does not emit")
	_check(found, "the lid keeps its Logotipo mordido surface as dark titanium")


func _check_tier2(interior: Node3D) -> void:
	var tier2 := interior.find_child("laptop_tier2", true, false) as Node3D
	_check(tier2 != null, "the tier-2 laptop holder exists")
	if tier2 == null:
		return
	var emissive := false
	for mesh: MeshInstance3D in tier2.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_in_group(&"animated_rgb"):
			continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_surface_override_material(surface) as StandardMaterial3D
			if material != null and material.emission_enabled:
				emissive = true
	_check(emissive, "the tier-2 keyboard keeps its animated emissive material")


func _check_behemoth(interior: Node3D) -> void:
	var behemoth := interior.find_child("laptop_tier4_behemoth", true, false) as Node3D
	_check(behemoth != null, "the Behemoth holder exists")
	if behemoth == null:
		return
	var emblem := behemoth.find_child("BehemothEmblemGlow", true, false) as MeshInstance3D
	_check(emblem != null and emblem.is_in_group(&"animated_rgb"),
		"the Behemoth emblem quad is still animated")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
