class_name GrassField
extends MultiMeshInstance3D
## Volumetric grass built from one MultiMesh of procedural blade tufts.
##
## [b]One draw call.[/b] Every instance is a small tuft of three tapered blades
## (see [code]grass_blade.gdshader[/code]); the whole field uses one mesh and one
## [ShaderMaterial]. The shader bends the tips with wind, fades tufts out by
## distance and lets the scene sun/moon light the grass, so the lawn gets real
## volume and parallax instead of a flat textured plane.
##
## Add rectangular or circular patches and optional exclusion rectangles before
## the node enters the tree:
## [codeblock]
## var grass := GrassField.new()
## grass.add_disc(Vector2.ZERO, 6.9, 0.386, 14.0)
## grass.add_patch(Rect2(-39, 7, 32, 27.5), 0.226, 2.2)
## grass.add_exclusion(Rect2(-25, 14, 8, 8))
## add_child(grass)
## [/codeblock]
## Placement is deterministic for a given [member tuft_seed], so screenshots and
## tests reproduce the same field.

const SHADER: Shader = preload("res://game/world/visuals/grass_blade.gdshader")
const BLADES_PER_TUFT := 3
const DEFAULT_TUFT_SEED := 20261205
const DEFAULT_CHUNK_SIZE := 28.0
const CHUNK_VISIBILITY_MARGIN := 4.0
const MAX_SAMPLE_ATTEMPTS := 8
## Tufts tried between two chances to give a frame back.
const PACE_ATTEMPTS := 32
const HEIGHT_SLOPE_SAMPLE_SPACING := 0.5
const BLADE_HEIGHTS := [0.30, 0.35, 0.27]
const BLADE_WIDTHS := [0.052, 0.048, 0.044]
const BLADE_LEANS := [0.055, 0.075, 0.045]
const BLADE_ROW_HEIGHTS := [0.0, 0.33, 0.67, 1.0]
const BLADE_ROW_WIDTHS := [1.0, 0.80, 0.48, 0.0]

## Deterministic placement seed. Two fields with the same seed and patches match.
@export var tuft_seed := DEFAULT_TUFT_SEED
## Spatial chunk cell width on XZ, in metres (24-32 m for frustum & range culling).
@export_range(24.0, 32.0, 1.0) var chunk_size := DEFAULT_CHUNK_SIZE
## Camera distance where the fade starts, in metres.
@export var fade_start := 60.0
## Camera distance where tufts have shrunk to nothing, in metres.
@export var fade_end := 180.0

## A paced build reached [param share] (0-1).
signal build_advanced(share: float)

var _patches: Array[Dictionary] = []
var _exclusions: Array[Rect2] = []
var _exclusion_discs: Array[Dictionary] = []
var _exclusion_rings: Array[Dictionary] = []
var _instance_transforms: Array[Transform3D] = []
var _instance_colors := PackedColorArray()
var _chunks: Array[MultiMeshInstance3D] = []
var _blade_mesh_cache: ArrayMesh = null
var _built := false


func _ready() -> void:
	if not _built:
		build()


