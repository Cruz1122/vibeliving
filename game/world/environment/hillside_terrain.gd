extends RefCounted
## Rebuilds the roundabout map's faceted hillsides as smooth, closed, collidable terrain.
##
## The exported hillside meshes are coarse flat-shaded grids with open edges and a
## trench cut around the northern access road, so the road floated above the
## ground, the slopes had no collision and the outer edges showed the void under
## the map. The Blender sources cannot be re-exported here, so the height grid is
## sampled from the imported mesh and rebuilt at load time.

const NORTH_HILL_PREFIX := "Ladera"
const SIDE_TERRAIN_PREFIX := "Terreno"
const ROAD_PREFIXES: Array[String] = ["Salida norte · Calzada", "Salida norte · Andén"]

## One cell per metre so the grid has a vertex on each road, curb and sidewalk edge.
const STEP := 1.0
const SMOOTH_PASSES := 6
const SKIRT_DEPTH := 12.0
## The terrain tucks under the road so the asphalt never z-fights with the grass.
const ROAD_CLEARANCE := 0.05
## Half width of the road with its sidewalks, and where the grass fully takes over.
const CORRIDOR_HALF_WIDTH := 7.0
const CORRIDOR_BLEND_END := 14.0
## Where the access road stops climbing; the hill carries on above it.
## Sample columns that land on the asphalt and on the sidewalk surface.
const ROAD_LANE_X := 5.0
const SIDEWALK_LANE_X := 6.5
## Curb edge between the asphalt and the sidewalk (x = +/-5.75) and the sidewalk's outer edge.
const CURB_X := 5.75
const SIDEWALK_OUTER_X := 7.0
const CURB_SAMPLE_STEP := 0.5
const ROAD_END_Z := -58.5
const ROAD_FADE_LENGTH := 10.0
const NOISE_AMPLITUDE := 1.2
const NOISE_FREQUENCY := 0.035
const NOISE_START_Z := -38.0
const NOISE_FULL_Z := -50.0


## Replaces each hillside mesh under `root` in place, keeping its material.
static func reshape(root: Node3D) -> void:
	var roads: Array[TriangleMesh] = []
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		for prefix in ROAD_PREFIXES:
			if String(mesh.name).begins_with(prefix):
				roads.append((mesh as MeshInstance3D).mesh.generate_triangle_mesh())
	var sidewalk := root.find_children("Salida norte · Andén*", "MeshInstance3D", true, false)
	if not sidewalk.is_empty():
		var curb := MeshInstance3D.new()
		curb.name = "Salida norte · Andén bordillo"
		curb.mesh = _curb_mesh(roads, (sidewalk[0] as MeshInstance3D).mesh.surface_get_material(0))
		sidewalk[0].get_parent().add_child(curb)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with(NORTH_HILL_PREFIX):
			_replace(mesh, _north_hill_heights(mesh, roads), [true, true, true, false])
		elif label.begins_with(SIDE_TERRAIN_PREFIX) and label != "Terreno de acceso sur":
			var west := mesh.mesh.get_aabb().get_center().x < 0.0
			_replace(mesh, _side_heights(mesh), [west, not west, false, false])


## The mesh bounds as a rectangle on the XZ plane.
static func footprint(mesh: Mesh) -> Rect2:
	var box := mesh.get_aabb()
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


## Vertical face between the asphalt and each sidewalk: the exported surfaces are
## zero-thickness planes, so without it the 0.2 m step shows the ground below.
static func _curb_mesh(roads: Array[TriangleMesh], material: Material) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := ROAD_END_Z
	while z < -37.0 - CURB_SAMPLE_STEP:
		for side in [-1.0, 1.0]:
			var x: float = CURB_X * side
			var inner: Vector3 = Vector3(x, 0.0, z)
			var next: Vector3 = Vector3(x, 0.0, z + CURB_SAMPLE_STEP)
			var road_a := _road_top(roads, Vector2(ROAD_LANE_X * side, inner.z))
			var road_b := _road_top(roads, Vector2(ROAD_LANE_X * side, next.z))
			var walk_a := _road_top(roads, Vector2(SIDEWALK_LANE_X * side, inner.z))
			var walk_b := _road_top(roads, Vector2(SIDEWALK_LANE_X * side, next.z))
			if road_a == INF or road_b == INF or walk_a == INF or walk_b == INF:
				continue
			var facing := Vector3(-side, 0.0, 0.0)
			var a_low := Vector3(x, road_a, inner.z)
			var a_high := Vector3(x, walk_a, inner.z)
			var b_low := Vector3(x, road_b, next.z)
			var b_high := Vector3(x, walk_b, next.z)
			_triangle(tool, a_low, a_high, b_low, facing)
			_triangle(tool, a_high, b_high, b_low, facing)
		z += CURB_SAMPLE_STEP
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


