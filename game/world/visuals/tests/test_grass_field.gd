extends SceneTree
## Headless checks for the volumetric grass field.
##
## Run with:
##   godot --headless --path . -s res://game/world/visuals/tests/test_grass_field.gd
##
## The field must be a real MultiMesh volume (three tapered blades per instance,
## non-zero height), deterministic, correctly clipped by exclusions, lit by the
## scene lights, wind-animated and distance faded.

const GrassFieldScript: GDScript = preload("res://game/world/visuals/grass_field.gd")
const MAP_SCENE: PackedScene = preload("res://game/world/environment/model_playtest_map.tscn")
const ISLAND_CENTER := Vector2.ZERO
const ISLAND_RADIUS := 6.9
const LOT := Rect2(-39.0, 7.0, 32.0, 27.5)
const BAND := Rect2(-9.5, 7.0, 2.5, 27.5)
const EXCLUSION := Rect2(-30.0, 12.0, 5.0, 5.0)
const EXCLUSION_DISC_CENTER := Vector2(20.0, 20.0)
const EXCLUSION_DISC_RADIUS := 2.0
const FOOTPRINT_PATHS: Array[NodePath] = [
	^"House/single_story_house", ^"D2/d2", ^"Ntronix/ntronix",
	^"StartupOffice/two_story_house", ^"EnterpriseOffice/three_story_luxury_building",
	^"parking_lot",
]


var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var field: GrassField = GrassFieldScript.new()
	_configure(field)
	root.add_child(field)
	await process_frame

	_check_volume(field)
	_check_placement(field)
	_check_shader(field)
	await _check_determinism(field)
	await _check_map_placement()

	field.queue_free()
	await process_frame
	_report()


func _configure(field: GrassField) -> void:
	field.add_disc(ISLAND_CENTER, ISLAND_RADIUS, 0.386, 9.0)
	field.add_patch(LOT.grow(-0.6), 0.226, 1.5)
	field.add_patch(BAND, 0.226, 4.0)
	field.add_exclusion(EXCLUSION)
	field.add_exclusion_disc(EXCLUSION_DISC_CENTER, EXCLUSION_DISC_RADIUS)


func _check_volume(field: GrassField) -> void:
	_assert(field.multimesh == null, "the root GrassField delegates drawing to chunk MultiMeshes")
	var chunks := field.get_chunks()
	_assert(field.get_chunk_count() > 1 and chunks.size() == field.get_chunk_count(),
		"the field splits tufts into multiple culled chunks (got %d)" % field.get_chunk_count())
	var total_instances := 0
	var shared_material := field.get_wind_material()
	var blade_mesh := field.get_blade_mesh()
	for chunk in chunks:
		var multi := chunk.multimesh
		_assert(multi != null, "chunk %s owns a MultiMesh" % chunk.name)
		if multi == null:
			continue
		_assert(multi.transform_format == MultiMesh.TRANSFORM_3D, "chunk %s uses full 3D transforms" % chunk.name)
		_assert(multi.use_colors, "chunk %s carries green variation colours" % chunk.name)
		_assert(multi.mesh == blade_mesh, "chunk %s shares the procedural blade mesh" % chunk.name)
		_assert(chunk.material_override == shared_material, "chunk %s shares the wind shader material" % chunk.name)
		_assert(chunk.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"chunk %s stays out of the shadow pass" % chunk.name)
		_assert(chunk.visibility_range_end > 0.0,
			"chunk %s sets visibility_range_end > 0 (got %.1f)" % [chunk.name, chunk.visibility_range_end])
		var bounds := multi.custom_aabb
		_assert(bounds.size.x <= field.chunk_size + 2.0 and bounds.size.z <= field.chunk_size + 2.0,
			"chunk %s XZ bounds fit within the %.0f m cell (%s)" % [chunk.name, field.chunk_size, bounds.size])
		total_instances += multi.instance_count
	_assert(total_instances == field.get_tuft_count(),
		"chunk instance counts sum to total tuft count (%d vs %d)" % [total_instances, field.get_tuft_count()])
	_assert(field.get_tuft_count() >= 2_000, "at least 2,000 instanced tufts (got %d)" % field.get_tuft_count())
	_assert(field.get_blade_count() >= 6_000, "at least 6,000 blades (got %d)" % field.get_blade_count())
	_assert(field.get_patch_count() == 3, "the field keeps its three patches")
	_assert(field.get_exclusion_count() == 2, "the field keeps its rectangle and disc exclusions")

	_assert(blade_mesh.get_surface_count() == 1, "the whole field uses one surface")
	var aabb := blade_mesh.get_aabb()
	_assert(aabb.size.y > 0.2, "the blade tuft has real height, not a flat plane (%.3f m)" % aabb.size.y)
	_assert(aabb.size.x > 0.02 and aabb.size.z > 0.02, "the tuft has width and depth")
	var arrays := blade_mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_assert(vertices.size() == 21, "three blades per tuft (7 vertices each, got %d)" % vertices.size())
	_assert(indices.size() == 45, "three blades of five non-degenerate triangles (got %d indices)" % indices.size())
	_assert(field.get_blade_count() == total_instances * 3, "blade count matches the chunked instance count")

	var heights := 0
	var tuft_count := field.get_tuft_count()
	for index in mini(tuft_count, 500):
		var tuft := field.get_tuft_transform(index)
		if tuft.basis.y.length() > 0.2:
			heights += 1
	_assert(heights == mini(tuft_count, 500), "every sampled tuft keeps a visible vertical scale")
	_assert(field.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"grass does not enter the expensive shadow pass")