## Adds an axis-aligned lawn rectangle on the XZ plane. [param root_y] is the
## world height of the blade roots; [param density] is tufts per square metre.
func add_patch(rect: Rect2, root_y: float, density: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or density <= 0.0:
		return
	_patches.append({
		"shape": &"rect",
		"rect": rect,
		"root_y": root_y,
		"density": density,
	})


## Adds a circular lawn patch. Used for the rounded roundabout island.
func add_disc(center: Vector2, radius: float, root_y: float, density: float) -> void:
	if radius <= 0.0 or density <= 0.0:
		return
	_patches.append({
		"shape": &"disc",
		"center": center,
		"radius": radius,
		"root_y": root_y,
		"density": density,
	})


## Adds deterministic grass to a height-sampled rectangle. The sampler receives
## an XZ point and returns its world-space Y height, or NAN outside the surface.
## Samples steeper than [param max_slope_degrees] are skipped.
func add_height_patch(rect: Rect2, height_sampler: Callable, max_slope_degrees: float, density: float) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0 or density <= 0.0 or not height_sampler.is_valid():
		return
	_patches.append({
		"shape": &"height",
		"rect": rect,
		"height_sampler": height_sampler,
		"max_slope_degrees": clampf(max_slope_degrees, 0.0, 89.0),
		"density": density,
	})


## Keeps grass out of a building or prop footprint. Exclusions apply to every
## patch, including patches added later.
func add_exclusion(rect: Rect2) -> void:
	if rect.size.x > 0.0 and rect.size.y > 0.0:
		_exclusions.append(rect)


## Keeps grass out of a circular footprint, such as the roundabout roadway that
## cuts the inner corner of every lawn lot.
func add_exclusion_disc(center: Vector2, radius: float) -> void:
	if radius > 0.0:
		_exclusion_discs.append({"center": center, "radius": radius})


## Keeps grass out of an annulus. The roundabout roadway is a ring: the island
## inside it keeps its grass, the lots outside it keep theirs, and the road in
## between stays clear.
func add_exclusion_ring(center: Vector2, inner_radius: float, outer_radius: float) -> void:
	if outer_radius <= 0.0 or outer_radius <= inner_radius:
		return
	_exclusion_rings.append({
		"center": center,
		"inner": maxf(inner_radius, 0.0),
		"outer": outer_radius,
	})


## Builds chunked MultiMesh children. Safe to call more than once; only the first call wins.
## Await it before adding the field to the tree when the build is paced (BuildPacer).
func build() -> void:
	if _built:
		return
	_built = true
	var transforms: Array[Transform3D] = []
	var colors := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = tuft_seed

	for patch_index in _patches.size():
		var patch := _patches[patch_index]
		var expected := int(round(_patch_area(patch) * float(patch["density"])))
		if expected <= 0:
			continue
		var placed := 0
		var attempts := 0
		var max_attempts := expected * MAX_SAMPLE_ATTEMPTS + 16
		while placed < expected and attempts < max_attempts:
			attempts += 1
			if attempts % PACE_ATTEMPTS == 0:
				await BuildPacer.breathe()
				if BuildPacer.is_pacing():
					build_advanced.emit((patch_index + float(placed) / expected) / _patches.size())
			var xz := _sample_patch(patch, rng)
			if _is_excluded(xz):
				continue
			var root_y := float(patch.get("root_y", 0.0))
			if patch["shape"] == &"height":
				var sample := _sample_height_patch(patch, xz)
				if is_nan(sample.x) or sample.y > float(patch["max_slope_degrees"]):
					continue
				root_y = sample.x
			transforms.append(_make_transform(xz, root_y, rng))
			colors.append(Color(
				rng.randf_range(0.0, 0.32),
				rng.randf_range(0.72, 1.0),
				rng.randf_range(0.32, 0.78),
				1.0
			))
			placed += 1

	_instance_transforms = transforms
	_instance_colors = colors
	_chunks.clear()
	multimesh = null

	var shared_material := _make_material()
	var shared_mesh := _blade_mesh()
	material_override = shared_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5

	var cell_size := maxf(chunk_size, 1.0)
	var range_end := maxf(fade_end, fade_start + 0.01)
	var buckets: Dictionary = {}
	for index in transforms.size():
		var origin := transforms[index].origin
		var key := Vector2i(int(floor(origin.x / cell_size)), int(floor(origin.z / cell_size)))
		var bucket: Array = buckets.get(key, [])
		if bucket.is_empty():
			buckets[key] = bucket
		bucket.append(index)

	var keys: Array[Vector2i] = []
	for key in buckets.keys():
		keys.append(key as Vector2i)
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x < b.x if a.x != b.x else a.y < b.y
	)

	for key in keys:
		await BuildPacer.breathe()
		var indices: Array = buckets[key]
		var bounds := AABB(transforms[int(indices[0])].origin, Vector3.ZERO)
		for raw_idx in indices:
			bounds = bounds.expand(transforms[int(raw_idx)].origin)
		var center := bounds.get_center()
		var local_bounds := AABB(bounds.position - center, bounds.size).grow(0.5)
		local_bounds.size.y += 0.5

		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = shared_mesh
		multi.instance_count = indices.size()
		multi.custom_aabb = local_bounds
		for local_index in indices.size():
			var idx := int(indices[local_index])
			var world_xform := transforms[idx]
			multi.set_instance_transform(local_index, Transform3D(world_xform.basis, world_xform.origin - center))
			multi.set_instance_color(local_index, colors[idx])

		var chunk := MultiMeshInstance3D.new()
		chunk.name = "GrassChunk_%d_%d" % [key.x, key.y]
		chunk.position = center
		chunk.multimesh = multi
		chunk.material_override = shared_material
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.extra_cull_margin = 0.5
		chunk.layers = layers
		chunk.visibility_range_end = range_end
		chunk.visibility_range_end_margin = CHUNK_VISIBILITY_MARGIN
		chunk.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(chunk)
		_chunks.append(chunk)


