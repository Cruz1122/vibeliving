class_name StaticMeshBatcher
extends RefCounted
## Bakes static [MeshInstance3D] subtrees into a few large meshes.
##
## The playtest map builds thousands of small imported meshes at runtime. In the
## GL Compatibility renderer every surface is its own draw call in the color pass
## and in every directional shadow split, so the scene spends most of its frame
## submitting objects. This helper walks a finished scene once and:
##
## 1. merges opaque surfaces into one mesh per material, render layer and spatial
##    cell (cells keep frustum culling useful);
## 2. rebuilds the shadow casters as one [constant GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY]
##    proxy per cell, so every shadow still exists but the shadow pass submits a
##    handful of meshes instead of one per prop;
## 3. keeps every [CollisionObject3D] child alive by reparenting it, so physics
##    and interaction behaviour are unchanged.
##
## It deliberately leaves alone anything a script can move or a player can see
## change: a scripted node and its own meshes, name-excluded subtrees, grouped
## nodes, hidden nodes, transparent or billboard materials, skinned meshes and
## meshes with non-triangle surfaces. Scripted nodes may still hold static
## children (for example a desk that owns a laptop): those are merged unless the
## scripted node's name is in [code]excluded_names[/code].
##
## Call it once with a container (not a [MeshInstance3D]), after the scene has
## finished assembling itself:
## [codeblock]
## var stats := StaticMeshBatcher.batch(map_root, {"excluded_names": [&"FurnishedItems"]})
## [/codeblock]

## Side of the square culling cell, in metres. 0 merges the whole scene.
const DEFAULT_CELL_SIZE: float = 32.0
const DEFAULT_SHADOW_CELL_SIZE: float = 16.0

const STAT_MERGED_MESHES: StringName = &"merged_meshes"
const STAT_SKIPPED_MESHES: StringName = &"skipped_meshes"
const STAT_COLOR_BATCHES: StringName = &"color_batches"
const STAT_SHADOW_BATCHES: StringName = &"shadow_batches"
const STAT_COLLISIONS_MOVED: StringName = &"collisions_moved"
## Consumers add meshes here when they retain a reference or look them up by name.
const BATCHER_OPT_OUT_GROUP: StringName = &"static_mesh_batcher_opt_out"

const _ALPHA_MODES: Array[int] = [
	BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
	BaseMaterial3D.TRANSPARENCY_ALPHA_HASH,
]


## Merges every eligible mesh under [param root]. Returns counters for tests.
static func batch(root: Node3D, options: Dictionary = {}) -> Dictionary:
	var stats := _new_stats()
	BuildPacer.at_once(_merge.bind(root, options, stats))
	return stats


## The same merge, giving frames back while the world loads (see [BuildPacer]).
static func batch_paced(root: Node3D, options: Dictionary = {}) -> Dictionary:
	var stats := _new_stats()
	await _merge(root, options, stats)
	return stats


static func _new_stats() -> Dictionary:
	return {
		STAT_MERGED_MESHES: 0,
		STAT_SKIPPED_MESHES: 0,
		STAT_COLOR_BATCHES: 0,
		STAT_SHADOW_BATCHES: 0,
		STAT_COLLISIONS_MOVED: 0,
	}