func _check_placement(field: GrassField) -> void:
	var tuft_count := field.get_tuft_count()
	if tuft_count == 0:
		return
	var outside := 0
	var excluded := 0
	var on_island := 0
	var on_lot := 0
	for index in tuft_count:
		var origin := field.get_tuft_transform(index).origin
		var xz := Vector2(origin.x, origin.z)
		if EXCLUSION.has_point(xz) or xz.distance_to(EXCLUSION_DISC_CENTER) < EXCLUSION_DISC_RADIUS:
			excluded += 1
		var inside_disc := xz.distance_to(ISLAND_CENTER) <= ISLAND_RADIUS + 0.001
		var inside_rect := LOT.grow(-0.6).has_point(xz) or BAND.has_point(xz)
		if not (inside_disc or inside_rect):
			outside += 1
		if inside_disc:
			on_island += 1
		if inside_rect:
			on_lot += 1
	_assert(outside == 0, "every tuft grows inside a configured lawn patch (%d outside)" % outside)
	_assert(excluded == 0, "no tuft grows inside an excluded footprint (%d found)" % excluded)
	_assert(on_island > 0 and on_lot > 0, "both the island and the lots receive grass")


func _check_map_placement() -> void:
	var map := MAP_SCENE.instantiate()
	root.add_child(map)
	# Read the installed models before batching removes the original meshes.
	var footprints: Array[Rect2] = []
	for path in FOOTPRINT_PATHS:
		var site := map.get_node_or_null(path) as Node3D
		_assert(site != null, "the scene keeps %s" % path)
		if site == null:
			continue
		var bounds := AABB()
		for mesh: MeshInstance3D in site.find_children("*", "MeshInstance3D", true, false):
			var piece := mesh.global_transform * mesh.get_aabb()
			bounds = bounds.merge(piece) if bounds.has_volume() else piece
		_assert(bounds.has_volume(), "%s has a model footprint" % path)
		footprints.append(Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z)).grow(0.5))
	await process_frame
	await process_frame
	var grass := map.get_node_or_null("GrassField") as GrassField
	_assert(grass != null, "the playtest map adds the grass field")
	if grass != null:
		_assert(grass.get_chunk_count() > 1, "the map grass field builds multiple culled chunks (got %d)" % grass.get_chunk_count())
		var all_chunks_ranged := true
		for chunk in grass.get_chunks():
			if chunk.visibility_range_end <= 0.0 or chunk.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				all_chunks_ranged = false
				break
		_assert(all_chunks_ranged, "every map grass chunk has visibility_range_end > 0 and shadows disabled")
		_assert(grass.get_tuft_count() >= 2_000, "the map field keeps at least 2,000 tufts (got %d)" % grass.get_tuft_count())
		_assert(grass.get_blade_count() >= 6_000, "the map field keeps at least 6,000 blades (got %d)" % grass.get_blade_count())
		_assert(grass.get_patch_count() == 13, "the map declares the island, four lots and eight edge bands")
		_assert(grass.get_exclusion_count() >= FOOTPRINT_PATHS.size() + 1, "the map excludes its buildings, displays, parking and ring road")
		_assert(grass.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"the map field stays out of the shadow pass")
		_assert(grass.get_tuft_count() <= 16_000, "the map keeps the grass instance budget bounded")
		var on_road := 0
		var outside := 0
		var island_tufts := 0
		var lot_tufts := 0
		for index in grass.get_tuft_count():
			var origin := grass.get_tuft_transform(index).origin
			var radius := Vector2(origin.x, origin.z).length()
			if radius > 7.4 and radius < 16.5:
				on_road += 1
			var on_island := radius <= 7.4
			var on_lot := absf(origin.x) >= 7.0 and absf(origin.x) <= 39.0 \
				and absf(origin.z) >= 7.0 and absf(origin.z) <= 34.5
			if on_island:
				island_tufts += 1
			if on_lot:
				lot_tufts += 1
			if not (on_island or on_lot):
				outside += 1
		_assert(on_road == 0, "no map tuft grows on the roundabout ring road (%d found)" % on_road)
		_assert(outside == 0, "every map tuft grows on the island or a corner lot (%d outside)" % outside)
		_assert(island_tufts > 0 and lot_tufts > 0, "the map covers both the island and the corner lots")
		var off_plane := 0
		var in_building := 0
		for index in grass.get_tuft_count():
			var origin := grass.get_tuft_transform(index).origin
			var island_seat := absf(origin.y - 0.390)
			var lot_seat := absf(origin.y - 0.230)
			if minf(island_seat, lot_seat) > 0.02:
				off_plane += 1
			var xz := Vector2(origin.x, origin.z)
			for footprint in footprints:
				if footprint.has_point(xz):
					in_building += 1
					break
		_assert(off_plane == 0, "every map tuft root sits on a measured lawn top (%d floating)" % off_plane)
		_assert(in_building == 0, "no map tuft pierces a building or display footprint (%d found)" % in_building)
	map.queue_free()
	await process_frame