func is_built() -> bool:
	return _built


func get_tuft_count() -> int:
	return _instance_transforms.size()


## Actual blade count: every instance carries three blades.
func get_blade_count() -> int:
	return get_tuft_count() * BLADES_PER_TUFT


func get_chunks() -> Array[MultiMeshInstance3D]:
	return _chunks


func get_chunk_count() -> int:
	return _chunks.size()


func get_patch_count() -> int:
	return _patches.size()


func get_height_patch_count() -> int:
	var count := 0
	for patch: Dictionary in _patches:
		if patch["shape"] == &"height":
			count += 1
	return count


func get_exclusion_count() -> int:
	return _exclusions.size() + _exclusion_discs.size() + _exclusion_rings.size()


## Reads the CPU-side copy of an instance. [method MultiMesh.get_instance_transform]
## reads through RenderingServer and returns identity under the headless dummy
## renderer, so tests and capture tools use this deterministic source instead.
func get_tuft_transform(index: int) -> Transform3D:
	if index < 0 or index >= _instance_transforms.size():
		return Transform3D()
	return _instance_transforms[index]


func get_tuft_color(index: int) -> Color:
	if index < 0 or index >= _instance_colors.size():
		return Color.WHITE
	return _instance_colors[index]


func get_blade_mesh() -> ArrayMesh:
	return _blade_mesh()


func get_wind_material() -> ShaderMaterial:
	return material_override as ShaderMaterial


func _patch_area(patch: Dictionary) -> float:
	if patch["shape"] == &"disc":
		var radius := float(patch["radius"])
		return PI * radius * radius
	return (patch["rect"] as Rect2).get_area()


func _sample_height_patch(patch: Dictionary, xz: Vector2) -> Vector2:
	var sampler: Callable = patch["height_sampler"]
	var spacing := HEIGHT_SLOPE_SAMPLE_SPACING
	var center_height := float(sampler.call(xz))
	var west := float(sampler.call(xz - Vector2(spacing, 0.0)))
	var east := float(sampler.call(xz + Vector2(spacing, 0.0)))
	var north := float(sampler.call(xz - Vector2(0.0, spacing)))
	var south := float(sampler.call(xz + Vector2(0.0, spacing)))
	for height in [center_height, west, east, north, south]:
		if is_nan(height):
			return Vector2(NAN, NAN)
	var slope_x := (east - west) / (spacing * 2.0)
	var slope_z := (south - north) / (spacing * 2.0)
	var slope_degrees := rad_to_deg(atan(sqrt(slope_x * slope_x + slope_z * slope_z)))
	return Vector2(center_height, slope_degrees)


func _sample_patch(patch: Dictionary, rng: RandomNumberGenerator) -> Vector2:
	if patch["shape"] == &"disc":
		var center: Vector2 = patch["center"]
		var radius := float(patch["radius"])
		var angle := rng.randf_range(0.0, TAU)
		var distance := sqrt(rng.randf()) * radius
		return center + Vector2(cos(angle), sin(angle)) * distance
	var rect: Rect2 = patch["rect"]
	return Vector2(
		rng.randf_range(rect.position.x, rect.end.x),
		rng.randf_range(rect.position.y, rect.end.y)
	)


