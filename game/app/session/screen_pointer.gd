extends RefCounted


static func uv_at(camera: Camera3D, screen: MeshInstance3D, point: Vector2) -> Vector2:
	var inverse := screen.global_transform.affine_inverse()
	var origin := inverse * camera.project_ray_origin(point)
	var ray := (inverse.basis * camera.project_ray_normal(point)).normalized()
	for surface in screen.mesh.get_surface_count():
		var arrays := screen.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_TEX_UV] == null:
			continue
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices := PackedInt32Array() if arrays[Mesh.ARRAY_INDEX] == null else arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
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
