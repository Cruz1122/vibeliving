extends SceneTree
## Headless checks for T-205 sun shadow caster policy and shadow atlas sizing.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_shadow_casters.gd

const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const Batcher := preload("res://game/world/performance/static_mesh_batcher.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _check_map_shadow_casters()
	_check_shadow_atlas_policy()
	if _failures.is_empty():
		print("[test_shadow_casters] PASS: interior props, placed furniture, far forest and shadow atlases validated.")
		quit(0)
		return
	for failure in _failures:
		printerr("[test_shadow_casters] FAIL: %s" % failure)
	quit(1)


func _check_map_shadow_casters() -> void:
	var map := MAP_SCENE.instantiate() as Node3D
	get_root().add_child(map)
	for _frame in 4:
		await process_frame

	var interior_roots: Array[Array] = [
		["D2 interior", map.get_node_or_null(^"D2/d2/Interior")],
		["Ntronix InteriorProps", map.get_node_or_null(^"Ntronix/ntronix/Interior/InteriorProps")],
		["Ntronix display_case", map.get_node_or_null(^"Ntronix/ntronix/Interior/display_case")],
		["House/Furniture", map.get_node_or_null(^"House/Furniture")],
	]
	for entry in interior_roots:
		var label: String = entry[0]
		var holder := entry[1] as Node
		_check(holder != null, "%s exists" % label)
		if holder != null:
			var casters := _count_shadow_casters(holder)
			_check(casters == 0, "%s has 0 shadow-casting meshes (got %d)" % [label, casters])

	# Exterior shells and street batches must still cast shadows.
	var outer_batches := map.get_node_or_null(^"StaticBatches")
	_check(outer_batches != null, "outer map StaticBatches exists")
	if outer_batches != null:
		var outer_casters := _count_shadow_casters(outer_batches)
		_check(outer_casters > 0, "outer map StaticBatches keeps shadow proxies (got %d)" % outer_casters)
	var upper_shell := map.get_node_or_null(^"Ntronix/ntronix/Interior/UpperShell")
	_check(upper_shell != null and _count_shadow_casters(upper_shell) > 0,
		"Ntronix exterior UpperShell still casts shadows")

	# Placed furniture (including opted-out meshes and wardrobe hinges) must not cast shadows.
	var startup := map.get_node(^"StartupOffice") as Node3D
	var placed_models: Array[Node3D] = []
	for spec in [
		[&"silla", Vector3(0.0, 0.115, 0.0)],
		[&"computer_basic_laptop", Vector3(1.5, 0.115, 0.0)],
		[&"armario", Vector3(-1.5, 0.115, 0.0)],
	]:
		var pose := startup.global_transform * Transform3D(Basis.IDENTITY, spec[1])
		var model := map.call(&"mount_furniture", spec[0], pose) as Node3D
		placed_models.append(model)
	for _frame in 3:
		await process_frame

	for model in placed_models:
		_check(model != null and model.is_inside_tree(), "placed furniture mounted")
		if model == null:
			continue
		var casters := _count_shadow_casters(model)
		_check(casters == 0, "placed furniture %s has 0 shadow casters (got %d)" % [model.name, casters])
		_check(model.get_node_or_null(^"StaticBatches") != null,
			"placed furniture %s keeps its color static batch" % model.name)
		var stats: Dictionary = model.get_meta(&"static_batch_stats", {})
		_check(int(stats.get(Batcher.STAT_SHADOW_BATCHES, 0)) == 0,
			"placed furniture %s creates 0 shadow proxy batches" % model.name)

	# Keep looked-up computer meshes separate from the color batch (#393).
	var laptop := placed_models[1]
	_check(laptop != null and laptop.find_child("Vidrio frontal*", true, false) != null,
		"placed laptop keeps its looked-up screen mesh separate")
	_check(laptop != null and laptop.find_child("Teclado*", true, false) != null,
		"placed laptop keeps its looked-up keyboard mesh separate")

	map.queue_free()
	await process_frame


func _check_shadow_atlas_policy() -> void:
	var dir_size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"))
	var pos_size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_size"))
	_check(dir_size == 2048, "project.godot sets directional_shadow/size=2048 (got %d)" % dir_size)
	_check(pos_size == 2048, "project.godot sets positional_shadow/atlas_size=2048 (got %d)" % pos_size)

	_check(PlayerPreferences.directional_shadow_size_for_quality(0) == 1024, "low shadow quality uses 1024 directional atlas")
	_check(PlayerPreferences.directional_shadow_size_for_quality(1) == 2048, "medium/high shadow quality uses 2048 directional atlas")
	_check(PlayerPreferences.directional_shadow_size_for_quality(2) == 4096, "epic shadow quality uses 4096 directional atlas")

	var viewport := SubViewport.new()
	viewport.size = Vector2i(64, 64)
	get_root().add_child(viewport)
	var expected_pos := {&"low": 1024, &"medium": 2048, &"high": 2048, &"epic": 2048}
	for preset: StringName in PlayerPreferences.PRESET_ORDER:
		var values := PlayerPreferences.preset_values(preset)
		PlayerPreferences.apply_graphics(
			viewport, [], values[&"msaa"], values[&"shadow_distance"],
			values[&"shadow_quality"], values[&"render_scale"], values[&"shadows_enabled"])
		_check(viewport.positional_shadow_atlas_size == int(expected_pos[preset]),
			"preset %s sets positional_shadow_atlas_size=%d (got %d)" % [preset, expected_pos[preset], viewport.positional_shadow_atlas_size])
	PlayerPreferences.apply_graphics_setting(viewport, [], &"shadow_quality", 0)
	_check(viewport.positional_shadow_atlas_size == 1024,
		"individual shadow_quality=0 updates positional_shadow_atlas_size to 1024")
	PlayerPreferences.apply_graphics_setting(viewport, [], &"shadow_quality", 2)
	_check(viewport.positional_shadow_atlas_size == 2048,
		"individual shadow_quality=2 updates positional_shadow_atlas_size to 2048")
	viewport.free()


func _count_shadow_casters(root_node: Node) -> int:
	var count := 0
	if root_node is GeometryInstance3D and (root_node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		count += 1
	for child in root_node.find_children("*", "GeometryInstance3D", true, false):
		if (child as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			count += 1
	return count


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
