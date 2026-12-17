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
const SOUTH_TERRAIN_NAME := "Terreno de acceso sur"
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
## Height of the canyon meadow the hillside edges hand over to, and how far in from
## each outer edge the slope eases down to it so no cliff is left between the two.
const RIM_Y := 0.0
const NORTH_HILL_EDGE_BLEND := 26.0
const SIDE_EDGE_BLEND := 10.0
static var _ring_triangles: TriangleMesh
## How far outside the rim the ring is sampled, so the ray lands inside its first triangles.
const RING_PROBE := 0.01
## The side terrains hand over to the southern terrain here, easing down to its level first;
## they used to run 5 m further as a raised shelf that ended in a 1 m step.
const SIDE_SOUTH_END_Z := 35.0
const SIDE_SOUTH_EASE := 8.0
## The side terrains' inner edges stand at x = +/-40; the southern terrain's nearest columns
## are at +/-39.4, which must follow the side terrains too so the edge between them stays flush.
const SIDE_TERRAIN_INNER_X := 39.0
## The side terrains ease onto the hill's south edge over this distance, probing it this far north of the seam.
const HILL_SEAM_EASE := 8.0
const HILL_SEAM_PROBE := 0.001


## Replaces each hillside mesh under `root` in place, keeping its material.
## `rim` is the rectangle where the canyon rim starts: outer edges are eased down
## to `RIM_Y` and extended to it so the two surfaces meet without a gap or a step.
static func reshape(root: Node3D, rim: Rect2) -> void:
	# The ring's own triangles: terrain edges that touch it copy its height, so the seam is flush.
	var ring := CanyonRim.new()
	_ring_triangles = ring.get_ring_mesh().generate_triangle_mesh()
	ring.free()
	await BuildPacer.breathe()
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
	# The hill goes first: the side terrains copy its finished south edge.
	var hill: TriangleMesh = null
	await BuildPacer.breathe()
	for mesh: MeshInstance3D in root.find_children(NORTH_HILL_PREFIX + "*", "MeshInstance3D", true, false):
		var edges := [true, true, true, false]
		await _replace(mesh, await _north_hill_heights(mesh, roads), edges, edges, rim, NORTH_HILL_EDGE_BLEND)
		await BuildPacer.breathe()
		hill = mesh.mesh.generate_triangle_mesh()
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var label := String(mesh.name)
		if label.begins_with(SIDE_TERRAIN_PREFIX) or label == SOUTH_TERRAIN_NAME:
			await BuildPacer.breathe()
		if label.begins_with(NORTH_HILL_PREFIX):
			continue
		elif label == SOUTH_TERRAIN_NAME:
			# Flat and already closed: it only needs to reach the rim sideways, and to stop at it
			# in the south, where the canyon ring carries on the relief instead of overlapping it.
			var south := _sample(mesh.mesh)
			_crop_south(south, rim.end.y)
			_align_columns_with_south(south, rim)
			_level_beside_core(south, SIDE_SOUTH_EASE)
			await _replace(mesh, south, [false, false, false, false], [true, true, false, true], rim, 0.0, true)
		elif label.begins_with(SIDE_TERRAIN_PREFIX):
			var west := mesh.mesh.get_aabb().get_center().x < 0.0
			var edges := [west, not west, false, false]
			await _replace(mesh, _side_heights(mesh, rim, hill), edges, edges, rim, SIDE_EDGE_BLEND, true)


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


## `edges` are the sides handed over to the rim; `skirts` the sides closed with a wall.
## With `relief`, the meadow relief is added last, on every vertex including the rim border, so the
## canyon ring (which evaluates the same function) continues the surface without a step.
static func _replace(mesh_node: MeshInstance3D, grid: Dictionary, skirts: Array, edges: Array, rim: Rect2, blend: float, relief := false) -> void:
	var material := mesh_node.mesh.surface_get_material(0)
	_ease_to_rim(grid, edges, rim, blend)
	_extend_to_rim(grid, edges, rim)
	if relief:
		await BuildPacer.breathe()
		_add_relief(grid)
		_stitch_to_ring(grid, edges, rim)
	await BuildPacer.breathe()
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
		await BuildPacer.breathe()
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


