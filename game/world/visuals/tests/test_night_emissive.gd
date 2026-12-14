extends SceneTree
## Headless checks for NightEmissive (ART-012): shop sign and window materials light up at
## night and go dark by day, following the street lamps' night weight, and the component
## writes to the materials only when that weight changes.
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_night_emissive.gd

const StreetLampBank: GDScript = preload("res://game/world/visuals/street_lamp_bank.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var facade := Node3D.new()
	root.add_child(facade)
	var glass_source := _material("Vidrio ahumado azul")
	var sign_source := _material("Logo D2 · Amarillo")
	var frame_source := _material("Marcos y logotipo · Blanco")
	var wall_source := _material("Mortero claro")
	var glass := _mesh(facade, "Vidrios de fachada", glass_source)
	var side_glass := _mesh(facade, "Vidrios laterales", glass_source)
	var logo := _mesh(facade, "Logo D2 · 2", sign_source)
	var frame := _mesh(facade, "Alféizares", frame_source)
	var wall := _mesh(facade, "Muros", wall_source)

	var component := NightEmissive.new()
	facade.add_child(component)
	component.bind(facade)

	component.apply_hour(22.0)
	_assert(_emission(glass) and _emission(side_glass), "facade windows emit at 22:00")
	_assert(_emission(logo), "the sign material emits at 22:00")
	_assert(not _emission(wall), "a wall material never emits")
	_assert(not _emission(frame), "the frame material that mentions the logo never emits")
	_assert(not glass_source.emission_enabled and not sign_source.emission_enabled, "the imported materials are never mutated")
	_assert(glass.get_active_material(0) == side_glass.get_active_material(0), "windows of one facade share one material")
	_assert(is_equal_approx(component.get_weight(), StreetLampBank.night_weight(22.0)), "the weight is the street lamps' night weight")

	component.apply_hour(12.0)
	_assert(not _emission(glass) and not _emission(logo), "windows and sign are dark at 12:00")
	_assert(component.get_weight() == 0.0, "the weight is 0 at noon")

	component.apply_hour(18.01)
	_assert(_emission(glass), "windows start to glow as the 18:00 switch fades in")

	var writes: int = component.get_write_count()
	component.apply_hour(22.0)
	var after_change: int = component.get_write_count()
	_assert(after_change == writes + 1, "a changed weight writes once")
	for _i in 5:
		component.apply_hour(22.0)
		component.apply_hour(23.5)
	_assert(component.get_write_count() == after_change, "an unchanged weight writes nothing")
	component.apply_hour(12.0)
	_assert(component.get_write_count() == after_change + 1, "going dark writes once")

	_check_real_buildings()

	if _failures.is_empty():
		print("PASS test_night_emissive")
		quit(0)
		return
	for failure in _failures:
		printerr("FAIL: %s" % failure)
	quit(1)


## The imported D2 and Ntronix models, with the material names they really ship: the logo
## lights up at night, the frame and wall materials stay dark.
func _check_real_buildings() -> void:
	var cases := {
		"d2": {"lit": ["Logo D2 · Amarillo", "Logo D2 · Blanco", "Logo D2 · Azul vivo", "Vidrio ahumado azul"],
			"dark": ["Marcos y logotipo · Blanco", "D2 · Azul intenso", "Herrería interior"]},
		"ntronix": {"lit": ["Logotipo blanco", "Vidrio de escaparate"], "dark": ["Ntronix · Gris perla", "Herrería interior"]},
	}
	for model: String in cases:
		var building := (load("res://game/world/environment/playtest_assets/%s.glb" % model) as PackedScene).instantiate() as Node3D
		root.add_child(building)
		var glow := NightEmissive.new()
		building.add_child(glow)
		glow.bind(building)
		for hour: float in [22.0, 12.0]:
			glow.apply_hour(hour)
			var night := hour == 22.0
			for material_name: String in cases[model]["lit"]:
				var found := _surface_material(building, material_name)
				_assert(found != null, "%s ships the material '%s'" % [model, material_name])
				_assert(found != null and found.emission_enabled == night, "%s '%s' %s at %d:00" % [model, material_name, "glows" if night else "is dark", int(hour)])
			for material_name: String in cases[model]["dark"]:
				var found := _surface_material(building, material_name)
				_assert(found != null and not found.emission_enabled, "%s '%s' never glows (%d:00)" % [model, material_name, int(hour)])
		building.queue_free()


func _surface_material(building: Node3D, material_name: String) -> StandardMaterial3D:
	for mesh: MeshInstance3D in building.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material != null and material.resource_name == material_name:
				return material
	return null


func _material(material_name: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = material_name
	material.albedo_color = Color(0.3, 0.4, 0.6)
	return material


func _mesh(parent: Node3D, mesh_name: String, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = mesh_name
	mesh.mesh = BoxMesh.new()
	mesh.mesh.surface_set_material(0, material)
	parent.add_child(mesh)
	return mesh


func _emission(mesh: MeshInstance3D) -> bool:
	var material := mesh.get_active_material(0) as StandardMaterial3D
	return material != null and material.emission_enabled and material.emission_energy_multiplier > 0.0


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
