extends SceneTree
## Headless contract test for game/world/performance/static_mesh_batcher.gd.
##
## Run with:
##   godot --headless --path . -s res://game/world/tests/test_static_mesh_batcher.gd

const Batcher := preload("res://game/world/performance/static_mesh_batcher.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_material_and_cell_batches()
	await _test_equal_materials_and_shadow_cells()
	await _test_render_properties_do_not_merge()
	await _test_shadowless_mesh_skips_proxy()
	await _test_collision_and_children_are_preserved()
	await _test_dynamic_and_special_meshes_are_left_alone()
	await _test_playtest_map_survives_batching()
	if _failures.is_empty():
		print("[test_static_mesh_batcher] PASS: static batches keep collisions, dynamic nodes and visuals.")
		quit(0)
		return
	for failure in _failures:
		print("[test_static_mesh_batcher] FAIL: %s" % failure)
	quit(1)


func _test_material_and_cell_batches() -> void:
	var root := _root()
	var material := _material()
	for x in [0.0, 4.0]:
		var mesh := _box(material, Vector3(x, 0.0, 0.0))
		root.add_child(mesh)
	var stats: Dictionary = Batcher.batch(root, {"cell_size": 100.0})
	_check(stats[Batcher.STAT_COLOR_BATCHES] == 1, "one material becomes one color batch (got %s)" % stats[Batcher.STAT_COLOR_BATCHES])
	_check(stats[Batcher.STAT_SHADOW_BATCHES] == 1, "one cell becomes one shadow batch (got %s)" % stats[Batcher.STAT_SHADOW_BATCHES])
	var holder := root.get_node_or_null(^"StaticBatches")
	_check(holder != null, "the batch holder is created")
	if holder != null:
		var color := _mesh_named(holder, "Color_")
		_check(color != null, "a color batch exists")
		if color != null:
			_check(color.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "color batches do not cast their own shadows")
			_check(color.mesh.get_aabb().size.x >= 4.0, "the merged mesh spans both source meshes")
		var shadow := _mesh_named(holder, "Shadow_")
		_check(shadow != null, "a shadow proxy exists")
		if shadow != null:
			_check(shadow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the shadow proxy only draws shadows")
	await process_frame
	root.queue_free()
	await process_frame


func _test_equal_materials_and_shadow_cells() -> void:
	var root := _root()
	var first_material := _material()
	var second_material := _material()
	_check(first_material.get_instance_id() != second_material.get_instance_id(),
		"the test uses distinct material resources")
	root.add_child(_box(first_material, Vector3(1.0, 0.0, 0.0)))
	root.add_child(_box(second_material, Vector3(20.0, 0.0, 0.0)))
	var stats: Dictionary = Batcher.batch(root, {"cell_size": 48.0, "shadow_cell_size": 16.0})
	_check(stats[Batcher.STAT_COLOR_BATCHES] == 1,
		"distinct materials with equal render parameters share one color batch")
	_check(stats[Batcher.STAT_SHADOW_BATCHES] == 2,
		"shadow proxies use 16 m cells independently of 48 m color cells")
	root.queue_free()
	await process_frame


func _test_render_properties_do_not_merge() -> void:
	var plain := _material()
	var emissive := _material()
	emissive.emission_enabled = true
	emissive.emission = Color(1.0, 0.4, 0.2)
	emissive.emission_energy_multiplier = 2.0
	await _assert_materials_do_not_merge(plain, emissive,
		"emission keeps a same-color material in a separate batch")

	var uv_scaled := _material()
	uv_scaled.uv1_scale = Vector3(2.0, 1.0, 1.0)
	uv_scaled.uv1_offset = Vector3(0.25, 0.0, 0.0)
	await _assert_materials_do_not_merge(_material(), uv_scaled,
		"UV scale and offset keep a material in a separate batch")

	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var textured := _material()
	textured.albedo_texture = ImageTexture.create_from_image(image)
	await _assert_materials_do_not_merge(_material(), textured,
		"texture slots keep a material in a separate batch")


func _assert_materials_do_not_merge(first: StandardMaterial3D, second: StandardMaterial3D, message: String) -> void:
	var root := _root()
	root.add_child(_box(first, Vector3.ZERO))
	root.add_child(_box(second, Vector3.RIGHT))
	var stats: Dictionary = Batcher.batch(root, {"cell_size": 48.0, "shadow_cell_size": 16.0})
	_check(stats[Batcher.STAT_COLOR_BATCHES] == 2, message)
	root.queue_free()
	await process_frame


func _test_shadowless_mesh_skips_proxy() -> void:
	var root := _root()
	var mesh := _box(_material(), Vector3.ZERO)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	var stats: Dictionary = Batcher.batch(root, {"cell_size": 48.0, "shadow_cell_size": 16.0})
	_check(stats[Batcher.STAT_COLOR_BATCHES] == 1, "a shadowless mesh keeps its color batch")
	_check(stats[Batcher.STAT_SHADOW_BATCHES] == 0, "a shadowless mesh creates no shadow proxy")
	root.queue_free()
	await process_frame


func _test_collision_and_children_are_preserved() -> void:
	var root := _root()
	var material := _material()
	var parent := _box(material, Vector3(2.0, 1.0, 0.0))
	parent.name = "Parent"
	root.add_child(parent)
	parent.create_trimesh_collision()
	var body := parent.get_child(0) as StaticBody3D
	var body_position := body.global_position
	var child := _box(material, Vector3(0.0, 0.5, 0.0))
	parent.add_child(child)
	var stats: Dictionary = Batcher.batch(root, {"cell_size": 100.0})
	_check(stats[Batcher.STAT_COLLISIONS_MOVED] == 1, "the generated collider is moved (got %s)" % stats[Batcher.STAT_COLLISIONS_MOVED])
	_check(stats[Batcher.STAT_MERGED_MESHES] == 2, "a parent mesh and its child mesh both merge (got %s)" % stats[Batcher.STAT_MERGED_MESHES])
	await process_frame
	_check(is_instance_valid(body) and body.is_inside_tree(), "the collider survives the merge")
	if is_instance_valid(body):
		_check(body.global_position.is_equal_approx(body_position), "the collider keeps its world position")
		var holder := root.get_node_or_null(^"StaticBatches")
		_check(holder != null and holder.is_ancestor_of(body), "the collider now lives under the batch holder")
	root.queue_free()
	await process_frame


func _test_dynamic_and_special_meshes_are_left_alone() -> void:
	var root := _root()
	var material := _material()

	var transparent_material := _material()
	transparent_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var transparent := _box(transparent_material, Vector3(-4.0, 0.0, 0.0))
	transparent.name = "Transparent"
	root.add_child(transparent)

	var grouped := _box(material, Vector3(-2.0, 0.0, 0.0))
	grouped.name = "Grouped"
	grouped.add_to_group(&"keep_me")
	root.add_child(grouped)

	var with_marker := _box(material, Vector3(0.0, 0.0, 2.0))
	with_marker.name = "WithMarker"
	with_marker.add_child(Marker3D.new())
	root.add_child(with_marker)

	var scripted := Node3D.new()
	scripted.name = "Scripted"
	scripted.set_script(_node_script())
	root.add_child(scripted)
	var dynamic_mesh := _box(material, Vector3.ZERO)
	dynamic_mesh.name = "DynamicMesh"
	scripted.add_child(dynamic_mesh)
	var static_holder := Node3D.new()
	static_holder.name = "StaticHolder"
	scripted.add_child(static_holder)
	var static_child := _box(material, Vector3(0.0, 0.0, 3.0))
	static_child.name = "StaticChild"
	static_holder.add_child(static_child)

	var stats: Dictionary = Batcher.batch(root, {"cell_size": 0.0})
	_check(stats[Batcher.STAT_MERGED_MESHES] == 1, "only the static child under a scripted node merges (got %s)" % stats[Batcher.STAT_MERGED_MESHES])
	_check(stats[Batcher.STAT_SKIPPED_MESHES] == 3, "transparent, grouped and marker-owning meshes are skipped (got %s)" % stats[Batcher.STAT_SKIPPED_MESHES])
	await process_frame
	_check(is_instance_valid(transparent), "a transparent mesh stays in the tree")
	_check(is_instance_valid(grouped), "a grouped mesh stays in the tree")
	_check(is_instance_valid(with_marker), "a mesh with a non-collision child stays in the tree")
	_check(is_instance_valid(dynamic_mesh), "a scripted node's own mesh stays in the tree")
	_check(not is_instance_valid(static_child), "the static child under a scripted node is merged")
	root.queue_free()
	await process_frame


func _root() -> Node3D:
	var node := Node3D.new()
	node.name = "BatchTest"
	get_root().add_child(node)
	return node


func _box(material: StandardMaterial3D, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	instance.mesh = mesh
	instance.position = at
	return instance


func _material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.8, 0.4, 0.2)
	return material


func _mesh_named(parent: Node, prefix: String) -> MeshInstance3D:
	for child in parent.get_children():
		if child is MeshInstance3D and String(child.name).begins_with(prefix):
			return child as MeshInstance3D
	return null


func _node_script(base: String = "Node3D") -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends %s\n" % base
	script.reload()
	return script


func _test_playtest_map_survives_batching() -> void:
	var map := (load("res://game/world/environment/model_playtest_map.tscn") as PackedScene).instantiate() as Node3D
	get_root().add_child(map)
	for _frame in 3:
		await process_frame
	await physics_frame
	var stats: Dictionary = map.get_meta(&"static_batch_stats", {})
	_check(not stats.is_empty(), "the playtest map records its batch stats")
	_check(stats.get(Batcher.STAT_MERGED_MESHES, 0) > 1500, "the playtest map merges its static props")
	# The Ntronix upper showroom and the transparent office panels add meshes
	# to the map's budget, and so does the D2 snack shelf: its ~100 stock meshes
	# stay unbatched because each unit hides on its own when it is bought.
	# The D2 chest freezer aisle adds ~23: eight transparent glass lids and one
	# batch per freezer material. Two more talking sidewalk pedestrians add
	# ~22: each skinned mannequin keeps ~11 meshes that move with its rig.
	var meshes := map.find_children("*", "MeshInstance3D", true, false).size()
	_check(meshes < 1100, "the playtest map keeps fewer than 1100 mesh instances after batching (got %d)" % meshes)
	var bodies := map.find_children("*", "CollisionObject3D", true, false).size()
	_check(bodies > 100, "the playtest map keeps its collision bodies (got %d)" % bodies)
	var query := PhysicsRayQueryParameters3D.create(Vector3(-22.0, 2.0, 17.5), Vector3(-22.0, -2.0, 17.5))
	var hit := map.get_world_3d().direct_space_state.intersect_ray(query)
	_check(not hit.is_empty(), "the spawn floor still answers a physics ray after batching")
	_check(not map.has_node(^"FurnitureDisplay") and not map.has_node(^"WardrobeDisplay"),
		"the outdoor demo displays are no longer spawned behind the house")

	var furniture_holder := map.get_node(^"FurnishedItems") as Node3D
	var sample_a := map.call(&"_sample_box", furniture_holder, Vector3.ONE, Vector3.ZERO, Color("aa713e")) as MeshInstance3D
	var sample_b := map.call(&"_sample_box", furniture_holder, Vector3.ONE, Vector3.RIGHT, Color("aa713e")) as MeshInstance3D
	_check(sample_a.get_active_material(0) == sample_b.get_active_material(0),
		"procedural furniture reuses one material resource per color")

	var placed := map.call(&"mount_furniture", &"silla",
		Transform3D(Basis.IDENTITY, Vector3(-22.0, 0.115, 17.5))) as Node3D
	await process_frame
	await process_frame
	var placed_batches := placed.get_node_or_null(^"StaticBatches") as Node3D
	_check(placed_batches != null, "settled placed furniture has a per-item static batch under FurnishedItems")
	var placed_batch_id := placed_batches.get_instance_id() if placed_batches != null else 0
	var placed_parent := placed.get_parent()
	placed_parent.remove_child(placed)
	placed.queue_free()
	await process_frame
	_check(placed_batch_id == 0 or not is_instance_valid(instance_from_id(placed_batch_id)),
		"picking up a placed item frees its static batch with the model")

	var viewer := Node3D.new()
	viewer.add_to_group(&"player")
	get_root().add_child(viewer)
	viewer.global_position = Vector3(-42.0, 0.5, 42.0)
	map.call(&"set_cull_viewer", viewer)
	_check(not bool(map.call(&"is_interior_visible", &"startup")),
		"Startup is culled before furniture is mounted")
	var startup := map.get_node(^"StartupOffice") as Node3D
	var hidden_furniture := map.call(&"mount_furniture", &"silla",
		startup.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.115, 0.0))) as Node3D
	for _frame in 2:
		await process_frame
	_check(hidden_furniture.get_node_or_null(^"StaticBatches") != null,
		"furniture mounted under a culled building still gets a static batch")
	viewer.global_position = startup.global_position + Vector3(0.0, 1.0, 0.0)
	map.call(&"refresh_interior_culling")
	_check(hidden_furniture.is_visible_in_tree(), "the batched furniture appears when Startup is shown")
	var house := map.get_node(^"House") as Node3D
	viewer.global_position = house.global_position + Vector3(0.0, 1.0, 0.0)
	map.call(&"refresh_interior_culling")
	viewer.queue_free()
	await process_frame

	var spot := map.get_node(^"House/Furniture/ConsoleStand/WasteStationSpot") as Marker3D
	var console := Area3D.new()
	console.name = "TestWasteConsole"
	console.set_script(_node_script("Area3D"))
	var console_holder := Node3D.new()
	console_holder.name = "ConsoleModel"
	console.add_child(console_holder)
	var console_mesh := MeshInstance3D.new()
	console_mesh.name = "ConsoleMesh"
	var box := BoxMesh.new()
	box.material = _material()
	console_mesh.mesh = box
	console_holder.add_child(console_mesh)
	spot.add_child(console)
	for _frame in 3:
		await process_frame
	_check(spot.get_node_or_null(^"StaticBatches") != null, "a session-mounted console gets its own batch")
	_check(not is_instance_valid(console_mesh), "the console geometry is baked into that batch")
	console.queue_free()
	for _frame in 3:
		await process_frame
	_check(spot.get_node_or_null(^"StaticBatches") == null, "removing the console removes its batch, with no ghost geometry")

	map.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