static func _side_heights(mesh_node: MeshInstance3D, rim: Rect2, hill: TriangleMesh) -> Dictionary:
	var grid := _sample(mesh_node.mesh)
	var nx: int = grid.nx
	var nz: int = grid.nz
	var outer_is_west: bool = mesh_node.mesh.get_aabb().get_center().x < 0.0
	_smooth(grid, 2, func(ix: int, iz: int) -> bool:
		var outer := ix == 0 if outer_is_west else ix == nx - 1
		return not outer or iz == 0 or iz == nz - 1)
	_ease_and_crop_south(grid, SIDE_SOUTH_END_Z, SIDE_SOUTH_EASE)
	_align_columns_with_south(grid, rim)
	if hill != null:
		_ease_to_hill(grid, hill)
	return grid


## The exported side terrains start up to 0.8 m above the hill's south edge, and neither
## surface is closed there, so the step opened a slit onto the void. The northern rows ease
## onto the hill's finished edge and the first row copies it, which makes the seam flush.
static func _ease_to_hill(grid: Dictionary, hill: TriangleMesh) -> void:
	var nx: int = grid.nx
	var zs: PackedFloat32Array = grid.zs
	var heights: PackedFloat32Array = grid.heights
	var seam_z := zs[0]
	for ix in nx:
		var x: float = grid.xs[ix]
		var hit := hill.intersect_ray(Vector3(x, 1000.0, seam_z - HILL_SEAM_PROBE), Vector3.DOWN)
		if hit.is_empty():
			continue
		var edge: float = hit["position"].y
		for iz in grid.nz:
			var distance: float = zs[iz] - seam_z
			if distance >= HILL_SEAM_EASE:
				break
			var index: int = iz * nx + ix
			heights[index] = lerpf(edge, heights[index], smoothstep(0.0, HILL_SEAM_EASE, distance))
	grid.heights = heights


## Re-cuts the columns onto a lattice `STEP` apart from the rim's west edge. The side terrains and
## the southern terrain both go through it, so their shared edge has the same vertices and heights
## and the seam is watertight even on a sloping meadow (the exported grids were half a step apart).
static func _align_columns_with_south(grid: Dictionary, rim: Rect2) -> void:
	var xs: PackedFloat32Array = grid.xs
	var first := xs[0]
	var last := xs[xs.size() - 1]
	var aligned := PackedFloat32Array([first])
	var lattice := ceilf((first - rim.position.x) / STEP + 0.001)
	var x := rim.position.x + lattice * STEP
	while x < last - 0.001:
		aligned.append(x)
		x += STEP
	aligned.append(last)
	var nx: int = grid.nx
	var heights: PackedFloat32Array = grid.heights
	var resampled := PackedFloat32Array()
	for iz in grid.nz:
		for new_x in aligned:
			var upper := 1
			while upper < nx - 1 and xs[upper] < new_x:
				upper += 1
			var weight := inverse_lerp(xs[upper - 1], xs[upper], new_x)
			resampled.append(lerpf(heights[iz * nx + upper - 1], heights[iz * nx + upper], weight))
	grid.xs = aligned
	grid.heights = resampled
	grid.nx = aligned.size()


## Eases the rows towards level ground over `ease` metres and stops the grid at `limit`.
static func _ease_and_crop_south(grid: Dictionary, limit: float, ease: float) -> void:
	var nx: int = grid.nx
	var zs: PackedFloat32Array = grid.zs
	var heights: PackedFloat32Array = grid.heights
	var kept := 0
	while kept < zs.size() and zs[kept] <= limit + 0.001:
		kept += 1
	var cropped_zs := PackedFloat32Array()
	var cropped := PackedFloat32Array()
	for iz in kept:
		cropped_zs.append(zs[iz])
		var level := smoothstep(limit - ease, limit, zs[iz])
		for ix in nx:
			cropped.append(lerpf(heights[iz * nx + ix], RIM_Y, level))
	grid.zs = cropped_zs
	grid.heights = cropped
	grid.nz = kept