static func _replace(mesh_node: MeshInstance3D, grid: Dictionary, skirts: Array) -> void:
	var material := mesh_node.mesh.surface_get_material(0)
	var rebuilt := _build_mesh(grid, skirts)
	rebuilt.surface_set_material(0, material)
	mesh_node.mesh = rebuilt


static func _north_hill_heights(mesh_node: MeshInstance3D, roads: Array[TriangleMesh]) -> Dictionary:
	var grid := _sample(mesh_node.mesh)
	var pinned_row: int = grid.nz - 1
	var original: PackedFloat32Array = grid.heights.duplicate()
	_smooth(grid, SMOOTH_PASSES, func(ix: int, iz: int) -> bool: return iz == pinned_row)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = NOISE_FREQUENCY
	for iz in grid.nz:
		for ix in grid.nx:
			var index: int = iz * grid.nx + ix
			if iz == pinned_row:
				grid.heights[index] = original[index]
				continue
			var point := _point(grid, ix, iz)
			var base: float = grid.heights[index] + noise.get_noise_2d(point.x, point.y) \
					* NOISE_AMPLITUDE * smoothstep(NOISE_START_Z, NOISE_FULL_Z, point.y)
			var corridor := base
			var side := signf(point.x)
			var road_top := _road_top(roads, Vector2(ROAD_LANE_X * side, point.y))
			if road_top != INF:
				var walk_top := _road_top(roads, Vector2(SIDEWALK_LANE_X * side, point.y))
				var level := lerpf(road_top, walk_top, smoothstep(CURB_X + 0.25, SIDEWALK_OUTER_X, absf(point.x)))
				corridor = level - ROAD_CLEARANCE
			elif point.y < ROAD_END_Z:
				var end_top := _road_top(roads, Vector2(ROAD_LANE_X * side, ROAD_END_Z + 0.5))
				if end_top != INF:
					var fade := smoothstep(0.0, 1.0, (ROAD_END_Z - point.y) / ROAD_FADE_LENGTH)
					corridor = lerpf(end_top - ROAD_CLEARANCE, base, fade)
			var weight := 1.0 - smoothstep(CORRIDOR_HALF_WIDTH, CORRIDOR_BLEND_END, absf(point.x))
			grid.heights[index] = lerpf(base, corridor, weight)
	return grid


static func _side_heights(mesh_node: MeshInstance3D) -> Dictionary:
	var grid := _sample(mesh_node.mesh)
	var nx: int = grid.nx
	var nz: int = grid.nz
	var outer_is_west: bool = mesh_node.mesh.get_aabb().get_center().x < 0.0
	_smooth(grid, 2, func(ix: int, iz: int) -> bool:
		var outer := ix == 0 if outer_is_west else ix == nx - 1
		return not outer or iz == 0 or iz == nz - 1)
	return grid


## Samples the heights of the imported surface on a regular grid.
static func _sample(mesh: Mesh) -> Dictionary:
	var area := footprint(mesh)
	var nx := int(round(area.size.x / STEP)) + 1
	var nz := int(round(area.size.y / STEP)) + 1
	var triangles := mesh.generate_triangle_mesh()
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	var floor_y := mesh.get_aabb().position.y
	for iz in nz:
		for ix in nx:
			var x := area.position.x + area.size.x * float(ix) / float(nx - 1)
			var z := area.position.y + area.size.y * float(iz) / float(nz - 1)
			# Nudge the border samples inside so the ray cannot slip through an edge.
			var hit := triangles.intersect_ray(
				Vector3(clampf(x, area.position.x + 0.001, area.end.x - 0.001), 1000.0, clampf(z, area.position.y + 0.001, area.end.y - 0.001)),
				Vector3.DOWN)
			heights[iz * nx + ix] = hit["position"].y if not hit.is_empty() else floor_y
	return {"area": area, "nx": nx, "nz": nz, "heights": heights}