func _is_excluded(xz: Vector2) -> bool:
	for exclusion in _exclusions:
		if exclusion.has_point(xz):
			return true
	for disc in _exclusion_discs:
		var center: Vector2 = disc["center"]
		var radius := float(disc["radius"])
		if xz.distance_squared_to(center) < radius * radius:
			return true
	for ring in _exclusion_rings:
		var center: Vector2 = ring["center"]
		var distance := xz.distance_to(center)
		if distance > float(ring["inner"]) and distance < float(ring["outer"]):
			return true
	return false


func _make_transform(xz: Vector2, root_y: float, rng: RandomNumberGenerator) -> Transform3D:
	var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
	var tilt_axis := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
	if tilt_axis.length_squared() > 0.0001:
		basis = Basis(tilt_axis.normalized(), deg_to_rad(rng.randf_range(0.0, 7.0))) * basis
	var width_scale := rng.randf_range(0.78, 1.22)
	var height_scale := rng.randf_range(0.82, 1.25)
	basis = basis * Basis.from_scale(Vector3(width_scale, height_scale, width_scale))
	return Transform3D(basis, Vector3(xz.x, root_y, xz.y))


func _make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"root_color", Color(0.10, 0.24, 0.07))
	material.set_shader_parameter(&"tip_color", Color(0.30, 0.56, 0.155))
	material.set_shader_parameter(&"dry_color", Color(0.50, 0.49, 0.19))
	material.set_shader_parameter(&"wind_strength", 0.085)
	material.set_shader_parameter(&"wind_speed", 1.55)
	material.set_shader_parameter(&"wind_phase_scale", 0.32)
	material.set_shader_parameter(&"dry_amount", 0.28)
	material.set_shader_parameter(&"fade_start", fade_start)
	material.set_shader_parameter(&"fade_end", maxf(fade_end, fade_start + 0.01))
	return material


## Builds (once per field) a tuft of three tapered, slightly bent blades. The
## mesh is owned by the field so it is released with the scene; a static cache
## would keep the resource alive at process exit.
func _blade_mesh() -> ArrayMesh:
	if _blade_mesh_cache != null:
		return _blade_mesh_cache
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in BLADES_PER_TUFT:
		_append_blade(surface, blade)
	surface.generate_normals()
	_blade_mesh_cache = surface.commit()
	_blade_mesh_cache.resource_name = "grass_blade_tuft"
	return _blade_mesh_cache


func _append_blade(surface: SurfaceTool, blade: int) -> void:
	var yaw := TAU * float(blade) / float(BLADES_PER_TUFT) + 0.41 * float(blade)
	var rotation := Basis(Vector3.UP, yaw)
	var offset := rotation * Vector3(0.030 + 0.008 * float(blade), 0.0, 0.0)
	var height := float(BLADE_HEIGHTS[blade])
	var width := float(BLADE_WIDTHS[blade])
	var lean := float(BLADE_LEANS[blade])
	var base_index := blade * BLADE_ROW_HEIGHTS.size() * 2
	for row in BLADE_ROW_HEIGHTS.size():
		var row_height := float(BLADE_ROW_HEIGHTS[row])
		var row_width := float(BLADE_ROW_WIDTHS[row])
		var half_width := width * 0.5 * row_width
		var bend := lean * row_height * row_height
		var point := Vector3(0.0, height * row_height, bend)
		surface.set_uv(Vector2(0.0, row_height))
		surface.add_vertex(offset + rotation * (point + Vector3(-half_width, 0.0, 0.0)))
		surface.set_uv(Vector2(1.0, row_height))
		surface.add_vertex(offset + rotation * (point + Vector3(half_width, 0.0, 0.0)))
	var segments := BLADE_ROW_HEIGHTS.size() - 1
	for segment in segments:
		var first := base_index + segment * 2
		surface.add_index(first)
		surface.add_index(first + 1)
		surface.add_index(first + 3)
		# The tip row collapses to a point; its second triangle would be
		# degenerate, so skip it instead of submitting zero-area primitives.
		if segment < segments - 1:
			surface.add_index(first)
			surface.add_index(first + 3)
			surface.add_index(first + 2)