## The side terrains end at `RIM_Y` on z = 35, but the exported southern terrain lies a few
## centimetres lower, which left a slit onto the void along that seam. Its first rows beside
## the core (where the side terrains meet it) ease up to `RIM_Y` so both edges coincide.
static func _level_beside_core(grid: Dictionary, ease: float) -> void:
	var nx: int = grid.nx
	var zs: PackedFloat32Array = grid.zs
	var heights: PackedFloat32Array = grid.heights
	for ix in nx:
		if absf(grid.xs[ix]) < SIDE_TERRAIN_INNER_X:
			continue
		for iz in grid.nz:
			var distance: float = zs[iz] - zs[0]
			if distance >= ease:
				break
			var index: int = iz * nx + ix
			heights[index] = lerpf(RIM_Y, heights[index], smoothstep(0.0, ease, distance))
	grid.heights = heights


## Drops the rows beyond `limit` and closes the grid with a row exactly on it, at the height
## of the last row that was kept (the exported surface is flat).
static func _crop_south(grid: Dictionary, limit: float) -> void:
	var zs: PackedFloat32Array = grid.zs
	var kept := 0
	while kept < zs.size() and zs[kept] < limit - 0.001:
		kept += 1
	if kept == zs.size() or kept == 0:
		return
	var heights: PackedFloat32Array = grid.heights
	var cropped := PackedFloat32Array()
	var cropped_zs := PackedFloat32Array()
	for iz in kept:
		cropped_zs.append(zs[iz])
		for ix in grid.nx:
			cropped.append(heights[iz * grid.nx + ix])
	cropped_zs.append(limit)
	for ix in grid.nx:
		cropped.append(heights[(kept - 1) * grid.nx + ix])
	grid.zs = cropped_zs
	grid.heights = cropped
	grid.nz = kept + 1


## Gives the vertices on the rim the exact height of the ring surface beside them.
static func _stitch_to_ring(grid: Dictionary, sides: Array, rim: Rect2) -> void:
	var heights: PackedFloat32Array = grid.heights
	var outward := [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0)]
	for iz in grid.nz:
		for ix in grid.nx:
			var point := _point(grid, ix, iz)
			var distances := [point.x - rim.position.x, rim.end.x - point.x, point.y - rim.position.y, rim.end.y - point.y]
			for side in 4:
				if sides[side] and absf(distances[side]) < 0.001:
					var probe: Vector2 = point + outward[side] * RING_PROBE
					var hit := _ring_triangles.intersect_ray(Vector3(probe.x, 1000.0, probe.y), Vector3.DOWN)
					if not hit.is_empty():
						heights[iz * grid.nx + ix] = hit["position"].y
	grid.heights = heights


static func _add_relief(grid: Dictionary) -> void:
	var heights: PackedFloat32Array = grid.heights
	for iz in grid.nz:
		for ix in grid.nx:
			heights[iz * grid.nx + ix] += MeadowRelief.height(_point(grid, ix, iz))
	grid.heights = heights


## Lowers the heights near each flagged outer edge so they reach `RIM_Y` exactly there.
static func _ease_to_rim(grid: Dictionary, sides: Array, rim: Rect2, blend: float) -> void:
	var nx: int = grid.nx
	var xs: PackedFloat32Array = grid.xs
	var zs: PackedFloat32Array = grid.zs
	var heights: PackedFloat32Array = grid.heights
	for iz in grid.nz:
		for ix in nx:
			var distance := INF
			if sides[0]:
				distance = minf(distance, xs[ix] - rim.position.x)
			if sides[1]:
				distance = minf(distance, rim.end.x - xs[ix])
			if sides[2]:
				distance = minf(distance, zs[iz] - rim.position.y)
			if sides[3]:
				distance = minf(distance, rim.end.y - zs[iz])
			if distance < blend:
				var index: int = iz * nx + ix
				heights[index] = lerpf(RIM_Y, heights[index], smoothstep(0.0, blend, distance))
	grid.heights = heights