static func _point(grid: Dictionary, ix: int, iz: int) -> Vector2:
	var area: Rect2 = grid.area
	return Vector2(
		area.position.x + area.size.x * float(ix) / float(grid.nx - 1),
		area.position.y + area.size.y * float(iz) / float(grid.nz - 1))


static func _road_top(roads: Array[TriangleMesh], point: Vector2) -> float:
	var best := INF
	for road in roads:
		var hit := road.intersect_ray(Vector3(point.x, 1000.0, point.y), Vector3.DOWN)
		if not hit.is_empty() and (best == INF or hit["position"].y > best):
			best = hit["position"].y
	return best


static func _smooth(grid: Dictionary, passes: int, is_pinned: Callable) -> void:
	var nx: int = grid.nx
	var nz: int = grid.nz
	var heights: PackedFloat32Array = grid.heights
	for _pass in passes:
		var next := heights.duplicate()
		for iz in nz:
			for ix in nx:
				if is_pinned.call(ix, iz):
					continue
				var total := 0.0
				var count := 0
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						var jx := clampi(ix + dx, 0, nx - 1)
						var jz := clampi(iz + dz, 0, nz - 1)
						total += heights[jz * nx + jx]
						count += 1
				next[iz * nx + ix] = total / count
		heights = next
	grid.heights = heights


## `skirts` is [west, east, north, south]; each flagged edge drops a closed wall.
static func _build_mesh(grid: Dictionary, skirts: Array) -> ArrayMesh:
	var nx: int = grid.nx
	var nz: int = grid.nz
	var heights: PackedFloat32Array = grid.heights
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := PackedVector3Array()
	for iz in nz:
		for ix in nx:
			var point := _point(grid, ix, iz)
			top.append(Vector3(point.x, heights[iz * nx + ix], point.y))
	for iz in nz - 1:
		for ix in nx - 1:
			var a := top[iz * nx + ix]
			var b := top[iz * nx + ix + 1]
			var c := top[(iz + 1) * nx + ix]
			var d := top[(iz + 1) * nx + ix + 1]
			_triangle(tool, a, b, c, Vector3.UP)
			_triangle(tool, b, d, c, Vector3.UP)
	var floor_y: float = heights[0]
	for height in heights:
		floor_y = minf(floor_y, height)
	floor_y -= SKIRT_DEPTH
	if skirts[0]:
		_skirt(tool, top, nx, nz, floor_y, 0, 0, 0, 1, Vector3.LEFT)
	if skirts[1]:
		_skirt(tool, top, nx, nz, floor_y, nx - 1, 0, 0, 1, Vector3.RIGHT)
	if skirts[2]:
		_skirt(tool, top, nx, nz, floor_y, 0, 0, 1, 0, Vector3.FORWARD)
	if skirts[3]:
		_skirt(tool, top, nx, nz, floor_y, 0, nz - 1, 1, 0, Vector3.BACK)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _skirt(tool: SurfaceTool, top: PackedVector3Array, nx: int, nz: int, floor_y: float,
		start_x: int, start_z: int, step_x: int, step_z: int, outward: Vector3) -> void:
	var count := nz if step_z == 1 else nx
	for i in count - 1:
		var a := top[(start_z + step_z * i) * nx + start_x + step_x * i]
		var b := top[(start_z + step_z * (i + 1)) * nx + start_x + step_x * (i + 1)]
		var a_low := Vector3(a.x, floor_y, a.z)
		var b_low := Vector3(b.x, floor_y, b.z)
		_triangle(tool, a, b, a_low, outward)
		_triangle(tool, b, b_low, a_low, outward)


## Emits the triangle wound so its front face looks along `facing` (Godot fronts are clockwise).
static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, facing: Vector3) -> void:
	if (b - a).cross(c - a).dot(facing) > 0.0:
		var swap := b
		b = c
		c = swap
	for vertex in [a, b, c]:
		tool.add_vertex(vertex)