## Fills [param stats] while it merges.
static func _merge(root: Node3D, options: Dictionary, stats: Dictionary) -> void:
	if root == null or not root.is_inside_tree() or root is MeshInstance3D:
		return

	var cell_size := float(options.get("cell_size", DEFAULT_CELL_SIZE))
	var shadow_cell_size := float(options.get("shadow_cell_size", DEFAULT_SHADOW_CELL_SIZE))
	var ignore_hidden_ancestors := bool(options.get("ignore_hidden_ancestors", false))
	var excluded: Array = options.get("excluded_names", [])
	var candidates: Array[Dictionary] = []
	_collect(root, root, excluded, candidates, 0, false)

	var inverse := root.global_transform.affine_inverse()
	var color_batches := {}
	var shadow_batches := {}
	var material_keys := {}
	var eligible := {}

	for entry in candidates:
		await BuildPacer.breathe()
		var mesh := entry["mesh"] as MeshInstance3D
		if not _is_eligible(mesh, root, ignore_hidden_ancestors):
			stats[STAT_SKIPPED_MESHES] += 1
			continue
		eligible[mesh.get_instance_id()] = true
		var world_box := mesh.global_transform * mesh.get_aabb()
		var color_cell := _cell_key(world_box.get_center(), cell_size)
		var shadow_cell := _cell_key(world_box.get_center(), shadow_cell_size)
		var layers := mesh.layers
		var xform := inverse * mesh.global_transform

		if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface)
				var color_key := "%s|%d|%s" % [_material_key(material, material_keys), layers, color_cell]
				if not color_batches.has(color_key):
					color_batches[color_key] = {
						"surface": _new_surface(),
						"material": material,
						"layers": layers,
						"cell": color_cell,
					}
				var color_batch: Dictionary = color_batches[color_key]
				(color_batch["surface"] as SurfaceTool).append_from(mesh.mesh, surface, xform)

		if mesh.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface)
				var alpha := _is_alpha_tested(material)
				var shadow_key := "%s|%d|%s" % [
					shadow_cell,
					layers,
					(_material_key(material, material_keys) if alpha else "opaque"),
				]
				if not shadow_batches.has(shadow_key):
					shadow_batches[shadow_key] = {
						"surface": _new_surface(),
						"material": material if alpha else null,
						"layers": layers,
						"cell": shadow_cell,
					}
				var shadow_batch: Dictionary = shadow_batches[shadow_key]
				(shadow_batch["surface"] as SurfaceTool).append_from(mesh.mesh, surface, xform)

		stats[STAT_MERGED_MESHES] += 1

	if color_batches.is_empty() and shadow_batches.is_empty():
		return

	var holder := Node3D.new()
	holder.name = "StaticBatches"
	root.add_child(holder)

	var index := 0
	for color_batch: Dictionary in color_batches.values():
		await BuildPacer.breathe()
		var surface := color_batch["surface"] as SurfaceTool
		var material := color_batch["material"] as Material
		if material != null:
			surface.set_material(material)
		var instance := MeshInstance3D.new()
		instance.name = "Color_%d_%s" % [index, color_batch["cell"]]
		instance.mesh = surface.commit()
		instance.layers = color_batch["layers"]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(instance)
		stats[STAT_COLOR_BATCHES] += 1
		index += 1

	index = 0
	for shadow_batch: Dictionary in shadow_batches.values():
		await BuildPacer.breathe()
		var surface := shadow_batch["surface"] as SurfaceTool
		var material := shadow_batch["material"] as Material
		if material != null:
			surface.set_material(material)
		var instance := MeshInstance3D.new()
		instance.name = "Shadow_%d_%s" % [index, shadow_batch["cell"]]
		instance.mesh = surface.commit()
		instance.layers = shadow_batch["layers"]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		holder.add_child(instance)
		stats[STAT_SHADOW_BATCHES] += 1
		index += 1

	# Deepest first: a merged mesh may be the parent of another merged mesh, so
	# move everything that survives out of the way before freeing the parent.
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["depth"]) > int(b["depth"]))
	for entry in candidates:
		var mesh := entry["mesh"] as MeshInstance3D
		if not eligible.has(mesh.get_instance_id()):
			continue
		for child in mesh.get_children():
			if child is CollisionObject3D:
				child.reparent(holder, true)
				stats[STAT_COLLISIONS_MOVED] += 1
			elif child is MeshInstance3D and not eligible.has(child.get_instance_id()):
				child.reparent(holder, true)
		mesh.queue_free()

	root.set_meta(&"static_batch_stats", stats)


static func _collect(
	node: Node,
	root: Node3D,
	excluded: Array,
	out: Array[Dictionary],
	depth: int,
	blocked: bool
) -> void:
	if node != root and excluded.has(node.name):
		for child in node.get_children():
			_collect(child, root, excluded, out, depth + 1, true)
		return
	if node != root and node.get_script() != null:
		# A script owns this node and its direct visual meshes (doors, kit walls).
		# Its other children are static content added on top (a laptop on a desk),
		# so keep walking them; a container that animates a deeper subtree must be
		# listed in excluded_names.
		for child in node.get_children():
			if child is MeshInstance3D:
				_collect(child, root, excluded, out, depth + 1, true)
			else:
				_collect(child, root, excluded, out, depth + 1, blocked)
		return
	if node is MeshInstance3D and not blocked:
		out.append({"mesh": node, "depth": depth})
	for child in node.get_children():
		_collect(child, root, excluded, out, depth + 1, blocked)


