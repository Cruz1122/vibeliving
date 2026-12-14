extends RefCounted

static var _mesh_cache: Dictionary = {}


static func clear_cache() -> void:
	_mesh_cache.clear()


static func _surfaces_for(mesh: Mesh) -> Array:
	var mesh_id := mesh.get_instance_id()
	if _mesh_cache.has(mesh_id):
		return _mesh_cache[mesh_id] as Array
	var surfaces: Array = []
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if arrays.is_empty() or arrays[Mesh.ARRAY_TEX_UV] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices := PackedInt32Array() if arrays[Mesh.ARRAY_INDEX] == null else arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		surfaces.append({
			"vertices": vertices,
			"uvs": uvs,
			"indices": indices,
		})
	_mesh_cache[mesh_id] = surfaces
	return surfaces


static func uv_at(camera: Camera3D, screen: MeshInstance3D, point: Vector2) -> Vector2:
	if camera == null or screen == null or screen.mesh == null:
		return Vector2(-1, -1)
	var inverse := screen.global_transform.affine_inverse()
	var origin := inverse * camera.project_ray_origin(point)
	var ray := (inverse.basis * camera.project_ray_normal(point)).normalized()
	for surface_data: Dictionary in _surfaces_for(screen.mesh):
		var vertices: PackedVector3Array = surface_data["vertices"]
		var uvs: PackedVector2Array = surface_data["uvs"]
		var indices: PackedInt32Array = surface_data["indices"]
		for i in range(0, vertices.size() if indices.is_empty() else indices.size(), 3):
			var ia := i if indices.is_empty() else indices[i]
			var ib := i + 1 if indices.is_empty() else indices[i + 1]
			var ic := i + 2 if indices.is_empty() else indices[i + 2]
			var a := vertices[ia]
			var b := vertices[ib]
			var c := vertices[ic]
			var hit: Variant = Geometry3D.ray_intersects_triangle(origin, ray, a, b, c)
			if hit == null:
				continue
			var u := b - a
			var v := c - a
			var w: Vector3 = hit - a
			var normal := u.cross(v)
			var area := normal.length_squared()
			if area <= 0.0000000001:
				continue
			return uvs[ia] + (uvs[ib] - uvs[ia]) * (w.cross(v).dot(normal) / area) + (uvs[ic] - uvs[ia]) * (u.cross(w).dot(normal) / area)
	return Vector2(-1, -1)