func _check_shader(field: GrassField) -> void:
	var material := field.get_wind_material()
	_assert(material != null, "the field uses one ShaderMaterial")
	if material == null or material.shader == null:
		return
	var shader := material.shader
	_assert(shader.resource_path.ends_with("grass_blade.gdshader"), "the field uses the grass blade shader")
	var unshaded := false
	for line in shader.code.split("\n"):
		if line.strip_edges().begins_with("render_mode") and line.contains("unshaded"):
			unshaded = true
	_assert(not unshaded, "grass is lit by the scene sun/moon")
	_assert(shader.code.contains("TIME"), "the vertex shader animates with TIME")
	_assert(shader.code.contains("smoothstep(fade_start, fade_end"), "the shader fades with camera distance")
	var uniform_names := {}
	for uniform in shader.get_shader_uniform_list():
		uniform_names[String(uniform["name"])] = true
	for required in ["wind_strength", "wind_speed", "fade_start", "fade_end", "root_color", "tip_color"]:
		_assert(uniform_names.has(required), "the shader exposes the %s uniform" % required)
	_assert(float(material.get_shader_parameter(&"wind_strength")) > 0.0, "wind strength is enabled")
	_assert(float(material.get_shader_parameter(&"fade_end")) > float(material.get_shader_parameter(&"fade_start")),
		"the distance fade has a real range")
	var root := material.get_shader_parameter(&"root_color") as Color
	var tip := material.get_shader_parameter(&"tip_color") as Color
	_assert(root.g > root.r and root.g > root.b, "the blade root is green")
	_assert(tip.g > tip.r and tip.g > tip.b, "the blade tip is green")
	_assert(tip.g > root.g, "the blade brightens towards the tip")


func _check_determinism(field: GrassField) -> void:
	var twin: GrassField = GrassFieldScript.new()
	_configure(twin)
	twin.tuft_seed = field.tuft_seed
	root.add_child(twin)
	await process_frame
	_assert(field.get_chunk_count() == twin.get_chunk_count(), "the same seed builds the same chunk count")
	_assert(field.get_tuft_count() == twin.get_tuft_count(), "the same seed builds the same tuft count")
	var mismatches := 0
	for index in mini(field.get_tuft_count(), twin.get_tuft_count()):
		if not field.get_tuft_transform(index).is_equal_approx(twin.get_tuft_transform(index)):
			mismatches += 1
		if not field.get_tuft_color(index).is_equal_approx(twin.get_tuft_color(index)):
			mismatches += 1
	_assert(mismatches == 0, "the same seed rebuilds identical instances (%d mismatches)" % mismatches)
	twin.queue_free()
	await process_frame


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _report() -> void:
	if _failures.is_empty():
		print("OK: volumetric grass blade count, volume, placement, lighting, wind and fade validated.")
		quit(0)
		return
	printerr("FAIL: volumetric grass checks failed:")
	for failure in _failures:
		printerr(" - ", failure)
	quit(1)