## Adds one border row or column at `RIM_Y` on each flagged side whose mesh stops short of the rim.
static func _extend_to_rim(grid: Dictionary, sides: Array, rim: Rect2) -> void:
	var xs: PackedFloat32Array = grid.xs
	var zs: PackedFloat32Array = grid.zs
	var heights: PackedFloat32Array = grid.heights
	var nx: int = grid.nx
	var nz: int = grid.nz
	var targets := [rim.position.x, rim.end.x, rim.position.y, rim.end.y]
	for side in 4:
		if not sides[side] or not _is_short_of(side, xs, zs, targets[side]):
			continue
		var along_x: bool = side < 2
		var line: PackedFloat32Array = xs if along_x else zs
		var at_start: bool = side == 0 or side == 2
		var next_x := nx + (1 if along_x else 0)
		var next_z := nz + (0 if along_x else 1)
		var padded := PackedFloat32Array()
		padded.resize(next_x * next_z)
		for iz in next_z:
			for ix in next_x:
				var source_x := ix - (1 if along_x and at_start else 0)
				var source_z := iz - (1 if not along_x and at_start else 0)
				var is_border := (along_x and (ix == (0 if at_start else nx))) or (not along_x and (iz == (0 if at_start else nz)))
				if is_border:
					padded[iz * next_x + ix] = RIM_Y
				else:
					padded[iz * next_x + ix] = heights[source_z * nx + source_x]
		var grown := PackedFloat32Array()
		if at_start:
			grown.append(targets[side])
		grown.append_array(line)
		if not at_start:
			grown.append(targets[side])
		if along_x:
			xs = grown
		else:
			zs = grown
		heights = padded
		nx = next_x
		nz = next_z
	grid.xs = xs
	grid.zs = zs
	grid.heights = heights
	grid.nx = nx
	grid.nz = nz


static func _is_short_of(side: int, xs: PackedFloat32Array, zs: PackedFloat32Array, target: float) -> bool:
	match side:
		0:
			return xs[0] - target > 0.001
		1:
			return target - xs[xs.size() - 1] > 0.001
		2:
			return zs[0] - target > 0.001
	return target - zs[zs.size() - 1] > 0.001


## Samples the heights of the imported surface on a regular grid.
static func _sample(mesh: Mesh) -> Dictionary:
	var area := footprint(mesh)
	var nx := int(round(area.size.x / STEP)) + 1
	var nz := int(round(area.size.y / STEP)) + 1
	var triangles := mesh.generate_triangle_mesh()
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for ix in nx:
		xs.append(area.position.x + area.size.x * float(ix) / float(nx - 1))
	for iz in nz:
		zs.append(area.position.y + area.size.y * float(iz) / float(nz - 1))
	var floor_y := mesh.get_aabb().position.y
	for iz in nz:
		for ix in nx:
			var x := xs[ix]
			var z := zs[iz]
			# Nudge the border samples inside so the ray cannot slip through an edge.
			var hit := triangles.intersect_ray(
				Vector3(clampf(x, area.position.x + 0.001, area.end.x - 0.001), 1000.0, clampf(z, area.position.y + 0.001, area.end.y - 0.001)),
				Vector3.DOWN)
			heights[iz * nx + ix] = hit["position"].y if not hit.is_empty() else floor_y
	return {"area": area, "nx": nx, "nz": nz, "xs": xs, "zs": zs, "heights": heights}


static func _point(grid: Dictionary, ix: int, iz: int) -> Vector2:
	return Vector2(grid.xs[ix], grid.zs[iz])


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
	# Skirts are flat-shaded walls; sharing the top's smooth group would tilt the edge normals
	# outward and darken a strip along every rim seam.
	tool.set_smooth_group(0)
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
	tool.set_smooth_group(-1)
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