static func _cell_key(point: Vector3, cell_size: float) -> String:
	if cell_size <= 0.0:
		return "0_0"
	return "%d_%d" % [floori(point.x / cell_size), floori(point.z / cell_size)]


static func _new_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


static func _is_alpha_tested(material: Material) -> bool:
	if material is BaseMaterial3D:
		return (material as BaseMaterial3D).transparency in _ALPHA_MODES
	return false


static func _material_key(material: Material, cache: Dictionary) -> String:
	if material == null:
		return "null"
	var instance_id := material.get_instance_id()
	if cache.has(instance_id):
		return cache[instance_id]
	if not material is BaseMaterial3D:
		var opaque_key := "%s#%d" % [material.get_class(), instance_id]
		cache[instance_id] = opaque_key
		return opaque_key
	var properties: PackedStringArray = [material.get_class()]
	for property in material.get_property_list():
		if (int(property.get("usage", 0)) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var property_name := StringName(property.get("name", ""))
		properties.append("%s=%s" % [property_name, _material_value_key(material.get(property_name))])
	var key := "|".join(properties)
	cache[instance_id] = key
	return key


static func _material_value_key(value: Variant) -> String:
	if value is Resource or value is Object:
		return "%s#%d" % [value.get_class(), value.get_instance_id()]
	return var_to_str(value)


static func _is_eligible(mesh: MeshInstance3D, root: Node3D, ignore_hidden_ancestors: bool) -> bool:
	if mesh.mesh == null or mesh.mesh.get_surface_count() == 0:
		return false
	if not _is_visible_for_batch(mesh, root, ignore_hidden_ancestors):
		return false
	if mesh.material_overlay != null or mesh.transparency > 0.0:
		return false
	if mesh.visibility_range_begin > 0.0 or mesh.visibility_range_end > 0.0:
		return false
	if mesh.extra_cull_margin > 0.0 or mesh.custom_aabb.has_volume():
		return false
	if mesh.mesh is ArrayMesh and (mesh.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	if not mesh.skeleton.is_empty():
		return false
	if mesh.is_in_group(BATCHER_OPT_OUT_GROUP) or not mesh.get_groups().is_empty():
		return false
	if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED:
		# There is no shadows-only double-sided proxy; keep the original node.
		return false
	if mesh.global_transform.basis.determinant() <= 0.0:
		return false
	for child in mesh.get_children():
		# A scripted child (a WorldInteractable Area3D, a moving collider) relies on
		# its parent/path; never reparent it into a batch.
		if child.get_script() != null:
			return false
		if not (child is CollisionObject3D or child is MeshInstance3D):
			return false
	for surface in mesh.mesh.get_surface_count():
		if mesh.mesh is ArrayMesh and (mesh.mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var material := mesh.get_active_material(surface)
		if material == null:
			continue
		if not material is BaseMaterial3D:
			return false
		var base := material as BaseMaterial3D
		if base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return false
		if base.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
			return false
	return true


static func _is_visible_for_batch(mesh: MeshInstance3D, root: Node3D, ignore_hidden_ancestors: bool) -> bool:
	if not ignore_hidden_ancestors:
		return mesh.is_visible_in_tree()
	var node: Node = mesh
	while node != null:
		if node is Node3D and not (node as Node3D).visible:
			return false
		if node == root:
			return true
		node = node.get_parent()
	return false


## Keeps the meshes under [param root] whose names match any of [param patterns] out of
## every later batch. For meshes that gameplay code looks up by name after the batch has
## already run, such as a laptop screen or keyboard found when an employee starts working.
static func opt_out_named(root: Node, patterns: PackedStringArray) -> void:
	for pattern in patterns:
		for mesh in root.find_children(pattern, "MeshInstance3D", true, false):
			mesh.add_to_group(BATCHER_OPT_OUT_GROUP)
